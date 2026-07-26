//
//  StoreSnapshotBuilder.swift
//  QuotaPalKit
//
//  从 store 的最新 snapshot 重建 QuotaPal API 响应（仅 macOS），并据 captured_at **填充**
//  staleness（survey §3.2 / §5.4）：lastUpdatedAt / ageSeconds / isStale（age>30min）。
//  采集器本身只产「事实」字段，staleness 由本层根据「上次成功 poll 时刻」统一计算。
//

#if os(macOS)
import Foundation

public enum StoreSnapshotBuilder {
    /// 超过此时长视为过时（当前阈值 30 分钟）。
    public static let staleThreshold: TimeInterval = 30 * 60

    /// 把 stored snapshot 重建为带 staleness 的响应。
    public static func build(from stored: StoredSnapshot, now: Date = Date()) -> ProviderSnapshotResponse {
        let age = max(0, now.timeIntervalSince(stored.capturedAt))
        let isStale = age > staleThreshold
        let ageSeconds = Int(age)
        let lastUpdatedAt = stored.capturedAt

        func inject(_ q: GenericQuota) -> GenericQuota {
            GenericQuota(
                name: q.name, displayName: q.displayName,
                status: isStale ? .stale : q.status, value: q.value,
                isStale: isStale, lastUpdatedAt: lastUpdatedAt, ageSeconds: ageSeconds,
                resetsAt: q.resetsAt, timeUntilReset: q.timeUntilReset,
                timeUntilResetSeconds: q.timeUntilResetSeconds,
                currentRate: q.currentRate, projectedUtil: q.projectedUtil,
                source: q.source, headroom: q.headroom
            )
        }

        switch stored.response {
        case .current(let provider, let r):
            return .current(provider: provider, response: CurrentResponse(
                capturedAt: lastUpdatedAt, quotas: r.quotas.map(inject), promo: r.promo))
        case .codex(let r):
            return .codex(response: CodexSnapshot(
                accountId: r.accountId, capturedAt: lastUpdatedAt,
                creditsBalance: r.creditsBalance, planType: r.planType,
                quotas: r.quotas.map(inject)))
        case .minimax(let r):
            // MiniMax 本增量不活跃；其模型无 staleness 字段，原样透传。
            return .minimax(response: r)
        }
    }
}
#endif
