import XCTest
@testable import QuotaPalKit

/// 数据层统一存「已用」百分比，展示层一律显示「剩余」。
/// status 仍按已用派生，阈值与配色口径不随之反转。
final class CardMappingRemainingPercentTests: XCTestCase {
    private func provider(_ p: Provider) -> ProviderStatus {
        ProviderStatus(key: p.rawValue, name: p.displayName, description: "",
                       configured: true, autoDetectable: true,
                       pollingEnabled: true, dashboardVisible: true, isPolling: true)
    }

    /// utilization 是已用量，quotas 顺序即传入顺序。
    private func cards(_ used: [(String, Double)], provider p: Provider = .anthropic) -> [ProviderCardModel] {
        let now = Date()
        let quotas = used.map {
            GenericQuota(name: $0.0, displayName: $0.0, status: .healthy,
                         value: .utilization($0.1), resetsAt: now.addingTimeInterval(3_600))
        }
        let response = ProviderSnapshotResponse.current(
            provider: p, response: CurrentResponse(capturedAt: now, quotas: quotas, promo: nil))
        let stored = StoredSnapshot(capturedAt: now, response: response)
        let rebuilt = StoreSnapshotBuilder.build(from: stored, now: now)
        return CardMapping.cards(from: CardMapping.items(from: rebuilt, providerStatus: provider(p)))
    }

    func testUsedPercentIsDisplayedAsRemaining() {
        // 回归用例：Codex 周额度已用 0 应显示 100（剩余），而不是 0。
        let card = cards([("每周额度", 0)])[0]
        XCTAssertEqual(card.primary?.percent, 100)
    }

    func testFullyUsedShowsZeroRemaining() {
        let card = cards([("5 小时额度", 100)])[0]
        XCTAssertEqual(card.primary?.percent, 0)
        XCTAssertEqual(card.primary?.status, DisplayStatus.depleted)
    }

    /// 颜色/阈值仍以已用量判定：已用 88% → tight，展示剩余 12%。
    func testStatusStillDerivesFromUsage() {
        let card = cards([("5 小时额度", 88)])[0]
        XCTAssertEqual(card.primary?.percent, 12)
        XCTAssertEqual(card.primary?.status, DisplayStatus.tight)
    }

    /// 主额度取最紧张的那条：已用 90（剩 10）应压过已用 20（剩 80）。
    func testPrimaryPicksLeastRemaining() {
        let card = cards([("每周额度", 20), ("5 小时额度", 90)])[0]
        XCTAssertEqual(card.primary?.name, "5 小时额度")
        XCTAssertEqual(card.primary?.percent, 10)
        XCTAssertEqual(card.secondary?.percent, 80)
    }

    func testRemainingIsClampedIntoRange() {
        // 后端偶发上报超额（>100）时不应出现负的剩余量。
        let card = cards([("5 小时额度", 130)])[0]
        XCTAssertEqual(card.primary?.percent, 0)
    }
}
