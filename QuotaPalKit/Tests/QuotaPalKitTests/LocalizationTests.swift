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

    // MARK: 格式化占位符

    /// String(format:) 的占位符必须与实参类型严格匹配，错配会输出乱码甚至崩溃。
    func testFormatSpecifiersProduceExpectedText() {
        XCTAssertEqual(String(format: Localization.string("countdown.days", language: .simplifiedChinese), 3),
                       "3 天")
        XCTAssertEqual(String(format: Localization.string("countdown.hoursMinutes", language: .simplifiedChinese), 4, 27),
                       "4 小时 27 分")
        XCTAssertEqual(String(format: Localization.string("collect.httpError", language: .simplifiedChinese), 503),
                       "接口返回 503")
        XCTAssertEqual(String(format: Localization.string("quota.hours", language: .simplifiedChinese), "1.5"),
                       "1.5 小时额度")
    }

    /// 通知正文里的百分号需转义为 %%，否则会被当成占位符吞掉。
    func testPercentSignSurvivesFormatting() {
        let body = String(format: Localization.string("notify.warning.body", language: .simplifiedChinese),
                          "5 小时额度", "88")
        XCTAssertEqual(body, "5 小时额度 已使用 88%。")
    }

    /// 多参数凭据错误按位置占位，顺序不能错。
    func testPositionalArgumentsKeepOrder() {
        let text = String(format: Localization.string("cred.unreadable", language: .simplifiedChinese),
                          "Gemini CLI", "refresh_token 缺失")
        XCTAssertEqual(text, "Gemini CLI 凭据无法读取：refresh_token 缺失")
    }
}
