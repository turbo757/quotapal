#if os(macOS)
import XCTest
@testable import QuotaPalKit

/// 展示名必须在渲染时推导，而不是采集时定型随快照落库；
/// 否则切换界面语言后旧快照仍显示旧语言，历史样本也会因语言不同被当成不同额度。
final class QuotaLabelTests: XCTestCase {
    private func provider(_ p: Provider) -> ProviderStatus {
        ProviderStatus(key: p.rawValue, name: p.displayName, description: "",
                       configured: true, autoDetectable: true,
                       pollingEnabled: true, dashboardVisible: true, isPolling: true)
    }

    /// 窗口长度优先：即使落库时的 displayName 是简体，也按当前语言重新推导。
    func testWindowSecondsWinsOverPersistedDisplayName() {
        XCTAssertEqual(
            QuotaLabel.text(name: "primary", windowSeconds: 604800, fallback: "每周额度"),
            L("quota.weekly"))
        XCTAssertEqual(
            QuotaLabel.text(name: "primary", windowSeconds: 18000, fallback: "每周额度"),
            String(format: L("quota.hours"), "5"))
    }

    /// 无窗口信息时按稳定标识查表，仍能本地化。
    func testKnownStableNamesAreLocalizedWithoutWindow() {
        XCTAssertEqual(QuotaLabel.text(name: "five_hour", windowSeconds: nil, fallback: "旧文案"),
                       L("quota.fiveHour"))
        XCTAssertEqual(QuotaLabel.text(name: "seven_day", windowSeconds: nil, fallback: "旧文案"),
                       L("quota.weekly"))
    }

    /// 既无窗口也非已知标识时回退落库文案，不能退化成裸 key。
    func testUnknownNameFallsBackToPersistedText()  {
        XCTAssertEqual(QuotaLabel.text(name: "Auto Mode", windowSeconds: nil, fallback: "Auto Mode"),
                       "Auto Mode")
    }

    /// windowSeconds 需随快照往返，否则老快照读回来无从推导。
    func testWindowSecondsSurvivesCodableRoundTrip() throws {
        let quota = GenericQuota(name: "primary", displayName: "每周额度", status: .healthy,
                                 value: .utilization(31), windowSeconds: 604800)
        let data = try JSONEncoder().encode(quota)
        let back = try JSONDecoder().decode(GenericQuota.self, from: data)
        XCTAssertEqual(back.windowSeconds, 604800)
    }

    /// 老快照没有该字段时解码不能失败。
    func testDecodingSnapshotWithoutWindowSecondsStillWorks() throws {
        let json = #"{"name":"seven_day","displayName":"每周额度","status":"healthy","utilization":19}"#
        let quota = try JSONDecoder().decode(GenericQuota.self, from: Data(json.utf8))
        XCTAssertNil(quota.windowSeconds)
        XCTAssertEqual(QuotaLabel.text(name: quota.name, windowSeconds: quota.windowSeconds,
                                       fallback: quota.displayName),
                       L("quota.weekly"))
    }

    /// 端到端：快照经 CardMapping 后，卡片上的额度名按当前语言给出。
    func testCardUsesDerivedLabel() {
        let now = Date()
        let quota = GenericQuota(name: "five_hour", displayName: "落库时的旧文案",
                                 status: .healthy, value: .utilization(16),
                                 resetsAt: now.addingTimeInterval(3600),
                                 windowSeconds: 5 * 3600)
        let response = ProviderSnapshotResponse.current(
            provider: .anthropic,
            response: CurrentResponse(capturedAt: now, quotas: [quota], promo: nil))
        let stored = StoredSnapshot(capturedAt: now, response: response)
        let rebuilt = StoreSnapshotBuilder.build(from: stored, now: now)
        let cards = CardMapping.cards(from: CardMapping.items(from: rebuilt,
                                                             providerStatus: provider(.anthropic)))
        XCTAssertEqual(cards[0].primary?.name, String(format: L("quota.hours"), "5"))
        XCTAssertNotEqual(cards[0].primary?.name, "落库时的旧文案")
    }
}
#endif
