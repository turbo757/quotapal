#if os(macOS)
import XCTest
@testable import QuotaPalKit

/// 文档占位符等同没配过，该 provider 不进面板；
/// 真实但类型不对的 key 仍要提示，那才是用户需要动手改的。
final class MiniMaxPlaceholderKeyTests: XCTestCase {
    private func isPlaceholder(_ s: String) -> Bool {
        MiniMaxCredentials.looksLikePlaceholderKey(s)
    }

    /// 本机两个配置里的实际值。
    func testRealWorldPlaceholderIsDetected() {
        XCTAssertTrue(isPlaceholder("sk-xxx"))
    }

    func testCommonPlaceholderMarkers() {
        for s in ["sk-xxxxxxxxxxxx", "your-api-key-here", "sk-YOUR-KEY",
                  "<your-key>", "sk-example-key", "changeme-please", "sk-placeholder"] {
            XCTAssertTrue(isPlaceholder(s), "\(s) 应判为占位符")
        }
    }

    func testShortValuesAreTreatedAsPlaceholder() {
        XCTAssertTrue(isPlaceholder("sk-cp"))
        XCTAssertTrue(isPlaceholder("abc"))
    }

    /// 长度足够且无占位符特征的真实 key 不能被误杀，
    /// 否则类型填错时会被静默隐藏，用户永远不知道哪里出了问题。
    /// 样本刻意短于仓库密钥扫描阈值（`sk-` 后 20 字符），避免误报。
    func testRealLookingKeysAreNotPlaceholders() {
        XCTAssertFalse(isPlaceholder("sk-cp-a1b2c3d4e5"))
        XCTAssertFalse(isPlaceholder("sk-ab12cd34ef56"))
    }
}
#endif
