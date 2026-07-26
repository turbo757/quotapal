//
//  LocalCollectorDataSource.swift
//  QuotaPalKit
//
//  本地采集数据源（仅 macOS）：读取各 provider 的最新 snapshot，
//  经 CardMapping 路径产出 [ProviderCardModel]。
//  单 provider 失败降级成「不可用」卡，全部失败抛 QuotaDataError。
//
//  这是 Mac 端“自身即数据源”的核心：
//  数据不再来自远程 daemon，而是本机凭据 + provider 官方接口。
//

#if os(macOS)
import Foundation

public struct LocalCollectorDataSource: QuotaDataSource {
    private let collectors: [any LocalCollector]
    private let store: any QuotaStore

    /// 读 store 最新样本（由后台 AgentManager 持续写入），不再现采。
    public init(store: any QuotaStore) {
        self.collectors = LocalCollectorRegistry.defaultCollectors
        self.store = store
    }

    public func loadCards(forceRefresh: Bool) async throws -> [ProviderCardModel] {
        var items: [DashboardQuotaItem] = []
        for collector in collectors {
            // 本机没配过的 provider 直接不进面板，避免一排「不可用」占位卡。
            // 注意只跳过「未配置」，配置了但采集失败的仍要展示，否则故障会被静默隐藏。
            guard collector.isConfigured else { continue }
            let provider = collector.provider
            do {
                if let stored = try store.latestSnapshot(provider: provider) {
                    let response = StoreSnapshotBuilder.build(from: stored)
                    items += CardMapping.items(from: response, providerStatus: collector.providerStatus)
                } else {
                    // 冷启动尚无样本：若 provider_state 有错误则透出，否则记「不可用」。
                    // 分类随错误一起落了库，这里直接取用，无需再按文案猜。
                    let state = try? store.providerState(provider: provider)
                    let error: Error = state?.lastError.map(StoredProviderError.init)
                        ?? QuotaDataError.noConfiguredProvider
                    items.append(DashboardQuotaItem.failed(
                        providerStatus: collector.providerStatus,
                        error: error,
                        kind: state?.lastErrorKind))
                }
            } catch {
                items.append(DashboardQuotaItem.failed(providerStatus: collector.providerStatus, error: error))
            }
        }

        guard !items.isEmpty else { throw QuotaDataError.noConfiguredProvider }
        return CardMapping.cards(from: items.sorted())
    }
}

/// 把 provider_state 里存的错误摘要透出到卡片（供 §11 错误展示）。
struct StoredProviderError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// 本地采集器清单（Agent 与 DataSource 的单一真相源）。
enum LocalCollectorRegistry {
    static var defaultCollectors: [any LocalCollector] {
        [
            ClaudeUsageCollector(),
            CodexUsageCollector(),
            KimiUsageCollector(),
            CursorUsageCollector(),
            MiniMaxUsageCollector(),
            GeminiUsageCollector(),
        ]
    }
}
#endif
