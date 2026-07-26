//
//  CardMapping.swift
//  QuotaPalKit
//
//  Provider snapshot → [ProviderCardModel] 的本地映射/分组管线。
//

import Foundation

// MARK: - 扁平额度项（中间产物）

struct DashboardQuotaItem: Identifiable, Equatable {
    let id: String
    let provider: Provider
    let providerName: String
    let sourceLabel: String
    let quotaName: String
    let percent: Double?
    let status: QuotaStatus
    let resetText: String?
    let resetAt: Date?
    let capturedAt: Date
    let planTag: String?
    let creditBalance: Double?
    let errorMessage: String?
    /// 失败原因分类，决定卡片给出哪句人话与操作提示。
    var failureKind: CollectFailureKind?

    var isCreditOnly: Bool { creditBalance != nil && percent == nil }
    var isFailed: Bool { errorMessage != nil }

    static func failed(providerStatus: ProviderStatus, error: Error,
                       kind: CollectFailureKind? = nil) -> DashboardQuotaItem {
        DashboardQuotaItem(
            id: "\(providerStatus.key)-failed",
            provider: providerStatus.provider ?? .anthropic,
            providerName: providerStatus.name,
            sourceLabel: providerStatus.key.uppercased(),
            quotaName: "Unavailable",
            percent: nil,
            status: .stale,
            resetText: CardFormat.errorText(error),
            resetAt: nil,
            capturedAt: Date(),
            planTag: nil,
            creditBalance: nil,
            errorMessage: CardFormat.errorText(error),
            failureKind: kind ?? CollectFailureKind.classify(error)
        )
    }
}

extension DashboardQuotaItem: Comparable {
    static func < (lhs: DashboardQuotaItem, rhs: DashboardQuotaItem) -> Bool {
        if lhs.provider.sortPriority != rhs.provider.sortPriority {
            return lhs.provider.sortPriority < rhs.provider.sortPriority
        }
        return lhs.quotaName < rhs.quotaName
    }
}

// MARK: - 响应 → items

enum CardMapping {
    static func items(
        from snapshot: ProviderSnapshotResponse,
        providerStatus: ProviderStatus
    ) -> [DashboardQuotaItem] {
        switch snapshot {
        case .current(let provider, let response):
            return response.quotas.map {
                item(provider: provider, providerName: providerStatus.name,
                     sourceLabel: providerStatus.key.uppercased(), quota: $0,
                     capturedAt: response.capturedAt, planTag: nil, creditBalance: nil)
            }
        case .codex(let response):
            let quotaItems = response.quotas.map {
                item(provider: .codex, providerName: Provider.codex.displayName,
                     sourceLabel: "OPENAI", quota: $0, capturedAt: response.capturedAt,
                     planTag: response.planType.uppercased(), creditBalance: nil)
            }
            if quotaItems.isEmpty {
                return [
                    DashboardQuotaItem(
                        id: "codex-credit", provider: .codex, providerName: "API Credit",
                        sourceLabel: "OPENAI", quotaName: "Available", percent: nil,
                        status: .healthy,
                        resetText: "Balance \(CardFormat.credit(response.creditsBalance))",
                        resetAt: nil, capturedAt: response.capturedAt,
                        planTag: response.planType.uppercased(),
                        creditBalance: response.creditsBalance, errorMessage: nil
                    )
                ]
            }
            return quotaItems
        case .minimax(let response):
            let combined = response.quotas + (response.weeklyQuotas ?? [])
            return combined.map {
                item(provider: .minimax, providerName: Provider.minimax.displayName,
                     sourceLabel: "MINIMAX", quota: $0, capturedAt: response.capturedAt,
                     planTag: response.sharedQuota ? "SHARED" : nil, creditBalance: nil)
            }
        }
    }

    private static func item(
        provider: Provider, providerName: String, sourceLabel: String,
        quota: GenericQuota, capturedAt: Date, planTag: String?, creditBalance: Double?
    ) -> DashboardQuotaItem {
        DashboardQuotaItem(
            id: "\(provider.rawValue)-\(quota.name)", provider: provider,
            providerName: providerName, sourceLabel: sourceLabel,
            quotaName: QuotaLabel.text(name: quota.name,
                                       windowSeconds: quota.windowSeconds,
                                       fallback: quota.displayName),
            percent: quota.utilizationPercent,
            status: quota.status, resetText: quota.timeUntilResetText,
            resetAt: quota.resetsAt, capturedAt: quota.lastUpdatedAt ?? capturedAt,
            planTag: planTag, creditBalance: creditBalance, errorMessage: nil
        )
    }

    private static func item(
        provider: Provider, providerName: String, sourceLabel: String,
        quota: MiniMaxQuota, capturedAt: Date, planTag: String?, creditBalance: Double?
    ) -> DashboardQuotaItem {
        DashboardQuotaItem(
            id: "\(provider.rawValue)-\(quota.name)", provider: provider,
            providerName: providerName, sourceLabel: sourceLabel,
            quotaName: quota.displayName, percent: quota.utilizationPercent,
            status: quota.status, resetText: quota.timeUntilResetText,
            resetAt: quota.resetAt, capturedAt: capturedAt,
            planTag: planTag, creditBalance: creditBalance, errorMessage: nil
        )
    }

    // MARK: - items → 一 provider 一卡（规范 §3.2）

