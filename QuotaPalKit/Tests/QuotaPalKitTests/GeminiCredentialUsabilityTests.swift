#if os(macOS)
import XCTest
@testable import QuotaPalKit

/// 一份已过期又无法续期的凭据从未生效过，等同未登录。
/// 若判成「登录后失效」，卡片会提示用户去重新登录一个可能根本没装的工具。
final class GeminiCredentialUsabilityTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func millis(_ offset: TimeInterval) -> Double {
        (now.addingTimeInterval(offset)).timeIntervalSince1970 * 1000
    }

    private func usable(token: String? = "t", expiry: Double?, refresh: String?) -> Bool {
        GeminiCredentials.isUsable(accessToken: token, expiryDateMillis: expiry,
                                   refreshToken: refresh, now: now)
    }

    /// 本机实际情况：残留桩文件，token 过期且无 refresh_token。
    func testExpiredWithoutRefreshTokenIsNotUsable() {
        XCTAssertFalse(usable(token: "refreshed-access-token-xyz",
                              expiry: millis(-86_400), refresh: nil))
    }

    func testExpiredButRefreshableIsUsable() {
        XCTAssertTrue(usable(expiry: millis(-86_400), refresh: "r"))
    }

    func testUnexpiredIsUsableEvenWithoutRefreshToken() {
        XCTAssertTrue(usable(expiry: millis(3_600), refresh: nil))
    }

    func testEmptyAccessTokenIsNotUsable() {
        XCTAssertFalse(usable(token: "", expiry: millis(3_600), refresh: "r"))
        XCTAssertFalse(usable(token: nil, expiry: millis(3_600), refresh: "r"))
    }

    /// 没有到期时间时不做过期推断，保持可用。
    func testMissingExpiryIsTreatedAsNotExpired() {
        XCTAssertTrue(usable(expiry: nil, refresh: nil))
    }

    func testEmptyRefreshTokenCountsAsAbsent() {
        XCTAssertFalse(usable(expiry: millis(-1), refresh: ""))
    }
}
#endif
