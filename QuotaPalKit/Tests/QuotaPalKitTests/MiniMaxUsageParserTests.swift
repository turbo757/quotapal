#if os(macOS)
import Foundation
import XCTest
@testable import QuotaPalKit

final class MiniMaxUsageParserTests: XCTestCase {
    private let capturedAt = Date(timeIntervalSince1970: 1_700_000_000)

    func testUsesCurrentTokenPlanEndpoints() {
        XCTAssertEqual(
            MiniMaxUsageCollector.endpoint(region: "cn").absoluteString,
            "https://api.minimaxi.com/v1/token_plan/remains"
        )
        XCTAssertEqual(
            MiniMaxUsageCollector.endpoint(region: "global").absoluteString,
            "https://api.minimax.io/v1/token_plan/remains"
        )
    }

    func testParsesDataWrappedModelRemainsAndTreatsUsageCountAsRemaining() throws {
        let snapshot = try parse([
            "data": [
                "model_remains": [[
                    "model_name": "MiniMax-M3",
                    "current_interval_total_count": 600,
                    "current_interval_usage_count": 450,
                    "start_time": 1_700_000_000_000,
                    "end_time": 1_700_018_000_000,
                    "current_weekly_total_count": 6_000,
                    "current_weekly_usage_count": 5_100,
                    "weekly_start_time": 1_699_395_200_000,
                    "weekly_end_time": 1_700_000_000_000,
                ]],
            ],
            "base_resp": ["status_code": 0],
        ])

        XCTAssertEqual(snapshot.quotas.count, 1)
        XCTAssertEqual(snapshot.quotas[0].used, 150)
        XCTAssertEqual(snapshot.quotas[0].remaining, 450)
        XCTAssertEqual(snapshot.quotas[0].usagePercent, 25)
        XCTAssertEqual(snapshot.quotas[0].resetAt?.timeIntervalSince1970, 1_700_018_000)
        XCTAssertEqual(snapshot.weeklyQuotas?.first?.usagePercent, 15)
    }

    func testParsesGenericUsedAndTotalTokenPlanShape() throws {
        let snapshot = try parse([
            "data": [
                "plan_name": "Ultra",
                "window": [
                    "used": 35,
                    "total": 100,
                    "window_hours": 5,
                    "reset_at": 1_700_018_000,
                ],
            ],
            "base_resp": ["status_code": 0],
        ])

        XCTAssertEqual(snapshot.quotas.count, 1)
        XCTAssertEqual(snapshot.quotas[0].displayName, "Token Plan 5h")
        XCTAssertEqual(snapshot.quotas[0].used, 35)
        XCTAssertEqual(snapshot.quotas[0].remaining, 65)
        XCTAssertEqual(snapshot.quotas[0].usagePercent, 35)
        XCTAssertEqual(snapshot.quotas[0].resetAt?.timeIntervalSince1970, 1_700_018_000)
    }

    func testParsesFlatCurrentAndWeeklyTokenPlanWindows() throws {
        let snapshot = try parse([
            "data": [
                "current_interval_total_count": 100,
                "current_interval_usage_count": 98,
                "end_time": 1_700_018_000_000,
                "current_weekly_total_count": 1_000,
                "current_weekly_usage_count": 750,
                "weekly_end_time": 1_700_604_800_000,
            ],
            "base_resp": ["status_code": 0],
        ])

        XCTAssertEqual(snapshot.quotas.first?.usagePercent, 2)
        XCTAssertEqual(snapshot.quotas.first?.displayName, "Token Plan")
        XCTAssertEqual(snapshot.weeklyQuotas?.first?.usagePercent, 25)
        XCTAssertEqual(snapshot.weeklyQuotas?.first?.displayName, "Token Plan Weekly")
    }

    func testInvertsUsagePercentBecauseMiniMaxReportsRemainingPercent() throws {
        let snapshot = try parse([
            "data": ["usage_percent": 98, "window_hours": 5],
            "base_resp": ["status_code": 0],
        ])

        XCTAssertEqual(snapshot.quotas.first?.usagePercent, 2)
        XCTAssertEqual(snapshot.quotas.first?.remaining, 98)
    }

    func testSurfacesProviderBusinessErrorMessage() throws {
        XCTAssertThrowsError(try parse([
            "base_resp": [
                "status_code": 2062,
                "status_msg": "no active token plan subscription",
            ],
        ])) { error in
            XCTAssertEqual(
                (error as? LocalizedError)?.errorDescription,
                "响应解析失败：MiniMax API error 2062: no active token plan subscription"
            )
        }
    }

    func testRejectsUnsupportedPayload() throws {
        XCTAssertThrowsError(try parse([
            "data": ["foo": "bar"],
            "base_resp": ["status_code": 0],
        ]))
    }

    private func parse(_ object: [String: Any]) throws -> MiniMaxSnapshot {
        let data = try JSONSerialization.data(withJSONObject: object)
        return try MiniMaxUsageParser.parse(data, capturedAt: capturedAt)
    }
}
#endif
