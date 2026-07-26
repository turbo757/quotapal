//
//  DashboardScreen.swift
//  QuotaPalMac
//
//  复用 QuotaPalKit 的卡片组件，macOS 注入 .flat（最扁平）渲染。
//  数据走 QuotaDataSource，由 LocalCollectorDataSource 读取本机凭据和 SQLite 快照。
//
//  桥接为采集必要前提，App 启动静默注入，此处无 UI（增量 4）。退出入口在面板右下角。
//

import SwiftUI
import AppKit
import QuotaPalKit

struct DashboardScreen: View {
    /// 面板内导航子页。
    private enum Panel { case dashboard, settings }

    /// 数据加载状态。区分「加载中 / 加载完成 / 全部失败」三态，避免 `cards.isEmpty`
    /// 同时表示「初次加载」与「真空数据」两种语义。
    private enum LoadState {
        case loading
        case loaded([ProviderCardModel])
        case failed(String)

        var cards: [ProviderCardModel] {
            if case .loaded(let cs) = self { return cs } else { return [] }
        }
    }

    @State private var state: LoadState = .loading
    @State private var route: Panel = .dashboard
    /// Dashboard 实际内容高度，用于让 popover 跟着卡片数量收缩（见 panelHeight）。
    @State private var contentHeight: CGFloat = 0

    /// 面板高度区间。未配置的 provider 已被数据源过滤，卡片可能只剩一两张，
    /// 固定高度会留大片空白，所以按内容收缩并设上下限。
    /// 上限 640：单卡加刻度条后约 77pt，6 张卡连同顶栏与间距约 608pt，
    /// 560 会被迫滚动；640 可整屏容纳，再多才滚动。
    static let maxPanelHeight: CGFloat = 640
    private static let minPanelHeight: CGFloat = 180

    /// 菜单栏 popover 上下文（紧凑行式）。当前 macOS 入口统一注入 true。
    @Environment(\.dsCompactRows) private var compact

    private let source: QuotaDataSource
    private let store: any QuotaStore
    private let notificationCoordinator: MacNotificationCoordinator

    init(store: any QuotaStore, notificationCoordinator: MacNotificationCoordinator) {
        self.source = DashboardScreen.makeSource(store: store)
        self.store = store
        self.notificationCoordinator = notificationCoordinator
    }

    private static func makeSource(store: any QuotaStore) -> QuotaDataSource {
        return LocalCollectorDataSource(store: store)
    }

    var body: some View {
        Group {
            // 面板内子页导航：dashboard ↔ settings / scan，子页从右滑入。
            switch route {
            case .dashboard:
                dashboardList
                    .frame(height: panelHeight)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            case .settings:
                // 设置页内容固定，保持原有高度。
                SettingsView(notificationCoordinator: notificationCoordinator, onBack: goBack)
                    .frame(height: Self.maxPanelHeight)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .background(DS.Color.bgBase)
        .environment(\.dsLighting, .flat)   // macOS：最扁平
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.22), value: route)
        .task {
            load()
        }
        // 订阅 store 变更：后台 Agent 每 120s poll 写 store；任一 provider 数据更新
        // 都触发 reload，避免「面板长开数据停帧」。视图销毁时 task 自动结束、
        // AsyncStream continuation onTermination 自动清理订阅，无内存泄漏。
        .task {
            for await _ in store.changes {
                load()
            }
        }
    }

    /// 返回 Dashboard。
    private func goBack() {
        route = .dashboard
    }

    /// 内容不足上限时按内容高度收缩，超过则封顶滚动。
    private var panelHeight: CGFloat {
        guard contentHeight > 0 else { return Self.maxPanelHeight }
        return min(max(contentHeight, Self.minPanelHeight), Self.maxPanelHeight)
    }

    private var dashboardList: some View {
        ScrollView {
            LazyVStack(spacing: DS.Metric.cardSpacing) {
                topBar

                switch state {
                case .loading:
                    ForEach(0..<4, id: \.self) { _ in SkeletonCard() }
                case .loaded(let cards):
                    if compact {
                        ForEach(cards) { ProviderCardCompact(model: $0) }
                    } else {
                        ForEach(cards) { ProviderCard(model: $0) }
                    }
                case .failed(let message):
                    emptyState(message: message)
                }
            }
            .padding(.horizontal, DS.Metric.screenPaddingX)
            .padding(.vertical, 12)
            .padding(.bottom, 12)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: ContentHeightKey.self, value: proxy.size.height)
                }
            )
        }
        .scrollIndicators(.hidden)
        .onPreferenceChange(ContentHeightKey.self) { contentHeight = $0 }
    }

    /// 全部 provider 不可用时的占位。区别于「加载中」骨架：用户能看到原因 + 重试入口。
    private func emptyState(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(DS.Color.textPrimary.opacity(0.5))
            Text(L("empty.title"))
                .font(.headline)
                .foregroundStyle(DS.Color.textPrimary.opacity(0.8))
            Text(message)
                .font(.caption)
                .foregroundStyle(DS.Color.textPrimary.opacity(0.55))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
            Button(L("action.retry")) { load() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: 顶部栏

    private var topBar: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("QuotaPal")
                    .font(.title3.bold())
                    .foregroundStyle(DS.Color.textPrimary)
                HStack(spacing: 6) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 6))
                        .foregroundStyle(DS.Color.ample)
                    Text(connectionSubtitle)
                        .font(.caption)
                        .foregroundStyle(DS.Color.textPrimary.opacity(0.5))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            iconButton("gearshape") { route = .settings }
        }
        .padding(.bottom, 6)
    }

    private var connectionSubtitle: String {
        L("panel.subtitle")
    }

    private func iconButton(_ systemName: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DS.Color.accent)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }

    // MARK: 退出按钮已迁至 SettingsView 底部（5b，0.6 设计稿 ④）

    private func load() {
        // 仅首屏切换到 loading；store 变更回灌时保留旧卡片，仅在拿到新结果后替换，
        // 避免每次后台 poll 都把 UI 闪回骨架屏。
        if case .failed = state { state = .loading }
        Task {
            do {
                let cards = try await source.loadCards()
                state = .loaded(cards)
            } catch QuotaDataError.noConfiguredProvider {
                state = .failed(L("empty.noProvider"))
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }
}

/// Dashboard 内容实际高度，驱动 popover 收缩。
private struct ContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - 子页返回按钮（设计稿 ③/④：26×26 圆角底 + ‹ 雪佛龙）

/// 面板内导航的「返回」按钮，QuotaPalMac 子页共用。
struct BackChevronButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(DS.Color.textPrimary.opacity(0.75))
                .frame(width: 26, height: 26)
                .background(Color.white.opacity(0.07),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("action.back"))
    }
}
