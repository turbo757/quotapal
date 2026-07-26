//
//  BridgeHealthAgent.swift
//  QuotaPalKit
//
//  Claude statusline 桥接健康自检（仅 macOS）：周期性检查 ~/.claude/settings.json
//  里 qp 桥接 snippet 是否仍在；不在则重装。
//
//  解决的体验问题：用户重装/升级 Claude Code、或手动改 settings.json 时可能误擦
//  桥接片段；如果只在 App 启动时 install 一次，擦后 statusline 数据停止更新，
//  collector 被迫长期走 OAuth API 兜底（慢、易触发限流）。
//
//  每 30 分钟自检，状态不是 .installed 就重装。失败仅记日志，
//  不弹 UI，不阻塞采集主循环（与 QuotaAgent 同生命周期、独立 Task）。
//

#if os(macOS)
import Foundation
import os

public final class BridgeHealthAgent: @unchecked Sendable {
    private let manager: ClaudeBridgeManager
    private let interval: Duration
    private var task: Task<Void, Never>?
    private let logger = Logger(subsystem: "dev.quotapal.mac", category: "bridge-health")

    /// 默认 30 分钟一次自检。
    public init(manager: ClaudeBridgeManager = .default,
                interval: Duration = .seconds(30 * 60)) {
        self.manager = manager
        self.interval = interval
    }

    public func start() {
        guard task == nil else { return }
        task = Task { [weak self] in await self?.runLoop() }
    }

    public func stop() {
        task?.cancel()
        task = nil
    }

    private func runLoop() async {
        // 启动时立即检一次（即便 QuotaPalMacApp.init 已 install 过，这里幂等无副作用）。
        check()
        while !Task.isCancelled {
            try? await Task.sleep(for: interval)
            if Task.isCancelled { break }
            check()
        }
    }

    private func check() {
        do {
            let status = try manager.status()
            switch status {
            case .installed:
                return   // 健康
            case .otherCommand, .none:
                logger.info("bridge not installed (status=\(String(describing: status), privacy: .public))，重装")
                try manager.install()
            }
        } catch {
            logger.error("bridge health check failed: \(String(describing: error), privacy: .public)")
        }
    }
}
#endif
