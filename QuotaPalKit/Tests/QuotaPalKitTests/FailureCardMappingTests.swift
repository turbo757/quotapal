#if os(macOS)
import XCTest
@testable import QuotaPalKit

/// 失败原因要一路走到卡片：分类 → ProviderCardModel.failure → 副行文案，
/// 而不是在中途被丢掉、最后只剩一句「暂不可用」。
final class FailureCardMappingTests: XCTestCase {
    private func provider(_ p: Provider) -> ProviderStatus {
        ProviderStatus(key: p.rawValue, name: p.displayName, description: "",
                       configured: true, autoDetectable: true,
                       pollingEnabled: true, dashboardVisible: true, isPolling: true)
    }

    private func card(_ error: Error, kind: CollectFailureKind? = nil,
                      as p: Provider = .gemini) -> ProviderCardModel {
        let item = DashboardQuotaItem.failed(providerStatus: provider(p), error: error, kind: kind)
        return CardMapping.cards(from: [item])[0]
    }

    /// Gemini 实际故障：凭据在但缺 refresh_token。
    func testGeminiCredentialFailureSurfacesReLogin() {
        let c = card(LocalCredentialError.unreadable(
            tool: "Gemini CLI", detail: "refresh_token 缺失，请重新运行 gemini auth"))
        XCTAssertEqual(c.failure, .needsReLogin)
        XCTAssertEqual(c.displayStatus, .unavailable)
    }

    /// MiniMax 实际故障：key 不是 Token Plan key。
    func testMiniMaxKeyFailureSurfacesAPIKeyGroup() {
        let c = card(LocalCredentialError.unsupportedAPIKey(
            tool: "MiniMax", expectedPrefix: "sk-cp", sources: ["~/.minimax/config.yaml"]),
            as: .minimax)
        XCTAssertEqual(c.failure, .needsAPIKey)
    }

    /// Claude 代理托管：只能靠 statusline，提示保持 CC 运行。
    func testProxyManagedSurfacesItsOwnGroup() {
        let c = card(LocalCredentialError.proxyManaged(tool: "Claude Code"), as: .anthropic)
        XCTAssertEqual(c.failure, .proxyManaged)
        XCTAssertNotNil(c.failure?.hint)
    }

    /// 暂时性故障不给操作提示。
    func testTransientFailureCarriesNoHint() {
        let c = card(LocalCollectError.http(503))
        XCTAssertEqual(c.failure, .temporary)
        XCTAssertNil(c.failure?.hint)
    }

    /// 库里存的分类优先于按错误现场推断，保证冷启动读旧行时也拿得到。
    func testPersistedKindWinsOverInferred() {
        let c = card(StoredProviderError("随便一句历史文案"), kind: .apiKeyMissing)
        XCTAssertEqual(c.failure, .needsAPIKey)
    }

    /// 失败卡不该被标成「接口」——采集失败只是没数据，不代表 provider 是接口型。
    func testFailedCardIsNotLabelledAsAPI() {
        let c = card(LocalCredentialError.unreadable(tool: "Gemini CLI", detail: "x"))
        XCTAssertEqual(c.billing, .plan)
        XCTAssertNil(c.apiAvailable)
    }

    /// 旧行没有分类时退回通用文案，不崩也不误导。
    func testMissingKindFallsBackToNil() {
        let c = card(StoredProviderError("旧版本写入的文案"))
        XCTAssertEqual(c.failure, .temporary,
                       "无法归类的历史文案应落到 unknown → temporary")
    }
}
#endif
