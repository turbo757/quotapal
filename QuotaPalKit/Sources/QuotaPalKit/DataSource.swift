//
//  DataSource.swift
//  QuotaPalKit
//
//  额度数据源抽象：UI 只认 [ProviderCardModel]，不关心本地存储细节。
//  1.0 提供协议、Mock 与 macOS 本地 collector 数据源。
//

import Foundation

/// 额度数据源：产出可直接渲染的卡片模型。
public protocol QuotaDataSource: Sendable {
    /// - Parameter forceRefresh: 是否先触发后端重新轮询再取数。
    func loadCards(forceRefresh: Bool) async throws -> [ProviderCardModel]
}

public extension QuotaDataSource {
    func loadCards() async throws -> [ProviderCardModel] {
        try await loadCards(forceRefresh: false)
    }
}

public enum QuotaDataError: LocalizedError {
    case noConfiguredProvider

    public var errorDescription: String? {
        switch self {
        case .noConfiguredProvider:
            return "未找到已配置的 provider（Anthropic、Codex、MiniMax、Cursor、Kimi、Gemini）。"
        }
    }
}

/// Mock 数据源：返回样本卡片，用于 macOS 壳与预览。
public struct MockDataSource: QuotaDataSource {
    public init() {}
    public func loadCards(forceRefresh: Bool) async throws -> [ProviderCardModel] {
        ProviderCardModel.samples
    }
}

public extension ProviderCardModel {
    /// 覆盖全部 7 种状态的样本卡（供 macOS 预览复用）。percent 为剩余百分比。
    /// 注：Step 3 接真实数据后，mock 仅保留给预览。
    static var samples: [ProviderCardModel] {
        [
            // Claude · 偏紧
            ProviderCardModel(
                id: "anthropic", provider: .anthropic, providerName: "Claude", billing: .plan,
                primary: QuotaLine(name: "5 小时额度", percent: 18,
                                   resetAt: Date().addingTimeInterval(86 * 60), resetFallback: nil, status: .tight),
                secondary: QuotaLine(name: "每周额度", percent: 54,
                                     resetAt: Date().addingTimeInterval(4 * 86400), resetFallback: nil, status: .ample),
                displayStatus: .tight, apiAvailable: nil, lastValidText: nil),
            // Codex · 留意
            ProviderCardModel(
                id: "codex", provider: .codex, providerName: "Codex", billing: .plan,
                primary: QuotaLine(name: "每周额度", percent: 36,
                                   resetAt: Date().addingTimeInterval(3 * 86400), resetFallback: nil, status: .watch),
                secondary: QuotaLine(name: "5 小时额度", percent: 72,
                                     resetAt: Date().addingTimeInterval(100 * 60), resetFallback: nil, status: .ample),
                displayStatus: .watch, apiAvailable: nil, lastValidText: nil),
            // DeepSeek · 接口 · 充足
            ProviderCardModel(
                id: "deepseek", provider: .cursor, providerName: "DeepSeek", billing: .api,
                primary: nil, secondary: nil, displayStatus: .ample, apiAvailable: true, lastValidText: nil),
            // Kimi · 低额度
            ProviderCardModel(
                id: "kimi", provider: .kimi, providerName: "Kimi", billing: .plan,
                primary: QuotaLine(name: "5 小时额度", percent: 5,
                                   resetAt: Date().addingTimeInterval(22 * 60), resetFallback: nil, status: .low),
                secondary: QuotaLine(name: "每周额度", percent: 12,
                                     resetAt: Date().addingTimeInterval(2 * 86400), resetFallback: nil, status: .tight),
                displayStatus: .low, apiAvailable: nil, lastValidText: nil),
            // MiniMax · 已耗尽
            ProviderCardModel(
                id: "minimax", provider: .minimax, providerName: "MiniMax", billing: .plan,
                primary: QuotaLine(name: "5 小时额度", percent: 0,
                                   resetAt: Date().addingTimeInterval(52 * 60), resetFallback: nil, status: .depleted),
                secondary: QuotaLine(name: "每周额度", percent: 0,
                                     resetAt: Date().addingTimeInterval(86400), resetFallback: nil, status: .depleted),
                displayStatus: .depleted, apiAvailable: nil, lastValidText: nil),
            // Claude · 待刷新（降饱和）
            ProviderCardModel(
                id: "stale", provider: .anthropic, providerName: "Claude", billing: .plan,
                primary: QuotaLine(name: "5 小时额度", percent: 18, resetAt: nil, resetFallback: nil, status: .stale),
                secondary: nil, displayStatus: .stale, apiAvailable: nil,
                lastValidText: "上次有效数据 17:10"),
            // MiniMax · 不可用（接口）
            ProviderCardModel(
                id: "unavail", provider: .minimax, providerName: "MiniMax", billing: .api,
                primary: nil, secondary: nil, displayStatus: .unavailable, apiAvailable: false, lastValidText: nil),
        ]
    }
}
