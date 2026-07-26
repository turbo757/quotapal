#if os(macOS)
import XCTest
@testable import QuotaPalKit

final class QuotaNotificationEvaluatorTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func observation(percent: Double, resetAt: Date? = nil) -> QuotaNotificationObservation {
        QuotaNotificationObservation(provider: .anthropic, quotaName: "five_hour",
                                     displayName: "5 小时额度", percent: percent, resetAt: resetAt)
    }

    func testDisabledPolicyProducesNothing() {
        let result = QuotaNotificationEvaluator.evaluate(
            observation(percent: 100), policy: QuotaNotificationPolicy(isEnabled: false), now: now
        )
        XCTAssertTrue(result.intents.isEmpty)
        XCTAssertTrue(result.eventIDsToRearm.isEmpty)
    }

    func testWarningIntentAtConfiguredThreshold() throws {
        let result = QuotaNotificationEvaluator.evaluate(
            observation(percent: 95, resetAt: now.addingTimeInterval(3600)),
            policy: QuotaNotificationPolicy(isEnabled: true), now: now
        )
        let warning = try XCTUnwrap(result.intents.first { $0.kind == .warning })
        XCTAssertEqual(warning.delivery, .immediate)
        XCTAssertTrue(warning.title.contains("即将用尽"))
    }

    func testExhaustedSuppressesWarningForSameSnapshot() throws {
        let result = QuotaNotificationEvaluator.evaluate(
            observation(percent: 100, resetAt: now.addingTimeInterval(3600)),
            policy: QuotaNotificationPolicy(isEnabled: true), now: now
        )
        XCTAssertNotNil(result.intents.first { $0.kind == .exhausted })
        XCTAssertNil(result.intents.first { $0.kind == .warning })
    }

    func testResetSoonSchedulesAtLeadTime() throws {
        let reset = now.addingTimeInterval(3600)
        let result = QuotaNotificationEvaluator.evaluate(
            observation(percent: 20, resetAt: reset),
            policy: QuotaNotificationPolicy(isEnabled: true, resetLeadTime: 15 * 60), now: now
        )
        let intent = try XCTUnwrap(result.intents.first { $0.kind == .resetSoon })
        guard case .scheduled(let fireAt) = intent.delivery else {
            return XCTFail("expected scheduled delivery")
        }
        XCTAssertEqual(fireAt.timeIntervalSince1970, reset.addingTimeInterval(-15 * 60).timeIntervalSince1970,
                       accuracy: 0.01)
    }

    func testResetInsideLeadWindowSchedulesImmediatelyAfterNow() throws {
        let result = QuotaNotificationEvaluator.evaluate(
            observation(percent: 20, resetAt: now.addingTimeInterval(5 * 60)),
            policy: QuotaNotificationPolicy(isEnabled: true, resetLeadTime: 15 * 60), now: now
        )
        let intent = try XCTUnwrap(result.intents.first { $0.kind == .resetSoon })
        XCTAssertEqual(try XCTUnwrap(intent.triggerAt).timeIntervalSince(now), 1, accuracy: 0.01)
    }

    func testUnknownCycleRearmsAfterHysteresisDrop() {
        let result = QuotaNotificationEvaluator.evaluate(
            observation(percent: 80), policy: QuotaNotificationPolicy(isEnabled: true), now: now
        )
        XCTAssertEqual(result.eventIDsToRearm.count, 2)
        XCTAssertTrue(result.intents.isEmpty)
    }

    func testSnapshotNormalizationIncludesMiniMaxWeeklyQuota() {
        let quota = MiniMaxQuota(name: "token_plan", displayName: "Token Plan 5h",
                                 status: .healthy, isWeekly: false, used: 20, remaining: 80,
                                 total: 100, usagePercent: 20, currentRate: nil,
                                 projectedUsage: nil, resetAt: now, timeUntilReset: nil,
                                 timeUntilResetSeconds: nil, windowStart: nil, windowEnd: nil)
        let weekly = MiniMaxQuota(name: "token_plan_weekly", displayName: "Token Plan Weekly",
                                  status: .healthy, isWeekly: true, used: 50, remaining: 50,
                                  total: 100, usagePercent: 50, currentRate: nil,
                                  projectedUsage: nil, resetAt: now, timeUntilReset: nil,
                                  timeUntilResetSeconds: nil, windowStart: nil, windowEnd: nil)
        let snapshot = ProviderSnapshotResponse.minimax(response: MiniMaxSnapshot(
            capturedAt: now, quotas: [quota], weeklyQuotas: [weekly], sharedQuota: false
        ))
        let values = QuotaNotificationEvaluator.observations(provider: .minimax, snapshot: snapshot)
        XCTAssertEqual(values.map(\.quotaName), ["token_plan", "token_plan_weekly"])
    }

}
#endif
