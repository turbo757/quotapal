//
//  GRDBQuotaStore.swift
//  QuotaPalStore
//
//  QuotaStore（定义在 QuotaPalKit）的 GRDB 实现。隔离在 macOS 专属包，使核心包
//  保持零远程依赖。on-disk 用 DatabasePool（WAL，支持采集写入与 UI 读取并发）；
//  in-memory 用 DatabaseQueue 供单测。
//

#if os(macOS)
import Foundation
import GRDB
import QuotaPalKit

public final class GRDBQuotaStore: QuotaStore, @unchecked Sendable {
    private let dbWriter: any DatabaseWriter
    private let encoder = JSONEncoder.quotaPalEncoder()
    private let decoder = JSONDecoder.quotaPalDecoder()

    /// 广播变更通知：每次 recordSuccess / recordFailure 写完调一次。多消费者并存
    /// （Dashboard 主窗口 + MenuBarExtra 面板各订阅一份），订阅者退出时自动移除自身。
    /// 加锁保护 continuations 数组以避免 yield/订阅竞态。
    private let broadcastLock = NSLock()
    private var continuations: [UUID: AsyncStream<Void>.Continuation] = [:]

    public var changes: AsyncStream<Void> {
        AsyncStream { continuation in
            let id = UUID()
            broadcastLock.lock()
            continuations[id] = continuation
            broadcastLock.unlock()
            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                self.broadcastLock.lock()
                self.continuations.removeValue(forKey: id)
                self.broadcastLock.unlock()
            }
        }
    }

    private func broadcastChange() {
        broadcastLock.lock()
        let snapshot = continuations.values
        broadcastLock.unlock()
        snapshot.forEach { $0.yield() }
    }

    /// 落盘库（WAL）。父目录不存在时自动创建。
    public init(path: String) throws {
        let dir = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        self.dbWriter = try DatabasePool(path: path)
        try Self.migrator.migrate(dbWriter)
    }

    /// 内存库（单测用）。
    public init(inMemory: Bool) throws {
        self.dbWriter = try DatabaseQueue()
        try Self.migrator.migrate(dbWriter)
    }

    // MARK: - Migration

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.execute(sql: """
                CREATE TABLE quota_sample (
                    id          INTEGER PRIMARY KEY AUTOINCREMENT,
                    provider    TEXT NOT NULL,
                    quota_name  TEXT NOT NULL,
                    captured_at DATETIME NOT NULL,
                    percent     REAL,
                    resets_at   DATETIME,
                    raw_json    TEXT NOT NULL
                );
                """)
            try db.execute(sql: """
                CREATE INDEX idx_quota_sample_lookup
                    ON quota_sample(provider, quota_name, captured_at);
                """)
            try db.execute(sql: """
                CREATE TABLE provider_snapshot (
                    provider      TEXT PRIMARY KEY,
                    captured_at   DATETIME NOT NULL,
                    kind          TEXT NOT NULL,
                    snapshot_json TEXT NOT NULL
                );
                """)
            try db.execute(sql: """
                CREATE TABLE provider_state (
                    provider             TEXT PRIMARY KEY,
                    last_ok_at           DATETIME,
                    last_attempt_at      DATETIME,
                    last_error           TEXT,
                    consecutive_failures INTEGER NOT NULL DEFAULT 0
                );
                """)
        }
        migrator.registerMigration("v3-notification-events") { db in
            try db.execute(sql: """
                CREATE TABLE notification_event (
                    event_id     TEXT PRIMARY KEY,
                    provider     TEXT NOT NULL,
                    quota_name   TEXT NOT NULL,
                    kind         TEXT NOT NULL,
                    trigger_at   DATETIME,
                    requested_at DATETIME NOT NULL
                );
                """)
            try db.execute(sql: """
                CREATE INDEX idx_notification_event_lookup
                    ON notification_event(provider, quota_name, kind, requested_at);
                """)
        }
        // 失败原因分类。此前只存一句文本，类型在落库时丢失，展示层只能一律
        // 显示「暂不可用」。旧行该列为 NULL，展示层退回通用文案。
        migrator.registerMigration("v4-provider-state-error-kind") { db in
            try db.execute(sql: "ALTER TABLE provider_state ADD COLUMN last_error_kind TEXT;")
        }
        return migrator
    }

    // MARK: - 写

    public func recordSuccess(provider: Provider, snapshot: ProviderSnapshotResponse, capturedAt: Date) throws {
        let (kind, json) = try encode(snapshot)
        let samples = try sampleRows(from: snapshot, provider: provider, capturedAt: capturedAt)

        try dbWriter.write { db in
            try db.execute(sql: """
                INSERT INTO provider_snapshot(provider, captured_at, kind, snapshot_json)
                VALUES(?, ?, ?, ?)
                ON CONFLICT(provider) DO UPDATE SET
                    captured_at = excluded.captured_at,
                    kind = excluded.kind,
                    snapshot_json = excluded.snapshot_json;
                """, arguments: [provider.rawValue, capturedAt, kind, json])

            for s in samples {
                try db.execute(sql: """
                    INSERT INTO quota_sample(provider, quota_name, captured_at, percent, resets_at, raw_json)
                    VALUES(?, ?, ?, ?, ?, ?);
                    """, arguments: [s.provider, s.quotaName, s.capturedAt, s.percent, s.resetsAt, s.rawJSON])
            }

            try db.execute(sql: """
                INSERT INTO provider_state(provider, last_ok_at, last_attempt_at, last_error, consecutive_failures)
                VALUES(?, ?, ?, NULL, 0)
                ON CONFLICT(provider) DO UPDATE SET
                    last_ok_at = excluded.last_ok_at,
                    last_attempt_at = excluded.last_attempt_at,
                    last_error = NULL,
                    consecutive_failures = 0;
                """, arguments: [provider.rawValue, capturedAt, capturedAt])
        }
        broadcastChange()
    }

    public func recordFailure(provider: Provider, error: String,
                              kind: CollectFailureKind?, at date: Date) throws {
        try dbWriter.write { db in
            try db.execute(sql: """
                INSERT INTO provider_state(provider, last_ok_at, last_attempt_at, last_error, last_error_kind, consecutive_failures)
                VALUES(?, NULL, ?, ?, ?, 1)
                ON CONFLICT(provider) DO UPDATE SET
                    last_attempt_at = excluded.last_attempt_at,
                    last_error = excluded.last_error,
                    last_error_kind = excluded.last_error_kind,
                    consecutive_failures = provider_state.consecutive_failures + 1;
                """, arguments: [provider.rawValue, date, error, kind?.rawValue])
        }
        broadcastChange()
    }

    // MARK: - 读

    public func latestSnapshot(provider: Provider) throws -> StoredSnapshot? {
        let row = try dbWriter.read { db in
            try Row.fetchOne(db, sql: """
                SELECT captured_at, kind, snapshot_json FROM provider_snapshot WHERE provider = ?;
                """, arguments: [provider.rawValue])
        }
        guard let row else { return nil }
        let capturedAt: Date = row["captured_at"]
        let kind: String = row["kind"]
        let json: String = row["snapshot_json"]
        let response = try decode(kind: kind, provider: provider, json: json)
        return StoredSnapshot(capturedAt: capturedAt, response: response)
    }

    public func providerState(provider: Provider) throws -> ProviderStateRow? {
        let row = try dbWriter.read { db in
            try Row.fetchOne(db, sql: """
                SELECT last_ok_at, last_attempt_at, last_error, last_error_kind, consecutive_failures
                FROM provider_state WHERE provider = ?;
                """, arguments: [provider.rawValue])
        }
        guard let row else { return nil }
        return ProviderStateRow(
            provider: provider.rawValue,
            lastOKAt: row["last_ok_at"],
            lastAttemptAt: row["last_attempt_at"],
            lastError: row["last_error"],
            lastErrorKind: (row["last_error_kind"] as String?).flatMap(CollectFailureKind.init(rawValue:)),
            consecutiveFailures: row["consecutive_failures"]
        )
    }

    public func samples(provider: Provider, quotaName: String, since: Date) throws -> [QuotaSampleRow] {
        try dbWriter.read { db in
            try Row.fetchAll(db, sql: """
                SELECT provider, quota_name, captured_at, percent, resets_at, raw_json
                FROM quota_sample
                WHERE provider = ? AND quota_name = ? AND captured_at >= ?
                ORDER BY captured_at ASC;
                """, arguments: [provider.rawValue, quotaName, since])
            .map { row in
                QuotaSampleRow(
                    provider: row["provider"], quotaName: row["quota_name"],
                    capturedAt: row["captured_at"], percent: row["percent"],
                    resetsAt: row["resets_at"], rawJSON: row["raw_json"]
                )
            }
        }
    }

    // MARK: - 通知请求账本

    public func notificationEventExists(eventID: String) throws -> Bool {
        try dbWriter.read { db in
            try Bool.fetchOne(db, sql: """
                SELECT EXISTS(SELECT 1 FROM notification_event WHERE event_id = ?);
                """, arguments: [eventID]) ?? false
        }
    }

    public func recordNotificationEvent(_ event: QuotaNotificationEventRow) throws {
        try dbWriter.write { db in
            try db.execute(sql: """
                INSERT OR IGNORE INTO notification_event(
                    event_id, provider, quota_name, kind, trigger_at, requested_at
                ) VALUES(?, ?, ?, ?, ?, ?);
                """, arguments: [event.eventID, event.provider, event.quotaName,
                                  event.kind, event.triggerAt, event.requestedAt])
        }
    }

    public func removeNotificationEvent(eventID: String) throws {
        try dbWriter.write { db in
            try db.execute(sql: "DELETE FROM notification_event WHERE event_id = ?;",
                           arguments: [eventID])
        }
    }

    public func clearNotificationEvents() throws {
        try dbWriter.write { db in
            try db.execute(sql: "DELETE FROM notification_event;")
        }
    }

    // MARK: - snapshot ⇄ JSON

    /// → (kind, snapshot_json)
    private func encode(_ snapshot: ProviderSnapshotResponse) throws -> (String, String) {
        switch snapshot {
        case .current(_, let response):
            return ("current", try jsonString(response))
        case .codex(let response):
            return ("codex", try jsonString(response))
        case .minimax(let response):
            return ("minimax", try jsonString(response))
        }
    }

    private func decode(kind: String, provider: Provider, json: String) throws -> ProviderSnapshotResponse {
        let data = Data(json.utf8)
        switch kind {
        case "current":
            return .current(provider: provider, response: try decoder.decode(CurrentResponse.self, from: data))
        case "codex":
            return .codex(response: try decoder.decode(CodexSnapshot.self, from: data))
        case "minimax":
            return .minimax(response: try decoder.decode(MiniMaxSnapshot.self, from: data))
        default:
            throw StoreError.unknownSnapshotKind(kind)
        }
    }

    /// 从 snapshot 拆出每条配额的历史样本行。
    private func sampleRows(from snapshot: ProviderSnapshotResponse,
                            provider: Provider, capturedAt: Date) throws -> [QuotaSampleRow] {
        switch snapshot {
        case .current(_, let response):
            return try response.quotas.map { try sampleRow(generic: $0, provider: provider, capturedAt: capturedAt) }
        case .codex(let response):
            return try response.quotas.map { try sampleRow(generic: $0, provider: provider, capturedAt: capturedAt) }
        case .minimax(let response):
            return try (response.quotas + (response.weeklyQuotas ?? [])).map {
                try sampleRow(minimax: $0, provider: provider, capturedAt: capturedAt)
            }
        }
    }

    private func sampleRow(generic q: GenericQuota, provider: Provider, capturedAt: Date) throws -> QuotaSampleRow {
        QuotaSampleRow(provider: provider.rawValue, quotaName: q.name, capturedAt: capturedAt,
                       percent: q.value.percent, resetsAt: q.resetsAt, rawJSON: try jsonString(q))
    }

    private func sampleRow(minimax q: MiniMaxQuota, provider: Provider, capturedAt: Date) throws -> QuotaSampleRow {
        QuotaSampleRow(provider: provider.rawValue, quotaName: q.name, capturedAt: capturedAt,
                       percent: q.usagePercent, resetsAt: q.resetAt, rawJSON: try jsonString(q))
    }

    private func jsonString<T: Encodable>(_ value: T) throws -> String {
        String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    enum StoreError: LocalizedError {
        case unknownSnapshotKind(String)
        var errorDescription: String? {
            switch self {
            case .unknownSnapshotKind(let k): return "未知 snapshot kind：\(k)"
            }
        }
    }
}
#endif
