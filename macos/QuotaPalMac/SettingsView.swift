//
//  SettingsView.swift
//  QuotaPalMac
//
//  设置页（菜单栏面板 ⚙️ 进入，跨端设计稿 ④）：
//  - 通用：语言（预埋 UI）/ 随系统启动 / 在 Dock 展示图标
//  - 关于：版本号 + 退出 QuotaPal
//
//  0.8：面板内嵌子页（设计稿「设置从右滑入子页」），顶部返回 ‹ 由宿主 onBack 驱动。
//  0.8：弃用原生 Form —— 它在菜单栏 .window 面板里依赖系统 vibrancy/激活态，
//       非激活时整页对比度坍塌成黑。改用设计稿 ④ 的显式配色行（白字 + rgba 行底），
//       任何窗口状态下对比度都稳定。
//

import SwiftUI
import AppKit
import QuotaPalKit

struct SettingsView: View {
    let notificationCoordinator: MacNotificationCoordinator
    /// 返回上一层（面板内导航）。由宿主注入。
    var onBack: () -> Void

    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var launchError: String?
    @State private var dockIconError: String?
    @State private var isApplyingDockIcon = false
    @State private var notificationError: String?

    // 语言切换仍只保存偏好；需要重建 NSApp / Bundle 才能完整生效。
    /// 键名与 Localization.defaultsKey 一致，写入即生效（视图靠 App 层 .id 重建）。
    @AppStorage(Localization.defaultsKey) private var preferredLanguage: String = AppLanguage.system.rawValue
    @AppStorage(DockIconVisibility.preferenceKey) private var showDockIcon: Bool = false
    @AppStorage(MacNotificationPreferenceKeys.enabled) private var notificationsEnabled = false
    @AppStorage(MacNotificationPreferenceKeys.warningEnabled) private var warningNotificationEnabled = true
    @AppStorage(MacNotificationPreferenceKeys.exhaustedEnabled) private var exhaustedNotificationEnabled = true
    @AppStorage(MacNotificationPreferenceKeys.resetSoonEnabled) private var resetSoonNotificationEnabled = true
    @AppStorage(MacNotificationPreferenceKeys.warningThreshold) private var warningThreshold = 95.0
    @AppStorage(MacNotificationPreferenceKeys.resetLeadMinutes) private var resetLeadMinutes = 15

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 12)

            Divider().overlay(Color.white.opacity(0.07))

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // 通用
                    sectionHeader(L("settings.section.general"))
                    groupCard {
                        languageRow
                        rowDivider
                        launchAtLoginRow
                        if let launchError {
                            rowDivider
                            Text(launchError)
                                .font(.system(size: 11.5))
                                .foregroundStyle(DS.Color.low)
                                .padding(.horizontal, 13).padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        rowDivider
                        dockIconRow
                        if let dockIconError {
                            rowDivider
                            Text(dockIconError)
                                .font(.system(size: 11.5))
                                .foregroundStyle(DS.Color.low)
                                .padding(.horizontal, 13).padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    // 通知：默认关闭，只在用户主动打开时申请系统权限。
                    sectionHeader(L("settings.section.notifications"))
                    groupCard {
                        notificationMasterRow
                        if notificationsEnabled {
                            rowDivider
                            warningNotificationRow
                            rowDivider
                            exhaustedNotificationRow
                            rowDivider
                            resetSoonNotificationRow
                            rowDivider
                            testNotificationRow
                        }
                        if let notificationError {
                            rowDivider
                            Text(notificationError)
                                .font(.system(size: 11.5))
                                .foregroundStyle(DS.Color.low)
                                .padding(.horizontal, 13).padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    // 关于
                    sectionHeader(L("settings.section.about"))
                    groupCard {
                        versionRow
                        rowDivider
                        quitRow
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 子页头：返回 ‹ + 标题（设计稿 ④ 左对齐）。
    private var header: some View {
        HStack(spacing: 10) {
            BackChevronButton(action: onBack)
            Text(L("settings.title")).font(.title3.bold()).foregroundStyle(DS.Color.textPrimary)
            Spacer()
        }
    }

    // MARK: 通用 · 语言（预埋 UI）

    private var languageRow: some View {
        rowShell {
            Text(L("settings.language")).font(.system(size: 13.5)).foregroundStyle(DS.Color.textPrimary)
            Spacer(minLength: 8)
            languagePill
        }
    }

    private var languagePill: some View {
        Menu {
            // 只列有完整译文的语言：曾经预埋过「日本語」，但无对应文案表，
            // 选了只会显示简体，属误导。
            ForEach(AppLanguage.allCases) { lang in
                Button(lang.displayName) { preferredLanguage = lang.rawValue }
            }
        } label: {
            HStack(spacing: 6) {
                Text(languageDisplayName)
                    .font(.system(size: 12.5))
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.85))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.55))
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private var languageDisplayName: String {
        (AppLanguage(rawValue: preferredLanguage) ?? .system).displayName
    }

    // MARK: 通用 · 开机自启

    private var launchAtLoginRow: some View {
        rowShell(verticalPadding: 8) {
            Text(L("settings.launchAtLogin")).font(.system(size: 13.5)).foregroundStyle(DS.Color.textPrimary)
            Spacer(minLength: 8)
            Toggle("", isOn: $launchAtLogin)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .onChange(of: launchAtLogin) { _, on in setLaunch(on) }
        }
    }

    // MARK: 通用 · Dock 图标

    private var dockIconRow: some View {
        rowShell(verticalPadding: 8) {
            Text(L("settings.showDockIcon")).font(.system(size: 13.5)).foregroundStyle(DS.Color.textPrimary)
            Spacer(minLength: 8)
            Toggle("", isOn: $showDockIcon)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(isApplyingDockIcon)
                .onChange(of: showDockIcon) { oldValue, newValue in
                    setDockIconVisible(newValue, rollbackValue: oldValue)
                }
        }
    }

    // MARK: 通知

    private var notificationMasterRow: some View {
        rowShell(verticalPadding: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L("settings.quotaNotifications"))
                    .font(.system(size: 13.5))
                    .foregroundStyle(DS.Color.textPrimary)
                Text(L("settings.notificationsFootnote"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.4))
            }
            Spacer(minLength: 8)
            Toggle("", isOn: $notificationsEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .onChange(of: notificationsEnabled) { _, enabled in
                    Task { await setNotificationsEnabled(enabled) }
                }
        }
    }

    private var warningNotificationRow: some View {
        rowShell(verticalPadding: 8) {
            Toggle(L("settings.warningThreshold"), isOn: $warningNotificationEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 13))
                .foregroundStyle(DS.Color.textPrimary)
                .onChange(of: warningNotificationEnabled) { _, _ in notificationPreferencesChanged() }
            Spacer(minLength: 8)
            Menu {
                ForEach([80.0, 90.0, 95.0], id: \.self) { value in
                    Button("\(Int(value))%") { warningThreshold = value; notificationPreferencesChanged() }
                }
            } label: {
                Text("\(Int(warningThreshold))%")
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.75))
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }
    }

    private var exhaustedNotificationRow: some View {
        rowShell(verticalPadding: 8) {
            Toggle(L("settings.exhaustedThreshold"), isOn: $exhaustedNotificationEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 13))
                .foregroundStyle(DS.Color.textPrimary)
                .onChange(of: exhaustedNotificationEnabled) { _, _ in notificationPreferencesChanged() }
            Spacer(minLength: 8)
            Text("100%")
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(DS.Color.textPrimary.opacity(0.45))
        }
    }

    private var resetSoonNotificationRow: some View {
        rowShell(verticalPadding: 8) {
            Toggle(L("settings.resetReminder"), isOn: $resetSoonNotificationEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 13))
                .foregroundStyle(DS.Color.textPrimary)
                .onChange(of: resetSoonNotificationEnabled) { _, _ in notificationPreferencesChanged() }
            Spacer(minLength: 8)
            Menu {
                ForEach([5, 15, 30, 60], id: \.self) { minutes in
                    Button(String(format: L("settings.leadMinutes"), minutes)) {
                        resetLeadMinutes = minutes
                        notificationPreferencesChanged()
                    }
                }
            } label: {
                Text(String(format: L("settings.leadMinutes"), resetLeadMinutes))
                    .font(.system(size: 12.5))
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.75))
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }
    }

    private var testNotificationRow: some View {
        Button {
            Task {
                notificationError = await notificationCoordinator.sendTestNotification()
            }
        } label: {
            Text(L("settings.sendTestNotification"))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Color(hex: 0x7FA5FF))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 13).padding(.vertical, 10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 关于

    private var versionRow: some View {
        rowShell {
            Text(L("settings.version")).font(.system(size: 13.5)).foregroundStyle(DS.Color.textPrimary)
            Spacer(minLength: 8)
            Text(Self.versionString())
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(DS.Color.textPrimary.opacity(0.42))
        }
    }

    private var quitRow: some View {
        Button {
            NSApplication.shared.terminate(nil)
        } label: {
            Text(L("settings.quit"))
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(DS.Color.low)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 行 / 分组容器（设计稿 ④：白 4% 行底 + 白 6% 边 + 13px 内边分隔）

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(DS.Color.textPrimary.opacity(0.4))
            .tracking(0.4)
            .padding(.leading, 4)
            .padding(.top, 18).padding(.bottom, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func groupCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    private func rowShell<Content: View>(verticalPadding: CGFloat = 11,
                                         @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 0) { content() }
            .padding(.horizontal, 13)
            .padding(.vertical, verticalPadding)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.06))
            .frame(height: 1)
            .padding(.leading, 13)
    }

    // MARK: 动作

    private func setLaunch(_ on: Bool) {
        do { try LoginItem.setEnabled(on); launchError = nil }
        catch {
            launchError = String(format: L("settings.launchAtLoginFailed"), error.localizedDescription)
            launchAtLogin = LoginItem.isEnabled   // 回滚到真实状态
        }
    }

    private func setDockIconVisible(_ visible: Bool, rollbackValue: Bool) {
        guard !isApplyingDockIcon else { return }
        isApplyingDockIcon = true
        Task { @MainActor in
            let applied = await DockIconVisibility.apply(visible)
            if applied {
                dockIconError = nil
            } else {
                dockIconError = L("settings.dockIconFailed")
                showDockIcon = rollbackValue
                DockIconVisibility.isEnabled = rollbackValue
                _ = await DockIconVisibility.apply(rollbackValue)
            }
            isApplyingDockIcon = false
        }
    }

    @MainActor
    private func setNotificationsEnabled(_ enabled: Bool) async {
        if enabled {
            if let error = await notificationCoordinator.requestAuthorization() {
                notificationError = error
                notificationsEnabled = false
                await notificationCoordinator.disableNotifications()
            } else {
                notificationError = nil
                await notificationCoordinator.preferencesDidChange()
            }
        } else {
            notificationError = nil
            await notificationCoordinator.disableNotifications()
        }
    }

    private func notificationPreferencesChanged() {
        guard notificationsEnabled else { return }
        Task { await notificationCoordinator.preferencesDidChange() }
    }

    private static func versionString() -> String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "?"
        let b = info?["CFBundleVersion"] as? String ?? "?"
        return "v\(v) (\(b))"
    }

}
