//
//  QuotaLabel.swift
//  QuotaPalKit
//
//  额度展示名的推导。此前展示名在采集时就定型并随快照落库，切换界面语言后
//  旧快照仍显示落库时的语言，直到下一次采集成功才更新；历史样本也会因语言
//  不同被当成不同额度。
//
//  现改为：落库只存稳定标识（name）与窗口长度（windowSeconds），展示名在
//  渲染时按当前语言推导。老快照没有 windowSeconds，回退到落库时的
//  displayName，不会退化成裸 key。
//

import Foundation

enum QuotaLabel {
    /// 已知的稳定标识 → 文案 key。Codex 用 primary/secondary，
    /// 其含义随套餐变化，只能靠 windowSeconds 判定，故不在此表内。
    private static let knownNames: [String: String] = [
        "five_hour": "quota.fiveHour",
        "seven_day": "quota.weekly",
    ]

    /// 优先按窗口长度推导；无窗口信息时查稳定标识；都没有则用落库时的文案兜底。
    static func text(name: String, windowSeconds: Double?, fallback: String) -> String {
        if let seconds = windowSeconds, seconds > 0 { return window(seconds) }
        if let key = knownNames[name] { return L(key) }
        return fallback
    }

    /// 由窗口长度生成展示名。
    static func window(_ seconds: Double) -> String {
        let hours = seconds / 3600
        if hours < 24 {
            // 5 小时窗口是最常见形态，整点则不带小数。
            let rounded = (hours * 10).rounded() / 10
            let text = rounded == rounded.rounded()
                ? String(Int(rounded)) : String(format: "%.1f", rounded)
            return String(format: L("quota.hours"), text)
        }
        let days = Int((seconds / 86400).rounded())
        return days == 7 ? L("quota.weekly") : String(format: L("quota.days"), days)
    }
}
