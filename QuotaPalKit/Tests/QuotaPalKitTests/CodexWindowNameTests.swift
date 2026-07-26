#if os(macOS)
import XCTest
@testable import QuotaPalKit

/// Codex 的 primary_window 在不同套餐下窗口长度不同（实测 Plus 为 7 天），
/// 展示名必须按 limit_window_seconds 判定，不能按位置硬编码。
final class CodexWindowNameTests: XCTestCase {
    private func name(_ seconds: Double?, fallback: String = "5 小时额度") -> String {
        CodexUsageCollector.windowName(seconds, fallback: fallback)
    }

    func testWeeklyWindowIsNotLabelledFiveHour() {
        // 回归用例：Plus 账号 primary_window = 604800，曾被误标为“5 小时额度”。
        XCTAssertEqual(name(604800), "每周额度")
    }

    func testFiveHourWindow() {
        XCTAssertEqual(name(18000), "5 小时额度")
    }

    func testFractionalHourWindow() {
        XCTAssertEqual(name(5400), "1.5 小时额度")
    }

    func testMultiDayWindowFallsBackToDays() {
        XCTAssertEqual(name(30 * 86400), "30 天额度")
    }

    func testMissingFieldKeepsPositionalFallback() {
        XCTAssertEqual(name(nil), "5 小时额度")
        XCTAssertEqual(name(nil, fallback: "每周额度"), "每周额度")
        XCTAssertEqual(name(0), "5 小时额度")
    }
}
#endif
