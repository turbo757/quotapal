#if os(macOS)
import XCTest
@testable import QuotaPalKit

final class CollectFailureKindTests: XCTestCase {
    private func kind(_ error: Error) -> CollectFailureKind { CollectFailureKind.classify(error) }

    // MARK: 技术成因分类（内部诊断用，保留细分）

    func testCredentialErrorsMapToDistinctKinds() {
        XCTAssertEqual(kind(LocalCredentialError.notFound(tool: "Kimi")), .notConfigured)
        XCTAssertEqual(kind(LocalCredentialError.missingAPIKey(
            tool: "MiniMax", variable: "MINIMAX_API_KEY", checkedPaths: [])), .apiKeyMissing)
        XCTAssertEqual(kind(LocalCredentialError.unsupportedAPIKey(
            tool: "MiniMax", expectedPrefix: "sk-cp", sources: [])), .apiKeyUnsupported)
        XCTAssertEqual(kind(LocalCredentialError.unreadable(
            tool: "Gemini CLI", detail: "refresh_token 缺失")), .credentialInvalid)
        XCTAssertEqual(kind(LocalCredentialError.proxyManaged(tool: "Claude Code")), .proxyManaged)
    }

    func testHTTPStatusSplitsIntoAuthRateLimitAndService() {
        XCTAssertEqual(kind(LocalCollectError.http(401)), .authRejected)
        XCTAssertEqual(kind(LocalCollectError.http(403)), .authRejected)
        XCTAssertEqual(kind(LocalCollectError.http(429)), .rateLimited)
        XCTAssertEqual(kind(LocalCollectError.http(500)), .serviceError)
        XCTAssertEqual(kind(LocalCollectError.http(404)), .serviceError)
    }

    func testDecodeAndNetworkErrors() {
        XCTAssertEqual(kind(LocalCollectError.decode("bad json")), .responseFormat)
        XCTAssertEqual(kind(URLError(.notConnectedToInternet)), .network)
        XCTAssertEqual(kind(URLError(.timedOut)), .network)
        XCTAssertEqual(kind(NSError(domain: NSURLErrorDomain, code: -1009)), .network)
    }

    func testUnknownFallback() {
        XCTAssertEqual(kind(NSError(domain: "com.example.whatever", code: 1)), .unknown)
    }

    // MARK: 展示折叠（按用户能做什么）

    /// 未登录与需重新登录必须保持区分，二者对用户的含义不同。
    func testNeverLoggedInIsDistinctFromExpiredCredential() {
        XCTAssertEqual(CollectFailureKind.notConfigured.display, .needsLogin)
        XCTAssertEqual(CollectFailureKind.credentialInvalid.display, .needsReLogin)
        XCTAssertNotEqual(CollectFailureDisplay.needsLogin.title,
                          CollectFailureDisplay.needsReLogin.title)
    }

    /// 401/403 与凭据失效对用户是同一件事：重新登录。
    func testAuthRejectedFoldsIntoReLogin() {
        XCTAssertEqual(CollectFailureKind.authRejected.display, .needsReLogin)
    }

    func testAPIKeyProblemsFoldTogether() {
        XCTAssertEqual(CollectFailureKind.apiKeyMissing.display, .needsAPIKey)
        XCTAssertEqual(CollectFailureKind.apiKeyUnsupported.display, .needsAPIKey)
    }

    /// 用户无从下手的几类一律折叠成「暂时取不到数据」，不外露技术说法。
    func testUnactionableKindsFoldIntoTemporary() {
        for k in [CollectFailureKind.rateLimited, .serviceError, .network,
                  .responseFormat, .unknown] {
            XCTAssertEqual(k.display, .temporary, "\(k) 应折叠为 temporary")
            XCTAssertNil(k.display.hint, "\(k) 不应给出用户做不到的提示")
            XCTAssertFalse(k.display.needsUserAction)
        }
    }

    /// 本机实际两例：Gemini 缺 refresh_token、MiniMax key 类型不对，都要用户动手。
    func testRealWorldFailuresAreActionable() {
        let gemini = kind(LocalCredentialError.unreadable(
            tool: "Gemini CLI", detail: "refresh_token 缺失，请重新运行 gemini auth"))
        XCTAssertEqual(gemini.display, .needsReLogin)
        XCTAssertTrue(gemini.display.needsUserAction)

        let minimax = kind(LocalCredentialError.unsupportedAPIKey(
            tool: "MiniMax", expectedPrefix: "sk-cp", sources: ["~/.minimax/config.yaml"]))
        XCTAssertEqual(minimax.display, .needsAPIKey)
        XCTAssertTrue(minimax.display.needsUserAction)
    }

    func testEveryKindMapsToADisplayWithTitle() {
        for k in CollectFailureKind.allCases {
            XCTAssertFalse(k.display.title.isEmpty, "\(k) 的展示分组缺少 title")
        }
        for d in CollectFailureDisplay.allCases {
            XCTAssertFalse(d.title.isEmpty, "\(d) 缺少 title")
        }
    }
}
#endif
