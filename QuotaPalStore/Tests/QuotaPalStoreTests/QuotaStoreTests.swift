//
//  QuotaStoreTests.swift
//  QuotaPalStoreTests
//
//  基础数据层单测（仅 macOS）：migration / 写读 / 失败计数 / staleness 计算。
//  GRDBQuotaStore 在 QuotaPalStore；模型与 StoreSnapshotBuilder 在 QuotaPalKit。
//

#if os(macOS)
import XCTest
import QuotaPalKit
@testable import QuotaPalStore

final class QuotaStoreTests: XCTestCase {

    // MARK: helpers

    private func anthropicSnapshot(percent: Double = 42, capturedAt: Date) -> ProviderSnapshotResponse {
        let q = GenericQuota(name: "five_hour", displayName: "5 小时额度",
                             status: .healthy, value: .utilization(percent),
                             resetsAt: capturedAt.addingTimeInterval(3600))
        return .current(provider: .anthropic,
                        response: CurrentResponse(capturedAt: capturedAt, quotas: [q], promo: nil))
    }

    private func codexSnapshot(capturedAt: Date) -> ProviderSnapshotResponse {
        let q = GenericQuota(name: "primary", displayName: "5 小时额度",
                             status: .healthy, value: .utilization(10), resetsAt: nil)
        return .codex(response: CodexSnapshot(accountId: 0, capturedAt: capturedAt,
                                              creditsBalance: 0, planType: "plus", quotas: [q]))
    }

    // MARK: tests

    func testMigrationEmptyReadsReturnNil() throws {
        let store = try GRDBQuotaStore(inMemory: true)
        XCTAssertNil(try store.latestSnapshot(provider: .anthropic))
        XCTAssertNil(try store.providerState(provider: .anthropic))
        XCTAssertTrue(try store.samples(provider: .anthropic, quotaName: "five_hour",
                                        since: .distantPast).isEmpty)
    }

    func testRecordSuccessThenLatestSnapshotAndSamples() throws {
        let store = try GRDBQuotaStore(inMemory: true)
        let captured = Date()
        try store.recordSuccess(provider: .anthropic,
                                snapshot: anthropicSnapshot(percent: 42, capturedAt: captured),
                                capturedAt: captured)

        let stored = try XCTUnwrap(try store.latestSnapshot(provider: .anthropic))
        guard case .current(let provider, let r) = stored.response else {
            return XCTFail("expected .current")
        }
        XCTAssertEqual(provider, .anthropic)
        XCTAssertEqual(r.quotas.first?.name, "five_hour")

        let rows = try store.samples(provider: .anthropic, quotaName: "five_hour", since: .distantPast)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(try XCTUnwrap(rows.first?.percent), 42, accuracy: 0.001)

        let state = try XCTUnwrap(try store.providerState(provider: .anthropic))
        XCTAssertEqual(state.consecutiveFailures, 0)
        XCTAssertNil(state.lastError)
        XCTAssertNotNil(state.lastOKAt)
    }

    func testHistoryAccumulates() throws {
        let store = try GRDBQuotaStore(inMemory: true)
        let now = Date()
        try store.recordSuccess(provider: .anthropic,
                                snapshot: anthropicSnapshot(percent: 10, capturedAt: now.addingTimeInterval(-120)),
                                capturedAt: now.addingTimeInterval(-120))
        try store.recordSuccess(provider: .anthropic,
                                snapshot: anthropicSnapshot(percent: 20, capturedAt: now),
                                capturedAt: now)
        // 两次 poll → 两条历史；但 latestSnapshot 只保留最新一份 blob。
        let rows = try store.samples(provider: .anthropic, quotaName: "five_hour", since: .distantPast)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.map(\.percent).compactMap { $0 }, [10, 20])
    }

    func testRecordFailureIncrementsAndSuccessResets() throws {
        let store = try GRDBQuotaStore(inMemory: true)
        try store.recordFailure(provider: .codex, error: "接口返回 401",
                                kind: .authRejected, at: Date())
        var st = try XCTUnwrap(try store.providerState(provider: .codex))
        XCTAssertEqual(st.consecutiveFailures, 1)
        XCTAssertEqual(st.lastError, "接口返回 401")
        // 分类需随文本一起落库，展示层据此给出「需重新登录」而非「暂不可用」。
        XCTAssertEqual(st.lastErrorKind, .authRejected)

        try store.recordFailure(provider: .codex, error: "接口返回 401",
                                kind: .authRejected, at: Date())
        st = try XCTUnwrap(try store.providerState(provider: .codex))
        XCTAssertEqual(st.consecutiveFailures, 2)

        try store.recordSuccess(provider: .codex, snapshot: codexSnapshot(capturedAt: Date()), capturedAt: Date())
        st = try XCTUnwrap(try store.providerState(provider: .codex))
        XCTAssertEqual(st.consecutiveFailures, 0)
        XCTAssertNil(st.lastError)
        XCTAssertNotNil(st.lastOKAt)
    }

    func testBuilderInjectsStaleness() throws {
        let store = try GRDBQuotaStore(inMemory: true)
        let captured = Date().addingTimeInterval(-35 * 60)   // 35 分钟前
        try store.recordSuccess(provider: .anthropic,
                                snapshot: anthropicSnapshot(percent: 50, capturedAt: captured),
                                capturedAt: captured)

        let stored = try XCTUnwrap(try store.latestSnapshot(provider: .anthropic))
        guard case .current(_, let r) = StoreSnapshotBuilder.build(from: stored) else {
            return XCTFail("expected .current")
        }
        let q = try XCTUnwrap(r.quotas.first)
        XCTAssertEqual(q.isStale, true)
        XCTAssertEqual(q.status, .stale)
        XCTAssertEqual(try XCTUnwrap(q.ageSeconds), 2100, accuracy: 60)
        XCTAssertNotNil(q.lastUpdatedAt)
    }

    func testBuilderFreshNotStale() throws {
        let store = try GRDBQuotaStore(inMemory: true)
        let captured = Date()
        try store.recordSuccess(provider: .anthropic,
                                snapshot: anthropicSnapshot(percent: 50, capturedAt: captured),
                                capturedAt: captured)
        let stored = try XCTUnwrap(try store.latestSnapshot(provider: .anthropic))
        guard case .current(_, let r) = StoreSnapshotBuilder.build(from: stored) else {
            return XCTFail("expected .current")
        }
        XCTAssertEqual(r.quotas.first?.isStale, false)
    }

    func testNotificationEventLedgerDeduplicatesAndClears() throws {
        let store = try GRDBQuotaStore(inMemory: true)
        let event = QuotaNotificationEventRow(
            eventID: "qp.alert.anthropic.five_hour.warning.reset-1",
            provider: "anthropic",
            quotaName: "five_hour",
            kind: "warning",
            triggerAt: Date(timeIntervalSince1970: 1_700_000_000),
            requestedAt: Date(timeIntervalSince1970: 1_699_999_000)
        )

        XCTAssertFalse(try store.notificationEventExists(eventID: event.eventID))
        try store.recordNotificationEvent(event)
        try store.recordNotificationEvent(event) // INSERT OR IGNORE：同事件只保留一份。
        XCTAssertTrue(try store.notificationEventExists(eventID: event.eventID))

        try store.removeNotificationEvent(eventID: event.eventID)
        XCTAssertFalse(try store.notificationEventExists(eventID: event.eventID))

        try store.recordNotificationEvent(event)
        try store.clearNotificationEvents()
        XCTAssertFalse(try store.notificationEventExists(eventID: event.eventID))
    }
}
#endif
