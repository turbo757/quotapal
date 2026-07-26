//
//  Localization.swift
//  QuotaPalKit
//
//  界面与错误文案的本地化查表。全部文案集中在本包的 Resources/*.lproj 下，
//  App target 也走这里，避免两个 bundle 各存一份、切语言时只生效一半。
//
//  用 .lproj/Localizable.strings 而非 .xcstrings：后者需 Xcode 的 XCStringsTool
//  编译，`swift build/test` 不处理，会导致命令行测试拿不到译文。
//
//  切换语言不依赖重启：查表时按当前选择解析到对应 .lproj bundle。视图侧只需
//  在选择变化时重建（见 App 层 .id(language)）。
//

import Foundation

/// 可选界面语言。`system` 表示跟随系统偏好。
public enum AppLanguage: String, CaseIterable, Sendable, Identifiable {
    case system
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"
    case english = "en"

    public var id: String { rawValue }

    /// 选择器里显示的名字。各自用本语言书写，便于用户在看不懂当前界面时也能找到。
    public var displayName: String {
        switch self {
        case .system:             return L("language.system")
        case .simplifiedChinese:  return "简体中文"
        case .traditionalChinese: return "繁體中文"
        case .english:            return "English"
        }
    }

    /// 实际用于查表的语言代码；`system` 按系统偏好在受支持语言中取最佳匹配。
    var resolvedCode: String {
        if self != .system { return rawValue }
        let supported = AppLanguage.allCases.filter { $0 != .system }.map(\.rawValue)
        for preferred in Locale.preferredLanguages {
            // "zh-Hans-CN" / "en-US" 这类需要按前缀匹配。
            if let hit = supported.first(where: { preferred.hasPrefix($0) }) { return hit }
            // 未带 script 的中文按地区推断：TW/HK/MO 视为繁体。
            if preferred.hasPrefix("zh") {
                let hant = ["TW", "HK", "MO"].contains { preferred.contains($0) }
                return hant ? AppLanguage.traditionalChinese.rawValue
                            : AppLanguage.simplifiedChinese.rawValue
            }
            if let base = preferred.split(separator: "-").first,
               let hit = supported.first(where: { $0.hasPrefix(base) }) { return hit }
        }
        return AppLanguage.simplifiedChinese.rawValue
    }
}

/// 本地化查表入口。
public enum Localization {
    /// UserDefaults 键。App 层用 @AppStorage 绑同一个键，写入即被这里读到。
    public static let defaultsKey = "QuotaPalInterfaceLanguage"

    /// 当前选择。未选过时为 `.system`。
    public static var current: AppLanguage {
        get {
            guard let raw = UserDefaults.standard.string(forKey: defaultsKey),
                  let lang = AppLanguage(rawValue: raw) else { return .system }
            return lang
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey) }
    }

    /// 用户是否已经做过选择——首次启动据此决定要不要展示语言选择页。
    public static var hasChosenLanguage: Bool {
        UserDefaults.standard.string(forKey: defaultsKey) != nil
    }

    /// 解析到目标语言的 bundle；找不到则回退包默认。
    /// 缓存避免每条文案都做一次文件系统查找。
    private static let bundleCache = BundleCache()

    static func bundle(for language: AppLanguage) -> Bundle {
        bundleCache.bundle(forCode: language.resolvedCode)
    }

    /// 按当前选择取文案。key 缺失时返回 key 本身，便于在测试中暴露漏迁移的项。
    public static func string(_ key: String, language: AppLanguage? = nil) -> String {
        let lang = language ?? current
        return bundle(for: lang).localizedString(forKey: key, value: key, table: nil)
    }
}

/// `Bundle` 查找结果缓存。`Bundle(path:)` 会走文件系统，逐条文案调用代价过高。
private final class BundleCache: @unchecked Sendable {
    private var cache: [String: Bundle] = [:]
    private let lock = NSLock()

    func bundle(forCode code: String) -> Bundle {
        lock.lock()
        defer { lock.unlock() }
        if let hit = cache[code] { return hit }
        let resolved = Self.locate(code) ?? .module
        cache[code] = resolved
        return resolved
    }

    /// 不能用 `Bundle.path(forResource:ofType:)` 找 .lproj：它会走本地化感知查找，
    /// 拿到的是当前系统语言那份，而非请求的语言。改为直接列目录匹配。
    ///
    /// 两套构建的产物布局不同，都要兼容：
    /// - SwiftPM：.lproj 平铺在 bundle 根，且目录名被小写化（zh-hans.lproj）
    /// - Xcode  ：.lproj 位于 Contents/Resources/，保留原大小写（zh-Hans.lproj）
    private static func locate(_ code: String) -> Bundle? {
        let base = Bundle.module
        let wanted = "\(code.lowercased()).lproj"
        let roots = [base.resourceURL, base.bundleURL].compactMap { $0 }
        for root in roots {
            let entries = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
            guard let match = entries.first(where: { $0.lowercased() == wanted }) else { continue }
            if let found = Bundle(url: root.appendingPathComponent(match)) { return found }
        }
        return nil
    }
}

/// 文案查表简写。全项目统一用它，便于 grep 出未迁移的中文字面量。
public func L(_ key: String) -> String {
    Localization.string(key)
}
