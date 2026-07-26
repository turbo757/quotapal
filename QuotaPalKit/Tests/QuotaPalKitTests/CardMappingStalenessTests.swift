import XCTest
@testable import QuotaPalKit

final class CardMappingStalenessTests: XCTestCase {
    func testStaleSnapshotWithResetDateHidesExpiredQuotaValues() {
        let capturedAt = Date(timeIntervalSince1970: 1_720_000_000)
        let now = capturedAt.addingTimeInterval(StoreSnapshotBuilder.staleThreshold + 1)
        let quota = GenericQuota(
            name: "seven_day",
            displayName: "每周额度",
            status: .healthy,
            value: .utilization(62),
            resetsAt: now.addingTimeInterval(3_600)
        )
        let response = ProviderSnapshotResponse.current(
            provider: .anthropic,
            response: CurrentResponse(capturedAt: capturedAt, quotas: [quota], promo: nil)
        )
        let stored = StoredSnapshot(capturedAt: capturedAt, response: response)
        let rebuilt = StoreSnapshotBuilder.build(from: stored, now: now)
        let provider = ProviderStatus(
            key: Provider.anthropic.rawValue,
            name: Provider.anthropic.displayName,
            description: "",
            configured: true,
            autoDetectable: true,
            pollingEnabled: true,
            dashboardVisible: true,
            isPolling: true
        )

        let cards = CardMapping.cards(
            from: CardMapping.items(from: rebuilt, providerStatus: provider)
        )

        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards[0].displayStatus, DisplayStatus.stale)
        XCTAssertNil(cards[0].primary)
        XCTAssertNil(cards[0].secondary)
        XCTAssertEqual(cards[0].lastValidText, "暂无获取到")
    }
}
