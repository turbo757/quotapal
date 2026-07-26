import XCTest
@testable import QuotaPalKit

final class LocalizationTests: XCTestCase {
    /// 三种语言必须真的解析到各自 .lproj，而不是全都回落到包默认。
    func testEachLanguageResolvesItsOwnBundle() {
        XCTAssertEqual(Localization.string("probe.subscription", language: .simplifiedChinese), "订阅")
        XCTAssertEqual(Localization.string("probe.subscription", language: .traditionalChinese), "訂閱")
        XCTAssertEqual(Localization.string("probe.subscription", language: .english), "Subscription")
    }

    func testMissingKeyFallsBackToKeyItself() {
        // 返回 key 本身，便于在测试与人工检查中暴露漏迁移的文案。
        XCTAssertEqual(Localization.string("no.such.key.exists", language: .english),
                       "no.such.key.exists")
    }

    /// system 必须落到受支持的三种之一，不能返回 "system"。
    func testSystemResolvesToASupportedCode() {
        let code = AppLanguage.system.resolvedCode
        XCTAssertTrue(["zh-Hans", "zh-Hant", "en"].contains(code), "得到 \(code)")
    }

    func testNonSystemResolvedCodeIsItsRawValue() {
        XCTAssertEqual(AppLanguage.simplifiedChinese.resolvedCode, "zh-Hans")
        XCTAssertEqual(AppLanguage.traditionalChinese.resolvedCode, "zh-Hant")
        XCTAssertEqual(AppLanguage.english.resolvedCode, "en")
    }

    /// 选择器里各语言用自己的文字标注，用户在看不懂当前界面时也能认出。
    func testDisplayNamesAreSelfDescribing() {
        XCTAssertEqual(AppLanguage.simplifiedChinese.displayName, "简体中文")
        XCTAssertEqual(AppLanguage.traditionalChinese.displayName, "繁體中文")
        XCTAssertEqual(AppLanguage.english.displayName, "English")
    }

    func testAllCasesCoverSystemPlusThreeLanguages() {
        XCTAssertEqual(AppLanguage.allCases.count, 4)
    }
}
