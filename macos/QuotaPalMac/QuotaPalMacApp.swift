//
//  QuotaPalMacApp.swift
//  QuotaPalMac
//
//  macOS 端入口：菜单栏常驻（status item popover）+ 可选 Dock。
//
//  三层数据架构：
//  - 后台 AgentManager 按 provider 独立轮询 → 写入 SQLite（GRDBQuotaStore）
//  - 菜单栏 UI 读取同一份 store（非现采）
//

import SwiftUI
import AppKit
import Foundation
import UserNotifications
import QuotaPalKit
import QuotaPalStore   // GRDBQuotaStore（macOS 专属持久化包）

/// 菜单栏常驻；Dock 图标由设置页偏好控制。关闭窗口不退出 app（采集继续后台）。
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    /// 首启欢迎页。菜单栏 App 不主动弹窗的话，用户装完看不到任何界面，
    /// 也就没机会选语言，故此处主动展示一次。
    private let welcome = WelcomeWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task { await DockIconVisibility.applyCurrentPreference() }
        // 前台运行时也展示额度提醒；delegate 必须在启动阶段设置。
        UNUserNotificationCenter.current().delegate = self
        welcome.presentIfNeeded()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // 即使 Dock 当前隐藏，用户从 Finder/Spotlight 再次打开 App
        // 也应恢复菜单栏面板，不能让 accessory 状态成为单向门。
        DockReopenRouter.handleDockReopen()
        return false
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler:
            @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

@main
struct QuotaPalMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    // 单一真相源：全 app 共享同一个 QuotaStore。
    private let store: GRDBQuotaStore
    // 后台轮询，App 持有以保活。
    private let agentManager: AgentManager
    // 成功采集后的本地通知规则、调度与持久化去重。
    private let notificationCoordinator: MacNotificationCoordinator
    // Claude statusline 桥接的健康自检（30 分钟周期，被擦后自动重装）。
    private let bridgeHealth: BridgeHealthAgent
    private let statusBarController: StatusBarController

    init() {
        let store = Self.makeStore()
        self.store = store

        // 桥接是 Claude statusline 主路径的前置条件。**必须早于 manager.start()**：
        // QuotaAgent 启动会立即触发首次 poll；桥接未装时 statusline 文件不存在，
        // 会直接走 OAuth API 兜底路径（慢、易触发 429）。先装桥接，让首屏数据从最快的
        // statusline 路径来。注入幂等且已备份用户 settings.json，失败不阻塞 App 启动。
        try? ClaudeBridgeManager.default.install()

        let notificationCoordinator = MacNotificationCoordinator(store: store)
        self.notificationCoordinator = notificationCoordinator

        let manager = AgentManager(store: store, eventSink: notificationCoordinator)
        self.agentManager = manager
        manager.start()

        // 桥接健康自检：每 30 分钟检查 settings.json 中 qp snippet 是否仍在。
        // 用户重装 Claude Code 或手改 settings 会误擦片段，自检后自愈。
        let bridgeHealth = BridgeHealthAgent()
        self.bridgeHealth = bridgeHealth
        bridgeHealth.start()

        let menuBarIcon = Self.renderMenuBarIcon()
        self.statusBarController = StatusBarController(
            store: store,
            notificationCoordinator: notificationCoordinator,
            icon: menuBarIcon
        )
    }

    /// 菜单栏模板图：用导出的品牌标资产（MenubarIcon，黑色 + Alpha），
    /// 系统按菜单栏明暗自动反色（规范 §4「Template Image」）。
    /// 资产缺失时回退系统仪表盘符号，保证菜单栏始终有图标。
    private static func renderMenuBarIcon() -> NSImage {
        let image = NSImage(named: "MenubarIcon")
            ?? NSImage(systemSymbolName: "gauge.with.dots.needle.50percent",
                       accessibilityDescription: "QuotaPal")
            ?? NSImage()
        image.isTemplate = true
        return image
    }

    /// 落盘库（WAL）；落盘失败退回内存库（重启丢历史，但 app 仍可用）。
    private static func makeStore() -> GRDBQuotaStore {
        do {
            let dir = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("QuotaPal", isDirectory: true)
            let path = dir.appendingPathComponent("quotapal.sqlite").path
            return try GRDBQuotaStore(path: path)
        } catch {
            if let mem = try? GRDBQuotaStore(inMemory: true) { return mem }
            fatalError("QuotaPal: 无法初始化任何 store：\(error)")
        }
    }

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
