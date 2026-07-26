//
//  AgentManager.swift
//  QuotaPalKit
//
//  采集 Agent 生命周期管理（仅 macOS，survey §1）：为每个 provider 起一个独立
//  QuotaAgent 生命周期管理：provider 间独立轮询、独立失败。
//  采集器清单来自单一真相源 LocalCollectorRegistry（与 DataSource/server 共用）。
//

#if os(macOS)
import Foundation

public final class AgentManager: @unchecked Sendable {
    private let agents: [QuotaAgent]

    /// 默认采集 LocalCollectorRegistry 全量 provider。interval 默认 120s
    /// （配额变化慢；降低 API 压力，缓解 Anthropic 限流）。
    public convenience init(store: any QuotaStore,
                            eventSink: (any QuotaEventSink)? = nil,
                            interval: Duration = .seconds(120)) {
        self.init(store: store, collectors: LocalCollectorRegistry.defaultCollectors,
                  eventSink: eventSink, interval: interval)
    }

    /// 注入自定义采集器清单（测试 / 未来扩展用）。
    init(store: any QuotaStore, collectors: [any LocalCollector],
         eventSink: (any QuotaEventSink)?, interval: Duration) {
        self.agents = collectors.map {
            QuotaAgent(collector: $0, store: store, eventSink: eventSink, interval: interval)
        }
    }

    public func start() { agents.forEach { $0.start() } }
    public func stop() { agents.forEach { $0.stop() } }
}
#endif
