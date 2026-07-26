//
//  QuotaStore.swift
//  QuotaPalKit
//
//  持久化抽象（仅 macOS）：采集 Agent 写入、HTTP/UI façade 读取的中间层。
//  Agent 依赖本协议而非具体实现，`GRDBQuotaStore` 是当前唯一实现 —— 这是
//  为未来云端同步预留的轻量存储抽象（算法/schema 不变）。
//
//  三层数据（survey §3.1）：
//  - quota_sample      ：每次成功 poll 的每条配额历史（burn rate 的数据基础，本增量只写不读）
//  - provider_snapshot ：每 provider 最新一次完整 snapshot blob（供 façade 忠实重建响应形状）
//  - provider_state    ：每 provider 的 poll 健康（last_ok / last_error / 连续失败数，供 staleness + §11 错误展示）
//

#if os(macOS)
import Foundation

/// 一条配额历史样本（quota_sample 行）。
public struct QuotaSampleRow: Sendable, Equatable {
    public let provider: String
    public let quotaName: String
    public let capturedAt: Date
    public let percent: Double?
    public let resetsAt: Date?
    public let rawJSON: String

    public init(provider: String, quotaName: String, capturedAt: Date,
                percent: Double?, resetsAt: Date?, rawJSON: String) {
        self.provider = provider
        self.quotaName = quotaName
        self.capturedAt = capturedAt
        self.percent = percent
        self.resetsAt = resetsAt
        self.rawJSON = rawJSON
    }
}

/// 每 provider 的 poll 健康状态（provider_state 行）。
public struct ProviderStateRow: Sendable, Equatable {
    public let provider: String
    public let lastOKAt: Date?
    public let lastAttemptAt: Date?
    public let lastError: String?
    /// 失败原因分类。旧行或未知取值为 nil，展示层退回通用文案。
    public let lastErrorKind: CollectFailureKind?
    public let consecutiveFailures: Int

    public init(provider: String, lastOKAt: Date?, lastAttemptAt: Date?,
                lastError: String?, lastErrorKind: CollectFailureKind? = nil,
                consecutiveFailures: Int) {
        self.provider = provider
        self.lastOKAt = lastOKAt
        self.lastAttemptAt = lastAttemptAt
        self.lastError = lastError
        self.lastErrorKind = lastErrorKind
        self.consecutiveFailures = consecutiveFailures
    }
}

/// 每 provider 最新一次完整 snapshot（provider_snapshot 行解码后）。
/// `capturedAt` 是该次 poll 时刻，façade 据此算 staleness。
public struct StoredSnapshot: Sendable {
    public let capturedAt: Date
    public let response: ProviderSnapshotResponse

    public init(capturedAt: Date, response: ProviderSnapshotResponse) {
        self.capturedAt = capturedAt
        self.response = response
    }
}

/// 已成功交给系统通知中心的事件记录。`eventID` 唯一约束负责跨轮询/重启去重；
/// 这里只记录“系统接受了通知请求”，不把它误称为已经展示或已经阅读。
public struct QuotaNotificationEventRow: Sendable, Equatable {
    public let eventID: String
    public let provider: String
    public let quotaName: String
    public let kind: String
    public let triggerAt: Date?
    public let requestedAt: Date

    public init(eventID: String, provider: String, quotaName: String, kind: String,
                triggerAt: Date?, requestedAt: Date) {
        self.eventID = eventID
        self.provider = provider
        self.quotaName = quotaName
        self.kind = kind
        self.triggerAt = triggerAt
        self.requestedAt = requestedAt
    }
}

/// 配额数据的持久化读写契约。所有方法同步阻塞（底层做 DB I/O），线程安全。
public protocol QuotaStore: Sendable {
    /// 记录一次成功 poll：upsert 最新 snapshot + 追加每条配额历史 + 标记 provider 健康。
    func recordSuccess(provider: Provider, snapshot: ProviderSnapshotResponse, capturedAt: Date) throws

    /// 记录一次失败 poll：写 last_error + 累加连续失败数（不动已有 snapshot/历史）。
    func recordFailure(provider: Provider, error: String,
                       kind: CollectFailureKind?, at date: Date) throws

    /// 读 provider 最新完整 snapshot（façade 重建响应用）；无则 nil。
    func latestSnapshot(provider: Provider) throws -> StoredSnapshot?

    /// 读 provider poll 健康；无则 nil。
    func providerState(provider: Provider) throws -> ProviderStateRow?

    /// 读某配额自 `since` 起的历史样本（burn rate 预留，本增量不消费）。
    func samples(provider: Provider, quotaName: String, since: Date) throws -> [QuotaSampleRow]

    /// 通知请求账本：系统通知中心成功接受请求后写入，防止每个 poll 重复提醒。
    func notificationEventExists(eventID: String) throws -> Bool
    func recordNotificationEvent(_ event: QuotaNotificationEventRow) throws
    func removeNotificationEvent(eventID: String) throws
    func clearNotificationEvents() throws

    /// 写操作变更流。每次 recordSuccess / recordFailure 写完都 yield 一次，
    /// 供 UI 侧（DashboardScreen）订阅并重新读 store —— 避免「后台 120s 拿到新数据，
    /// UI 仍停在旧帧」的体验问题。
    var changes: AsyncStream<Void> { get }
}
#endif
