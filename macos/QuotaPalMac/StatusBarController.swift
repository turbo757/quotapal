//
//  StatusBarController.swift
//  QuotaPalMac
//
//  AppKit status item wrapper. SwiftUI MenuBarExtra does not expose a public
//  way to open its panel from a Dock reopen event, so this keeps the panel
//  programmable while the content stays in SwiftUI.
//

import AppKit
import SwiftUI
import QuotaPalKit

final class StatusBarController: NSObject {
    private let store: any QuotaStore
    private let notificationCoordinator: MacNotificationCoordinator
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()

    init(store: any QuotaStore,
         notificationCoordinator: MacNotificationCoordinator, icon: NSImage) {
        self.store = store
        self.notificationCoordinator = notificationCoordinator
        super.init()

        configureStatusItem(icon: icon)
        configurePopover()

        DockReopenRouter.showMenuBarPanel = { [weak self] in
            self?.showPopoverFromDock() ?? false
        }
    }

    deinit {
        NSStatusBar.system.removeStatusItem(statusItem)
        DockReopenRouter.showMenuBarPanel = nil
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    @discardableResult
    private func showPopoverFromDock() -> Bool {
        showPopover(activatingApp: true)
    }

    @discardableResult
    private func showPopover(activatingApp: Bool = false) -> Bool {
        guard let button = statusItem.button else { return false }

        if activatingApp {
            NSApp.activate(ignoringOtherApps: true)
        }

        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
        popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
        return true
    }

    private func configureStatusItem(icon: NSImage) {
        guard let button = statusItem.button else { return }
        button.image = icon
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.toolTip = "QuotaPal"
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: Self.panelWidth, height: DashboardScreen.maxPanelHeight)
        let controller = NSHostingController(rootView:
            DashboardScreen(store: store, notificationCoordinator: notificationCoordinator)
                .frame(width: Self.panelWidth)
                .environment(\.dsCompactRows, true)
        )
        // 高度由 DashboardScreen 按卡片数量决定，popover 跟随其 preferredContentSize 收缩。
        controller.sizingOptions = [.preferredContentSize]
        popover.contentViewController = controller
    }

    private static let panelWidth: CGFloat = 380
}
