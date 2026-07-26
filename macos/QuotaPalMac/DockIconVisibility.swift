//
//  DockIconVisibility.swift
//  QuotaPalMac
//
//  Runtime control for QuotaPal's Dock presence. The menu bar entry remains
//  available in both modes; this only switches NSApplication activation policy.
//

import AppKit

@MainActor
enum DockIconVisibility {
    static let preferenceKey = "app.showDockIcon"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: preferenceKey) }
        set { UserDefaults.standard.set(newValue, forKey: preferenceKey) }
    }

    static func applyCurrentPreference() async {
        _ = await apply(isEnabled)
    }

    /// Activation policy changes are not reliably accepted while an accessory
    /// app is inactive. Activate first when showing the Dock icon, then verify
    /// the effective policy. A short retry covers the LaunchServices update
    /// crossing a run-loop boundary.
    @discardableResult
    static func apply(_ isVisible: Bool) async -> Bool {
        let target: NSApplication.ActivationPolicy = isVisible ? .regular : .accessory
        if NSApp.activationPolicy() == target { return true }

        if isVisible {
            NSApp.activate(ignoringOtherApps: true)
            await Task.yield()
        }

        if NSApp.setActivationPolicy(target) || NSApp.activationPolicy() == target {
            if isVisible { NSApp.activate(ignoringOtherApps: true) }
            return true
        }

        try? await Task.sleep(for: .milliseconds(120))
        let accepted = NSApp.setActivationPolicy(target)
        let applied = accepted || NSApp.activationPolicy() == target
        if applied, isVisible {
            NSApp.activate(ignoringOtherApps: true)
        }
        return applied
    }
}

enum DockReopenRouter {
    static var showMenuBarPanel: (() -> Bool)?

    @discardableResult
    static func handleDockReopen() -> Bool {
        showMenuBarPanel?() == true
    }
}
