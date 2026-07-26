//
//  QuotaAgent.swift
//  QuotaPalKit
//
//  单 provider 后台轮询循环（仅 macOS，survey §1/§2.3）：起步立即先 poll 一次让 store
//  快速变热，之后按固定 interval 节拍。成功写 store，失败记 provider_state.error。
//
//  退避（survey §2.3）：本增量采用「通用失败不退避，下个 tick 重试」最简策略；
//  401/429 的差异化退避（needs_auth 停轮询 / 指数退避）留后续增量。
//

#if os(macOS)
import Foundation
import os

final class QuotaAgent: @unchecked Sendable {
    private let collector: any LocalCollector
    private let store: any QuotaStore
    private let eventSink: (any QuotaEventSink)?
    private let interval: Duration
    private var task: Task<Void, Never>?
    private let logger = Logger(subsystem: "dev.quotapal.mac", category: "agent")

    init(collector: any LocalCollector, store: any QuotaStore,
         eventSink: (any QuotaEventSink)?, interval: Duration) {
        self.collector = collector
        self.store = store
        self.eventSink = eventSink
        self.interval = interval
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in await self?.runLoop() }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    /// 连续失败的退避封顶（survey §2.3）：避免对限流端点持续无效重试。
    private static let backoffCap: TimeInterval = 30 * 60

    private func runLoop() async {
        var failures = 0
        if await pollOnce() == false { failures = 1 }   // 立即先采，store 快速变热
        while !Task.isCancelled {
            try? await Task.sleep(for: backoffDelay(failures: failures))
            if Task.isCancelled { break }
            failures = await pollOnce() ? 0 : failures + 1
        }
    }

    /// 成功 → 基础 interval；失败 → 指数退避 interval·2^(failures-1)，封顶 30min。
    private func backoffDelay(failures: Int) -> Duration {
        guard failures > 0 else { return interval }
        let base = Double(interval.components.seconds)
        let secs = min(base * pow(2, Double(failures - 1)), Self.backoffCap)
        return .seconds(secs)
    }

    /// 返回是否成功。
    private func pollOnce() async -> Bool {
        let provider = collector.provider
        do {
            let snapshot = try await collector.collectSnapshot()
            let capturedAt = Date()
            try store.recordSuccess(provider: provider, snapshot: snapshot, capturedAt: capturedAt)
            await eventSink?.didRecordSuccess(provider: provider, snapshot: snapshot,
                                              capturedAt: capturedAt)
            logger.debug("poll ok: \(provider.rawValue, privacy: .public)")
            return true
        } catch {
            let message = Self.describe(error)
            let kind = CollectFailureKind.classify(error)
            try? store.recordFailure(provider: provider, error: message, kind: kind, at: Date())
            logger.error("poll fail: \(provider.rawValue, privacy: .public) — \(message, privacy: .public)")
            return false
        }
    }

    private static func describe(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? String(describing: error)
    }
}
#endif