    static func cards(from items: [DashboardQuotaItem]) -> [ProviderCardModel] {
        // 按 provider 保序聚合
        var order: [Provider] = []
        var grouped: [Provider: [DashboardQuotaItem]] = [:]
        for item in items {
            if grouped[item.provider] == nil { order.append(item.provider) }
            grouped[item.provider, default: []].append(item)
        }

        return order.compactMap { provider in
            guard let group = grouped[provider], let first = group.first else { return nil }
            let name = first.providerName

            // 全部失败：没有任何额度数据，但这不说明它是接口型 provider。
            // 采集失败时无从判断该 provider 走订阅还是接口，按常见形态记订阅，
            // 否则所有故障卡都会被错标成「接口」。
            if group.allSatisfy(\.isFailed) {
                return ProviderCardModel(
                    id: provider.rawValue, provider: provider, providerName: name,
                    billing: .plan, primary: nil, secondary: nil,
                    displayStatus: .unavailable, apiAvailable: nil, lastValidText: nil,
                    failure: group.compactMap(\.failureKind).first?.display
                )
            }

            // 接口卡：成功取到的 credit-only 响应（如 Codex 按量付费账号）
            let quotaItems = group.filter { !$0.isCreditOnly }
            if quotaItems.allSatisfy({ $0.percent == nil }) {
                let unavailable = group.contains { $0.isFailed }
                return ProviderCardModel(
                    id: provider.rawValue, provider: provider, providerName: name,
                    billing: .api, primary: nil, secondary: nil,
                    displayStatus: unavailable ? .unavailable : .ample,
                    apiAvailable: !unavailable, lastValidText: nil,
                    failure: group.compactMap(\.failureKind).first?.display
                )
            }

            // 订阅卡：按额度 id 去重（MiniMax 会在 quotas 与 weeklyQuotas 重复），
            // 再转 QuotaLine、按 §3.2 选主额度
            var seen = Set<String>()
            let uniqueGroup = group.filter { seen.insert($0.id).inserted }
            let lines = uniqueGroup.map { line(from: $0) }
            let sorted = lines.sorted(by: isPrimary)
            let primary = sorted.first
            let secondary = sorted.dropFirst().first

            let failed = group.contains { $0.isFailed }
            let stale = group.contains { $0.status == .stale }
            let status = primary?.status ?? DisplayStatus.derive(
                percent: primary?.percent, isFailed: failed, isStale: stale
            )

            // 过期快照不能继续暴露旧百分比或重置时间，避免用户误认为它仍是当前额度。
            // 卡片保留 stale 状态，但对所有展示层统一提供“暂无获取到”。
            let presentedPrimary = stale ? nil : primary
            let presentedSecondary = stale ? nil : secondary
            let lastValid = stale ? L("card.noData") : nil

            return ProviderCardModel(
                id: provider.rawValue, provider: provider, providerName: name,
                billing: .plan, primary: presentedPrimary, secondary: presentedSecondary,
                displayStatus: status, apiAvailable: nil, lastValidText: lastValid,
                failure: group.compactMap(\.failureKind).first?.display
            )
        }
    }

    /// 数据层统一存「已用」百分比；展示层一律显示「剩余」。
    /// status 仍按已用派生，故阈值、配色与 severity 口径保持不变。
    private static func line(from item: DashboardQuotaItem) -> QuotaLine {
        QuotaLine(
            name: item.quotaName,
            percent: item.percent.map { min(100, max(0, 100 - $0)) },
            resetAt: item.resetAt,
            resetFallback: item.resetText,
            status: DisplayStatus.derive(
                percent: item.percent,
                isFailed: item.isFailed,
                isStale: item.status == .stale
            )
        )
    }

    /// 主额度排序（规范 §3.2）：severity 高 > usage 高(差>5%) > 短周期。
    private static func isPrimary(_ a: QuotaLine, _ b: QuotaLine) -> Bool {
        if a.status.severity != b.status.severity {
            return a.status.severity > b.status.severity
        }
        // percent 是剩余量：剩得越少越紧张，越该当主额度。
        let ua = a.percent ?? 100, ub = b.percent ?? 100
        if abs(ua - ub) > 5 { return ua < ub }
        return isShortPeriod(a.name) && !isShortPeriod(b.name)
    }

    /// 近似判断短周期（NOTES：后端无显式 period 字段，按名称推断）。
    private static func isShortPeriod(_ name: String) -> Bool {
        let n = name.lowercased()
        // 三种语言都要覆盖：简体「小时」、繁体「小時」、英文 hour。
        // 只写简体会让繁体界面下的主额度排序失效。
        return n.contains("5") || n.contains("小时") || n.contains("小時") || n.contains("hour")
    }
}

// MARK: - 格式化

enum CardFormat {
    static let shortTime: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
    }()

    static func credit(_ value: Double) -> String {
        NumberFormatter.localizedString(from: NSNumber(value: value), number: .decimal)
    }

    static func errorText(_ error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}

extension Provider {
    var sortPriority: Int {
        switch self {
        case .anthropic:  return 0
        case .codex:      return 1
        case .minimax:    return 2
        case .cursor:     return 3
        case .kimi:       return 4
        case .synthetic:  return 5
        case .zai:        return 6
        case .copilot:    return 7
        case .gemini:     return 8
        case .grok:       return 9
        case .openrouter: return 10
        case .antigravity: return 11
        }
    }
}
