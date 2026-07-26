import XCTest
@testable import QuotaPalKit

/// 三份文案表必须严格对齐。漏译会让界面显示裸 key；占位符个数或类型不一致
/// 会让 String(format:) 输出乱码，甚至读到越界参数而崩溃。
final class LocalizationParityTests: XCTestCase {
    private let languages: [AppLanguage] = [.simplifiedChinese, .traditionalChinese, .english]

    /// 直接读 .strings 而非走查表函数：查表在缺 key 时会回退，掩盖漏译。
    private func table(_ language: AppLanguage) throws -> [String: String] {
        let bundle = Localization.bundle(for: language)
        let url = try XCTUnwrap(bundle.url(forResource: "Localizable", withExtension: "strings"),
                                "\(language.rawValue) 缺少 Localizable.strings")
        let raw = try Data(contentsOf: url)
        let parsed = try PropertyListSerialization.propertyList(from: raw, format: nil)
        return try XCTUnwrap(parsed as? [String: String])
    }

    func testAllLanguagesDefineTheSameKeys() throws {
        let reference = Set(try table(.simplifiedChinese).keys)
        XCTAssertFalse(reference.isEmpty)
        for language in languages.dropFirst() {
            let keys = Set(try table(language).keys)
            XCTAssertEqual(keys, reference,
                           "\(language.rawValue) 缺 \(reference.subtracting(keys).sorted())，"
                           + "多 \(keys.subtracting(reference).sorted())")
        }
    }

    /// %d 与 %@ 不可互换：类型错配会读错参数。
    func testPlaceholdersMatchAcrossLanguages() throws {
        let pattern = try NSRegularExpression(pattern: "%(?:\\d+\\$)?([@d])")
        func specifiers(_ text: String) -> [String] {
            let range = NSRange(text.startIndex..., in: text)
            return pattern.matches(in: text, range: range).compactMap {
                Range($0.range(at: 1), in: text).map { String(text[$0]) }
            }.sorted()
        }
        let reference = try table(.simplifiedChinese)
        for language in languages.dropFirst() {
            let other = try table(language)
            for (key, zh) in reference {
                XCTAssertEqual(specifiers(other[key] ?? ""), specifiers(zh),
                               "[\(key)] 在 \(language.rawValue) 的占位符与简体不一致")
            }
        }
    }

    /// 译文不得为空，否则界面出现空白控件。
    func testNoEmptyTranslations() throws {
        for language in languages {
            for (key, value) in try table(language) {
                XCTAssertFalse(value.trimmingCharacters(in: .whitespaces).isEmpty,
                               "[\(key)] 在 \(language.rawValue) 为空")
            }
        }
    }

    /// 除少数专有名词外，英文表不应残留中文——那是漏翻。
    func testEnglishTableHasNoChineseText() throws {
        let chinese = try NSRegularExpression(pattern: "[\\u4e00-\\u9fa5]")
        for (key, value) in try table(.english) {
            let range = NSRange(value.startIndex..., in: value)
            XCTAssertEqual(chinese.numberOfMatches(in: value, range: range), 0,
                           "[\(key)] 英文译文里残留中文：\(value)")
        }
    }
}
