//
//  ClaudeBridgeManager.swift
//  QuotaPalKit
//
//  Claude Code statusline 桥接管理（仅 macOS）：向用户的 ~/.claude/settings.json 注入/移除
//  一段捕获 statusline JSON 的 bash 片段，把 CC 每次渲染 statusline 的 JSON 原子写到 qp 自有
//  路径 ~/.quotapal/data/anthropic-statusline.json。采集层据此 zero-429 读取 Anthropic 配额
//  （见 AnthropicStatusline，Step 2B）。
//
//  安全约束：改前备份、保留 settings.json 其他键、幂等、原子写。settingsPath 可注入以便单测。
//

#if os(macOS)
import Foundation

public struct ClaudeBridgeManager: Sendable {

    // MARK: 注入点（默认指向真实 home，单测传临时路径）

    let settingsPath: String

    public init(settingsPath: String = ClaudeBridgeManager.defaultSettingsPath) {
        self.settingsPath = settingsPath
    }

    /// 全 app 共用的默认实例。
    public static let `default` = ClaudeBridgeManager()

    // MARK: 静态路径 / 片段 / 标识

    /// qp statusline 数据文件绝对路径（采集层读取点）。
    public static var statuslineDataPath: String {
        homePath(".quotapal/data/anthropic-statusline.json")
    }

    public static var defaultSettingsPath: String { homePath(".claude/settings.json") }

    private static func homePath(_ rel: String) -> String {
        (NSHomeDirectory() as NSString).appendingPathComponent(rel)
    }

    /// 注入片段：读 stdin → 原子写 qp 文件；无可见输出。
    static let snippet =
        "bash -c 'I=$(cat);D=$HOME/.quotapal/data;mkdir -p \"$D\" 2>/dev/null;"
        + "T=\"$D/.sl-$$\";printf \"%s\" \"$I\">\"$T\"&&mv -f \"$T\" \"$D/anthropic-statusline.json\" "
        + "2>/dev/null||rm -f \"$T\" 2>/dev/null'"

    /// 唯一标识 QuotaPal 片段的子串。
    /// 注意：片段内路径用 $D 变量拼接，完整路径不会连续出现，故用目录段作标识。
    static let marker = ".quotapal/data"

    // MARK: 状态

    public enum Status: Sendable, Equatable {
        case installed       // qp 桥接已装
        case otherCommand    // 存在用户自有 statusLine 命令（install 会覆盖，已备份）
        case none            // 无 statusLine 配置
    }

    public enum BridgeError: LocalizedError {
        case settingsUnreadable(String)
        case settingsUnwritable(String)
        public var errorDescription: String? {
            switch self {
            case .settingsUnreadable(let d): return "读取 Claude Code 设置失败：\(d)"
            case .settingsUnwritable(let d): return "写入 Claude Code 设置失败：\(d)"
            }
        }
    }

    // MARK: API

    public func status() throws -> Status {
        let settings = try readSettings()
        guard let command = Self.statusLineCommand(in: settings), !command.isEmpty else { return .none }
        if command.contains(Self.marker) { return .installed }
        return .otherCommand
    }

    /// 注入 qp 桥接（幂等）。非 qp 状态下改动前先备份原始 settings。
    public func install() throws {
        var settings = try readSettings()
        if let command = Self.statusLineCommand(in: settings), command.contains(Self.marker) {
            return   // 已装，幂等返回
        }
        try backupIfNeeded()
        settings["statusLine"] = ["type": "command", "command": Self.snippet]
        try Self.ensureDataDir()
        try writeSettings(settings)
    }

    /// 移除 qp 桥接（仅当当前是 qp 片段时移除 statusLine 键，回到 CC 默认）。
    public func uninstall() throws {
        var settings = try readSettings()
        guard let command = Self.statusLineCommand(in: settings), command.contains(Self.marker) else {
            return   // 非 qp 片段，不动
        }
        settings.removeValue(forKey: "statusLine")
        try writeSettings(settings)
    }

    // MARK: 内部

    var backupPath: String { settingsPath + ".quotapal-backup" }

    private static func statusLineCommand(in settings: [String: Any]) -> String? {
        (settings["statusLine"] as? [String: Any])?["command"] as? String
    }

    private func readSettings() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: settingsPath) else { return [:] }
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: settingsPath))
            guard !data.isEmpty else { return [:] }
            let obj = try JSONSerialization.jsonObject(with: data)
            return (obj as? [String: Any]) ?? [:]
        } catch {
            throw BridgeError.settingsUnreadable("\(error)")
        }
    }

    private func writeSettings(_ settings: [String: Any]) throws {
        do {
            let data = try JSONSerialization.data(
                withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
            let url = URL(fileURLWithPath: settingsPath)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            // 原子写：临时文件 + 替换。
            let tmp = url.deletingLastPathComponent()
                .appendingPathComponent(".settings.qp-\(UUID().uuidString).json")
            try data.write(to: tmp)
            if FileManager.default.fileExists(atPath: settingsPath) {
                _ = try FileManager.default.replaceItemAt(url, withItemAt: tmp)
            } else {
                try FileManager.default.moveItem(at: tmp, to: url)
            }
        } catch {
            throw BridgeError.settingsUnwritable("\(error)")
        }
    }

    /// 仅当备份不存在时保存当前 settings 为原始备份（避免被 qp 改动后的版本覆盖原始）。
    private func backupIfNeeded() throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: settingsPath), !fm.fileExists(atPath: backupPath) else { return }
        try? fm.copyItem(atPath: settingsPath, toPath: backupPath)
    }

    private static func ensureDataDir() throws {
        let dir = (statuslineDataPath as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    }
}
#endif
