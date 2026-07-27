//
//  WelcomeWindow.swift
//  QuotaPalMac
//
//  首次启动的欢迎页：介绍 App 并让用户选界面语言。
//
//  QuotaPal 是菜单栏常驻应用，唯一 Scene 是空的 Settings，正常 UI 在 popover 里，
//  只有点击菜单栏图标才会出现。首启若不主动弹窗，用户装完看不到任何东西，
//  也就没有机会选语言。故这里用独立窗口。
//
//  只在从未选过语言时出现（Localization.hasChosenLanguage），之后改语言走设置页。
//

import SwiftUI
import AppKit
import QuotaPalKit

@MainActor
final class WelcomeWindowController {
    private var window: NSWindow?

    /// 仅首启展示。用户点「开始使用」即写入选择，此后不再弹。
    func presentIfNeeded() {
        guard !Localization.hasChosenLanguage else { return }
        present()
    }

    private func present() {
        let hosting = NSHostingController(rootView: WelcomeView { [weak self] in
            self?.dismiss()
        })
        let window = NSWindow(contentViewController: hosting)
        window.title = ""
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask = [.titled, .fullSizeContentView, .closable]
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isMovableByWindowBackground = true
        window.center()
        window.level = .floating
        self.window = window

        // 菜单栏 App 默认是 accessory，不激活的话窗口不会拿到焦点。
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func dismiss() {
        window?.close()
        window = nil
    }
}

private struct WelcomeView: View {
    let onDone: () -> Void

    /// 绑定与 Localization 同一个键：选择立即写入，视图随之重建，文案实时切换。
    @AppStorage(Localization.defaultsKey)
    private var language: String = AppLanguage.system.rawValue

    private var selected: AppLanguage { AppLanguage(rawValue: language) ?? .system }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            bullets.padding(.top, 22)
            Spacer(minLength: 24)
            footer
        }
        .padding(28)
        .frame(width: 460, height: 340)
        .background(DS.Color.bgBase)
        .preferredColorScheme(.dark)
        // 语言一变就整体重建，确保所有 L() 重新取值。
        .id(language)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 56, height: 56)
            Text(L("welcome.title"))
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(DS.Color.textPrimary)
            Text(L("welcome.subtitle"))
                .font(.system(size: 13))
                .foregroundStyle(DS.Color.textPrimary.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var bullets: some View {
        VStack(alignment: .leading, spacing: 10) {
            bullet("lock.shield", L("welcome.bullet.local"))
            bullet("menubar.arrow.up.rectangle", L("welcome.bullet.menubar"))
        }
    }

    private func bullet(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(DS.Color.accent)
                .frame(width: 16)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(DS.Color.textPrimary.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            HStack(spacing: 7) {
                Image(systemName: "globe")
                    .font(.system(size: 12))
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.55))
                Picker(L("welcome.language"), selection: $language) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(lang.displayName).tag(lang.rawValue)
                    }
                }
                .labelsHidden()
                .frame(width: 140)
            }
            Spacer(minLength: 0)
            Button(L("welcome.getStarted")) {
                // 即使用户没动选择器也要显式写入，否则 hasChosenLanguage 仍为 false，
                // 下次启动会再弹一次。
                language = selected.rawValue
                onDone()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
    }
}
