//
//  DashboardDesign.swift
//  QuotaPalKit
//
//  Dashboard 设计系统（主方向 D · 钱包资产卡）。
//  来源：claude.ai/design《QuotaPal 开发交付规范》v1.0 + Dashboard D 设计稿。
//
//  光影强度由环境值 dsLighting 控制（见 DSLighting.swift）：
//  macOS 运行时注入 .flat（最扁平，去光影/渐变/水印）。
//

import SwiftUI

// MARK: - Design Tokens

/// 设计 Token（规范 §02）。颜色全部来自交付规范，深色优先。
public enum DS {

    // 颜色
    public enum Color {
        public static let bgBase        = SwiftUI.Color(hex: 0x0C0D11) // 页面底
        public static let bgGradientTop = SwiftUI.Color(hex: 0x1D1E24) // 顶部柔光
        public static let surfaceCard   = SwiftUI.Color(hex: 0x15161B) // 卡片底（跨端设计稿 ⑤）

        public static let textPrimary   = SwiftUI.Color(hex: 0xF5F6F8)
        public static let textSecondary = SwiftUI.Color.white.opacity(0.60)
        public static let textTertiary  = SwiftUI.Color.white.opacity(0.42)

        public static let accent        = SwiftUI.Color(hex: 0x5B8CFF) // 品牌强调

        // 状态主色
        public static let ample         = SwiftUI.Color(hex: 0x34D399)
        public static let watch         = SwiftUI.Color(hex: 0xF5B54A)
        public static let tight         = SwiftUI.Color(hex: 0xFF9A5C)
        public static let low           = SwiftUI.Color(hex: 0xFF6B6B)
        public static let depleted      = SwiftUI.Color(hex: 0xE5484D)
        public static let stale         = SwiftUI.Color(hex: 0x9FB0C8)
        public static let unavailable   = SwiftUI.Color(hex: 0x9A9AA5)

        // 状态浅色变体（主值 / 进度条高光端）
        public static let tightLight    = SwiftUI.Color(hex: 0xFFB07A)
        public static let lowLight      = SwiftUI.Color(hex: 0xFF8A8A)
        public static let depletedLight = SwiftUI.Color(hex: 0xFF7A7A)

        public static let cardStroke    = SwiftUI.Color.white.opacity(0.08)
        public static let barTrack      = SwiftUI.Color.white.opacity(0.07)
    }

    // 间距 / 圆角 / 尺寸（规范 §2.3）
    public enum Metric {
        public static let screenPaddingX: CGFloat = 16
        public static let cardSpacing: CGFloat    = 12
        public static let cardRadius: CGFloat     = 20
        public static let cardPadding: CGFloat    = 18
        public static let pillRadius: CGFloat     = 20
        public static let barHeight: CGFloat      = 7
        public static let barRadius: CGFloat      = 4
        public static let statusDot: CGFloat      = 8
        public static let refreshButton: CGFloat  = 38
        public static let watermark: CGFloat      = 140
    }

    // 字体阶梯（规范 §2.2）。Manrope 等效为系统字体；数字 monospacedDigit。
    public enum Font {
        public static let appTitle    = SwiftUI.Font.system(size: 29, weight: .heavy)
        public static let valuePrimary = SwiftUI.Font.system(size: 42, weight: .heavy).monospacedDigit()
        public static let valueApi    = SwiftUI.Font.system(size: 24, weight: .heavy)
        public static let cardName    = SwiftUI.Font.system(size: 16.5, weight: .bold)
        public static let quotaLabel  = SwiftUI.Font.system(size: 13, weight: .semibold)
        public static let badge       = SwiftUI.Font.system(size: 12.5, weight: .bold)
        public static let typeTag     = SwiftUI.Font.system(size: 11.5, weight: .medium)
        public static let captionMono = SwiftUI.Font.system(size: 12.5, weight: .regular, design: .monospaced)
    }
}

public extension Color {
    /// 0xRRGGBB 十六进制初始化。
    init(hex: UInt32) {
        self.init(
            red:   Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue:  Double(hex & 0xFF) / 255.0
        )
    }
}

// MARK: - Display Status（视觉状态，规范 §3.1）

/// 由使用率 / 数据态派生的「视觉」状态，独立于 API 的 QuotaStatus。
/// 待刷新 / 不可用 为数据态，优先级高于使用率派生（规范 §3.3）。
public enum DisplayStatus: Int, Sendable {
    case ample      // 充足   0–59%
    case watch      // 留意   60–79%
    case tight      // 偏紧   80–94%
    case low        // 低额度 95–99%
    case depleted   // 已耗尽 100%
    case stale      // 待刷新（数据态）
    case unavailable // 不可用（数据态）

    /// 由使用率与数据态派生（规范 §3.1 / §3.3）。
    public static func derive(percent: Double?, isFailed: Bool, isStale: Bool) -> DisplayStatus {
        if isFailed { return .unavailable }
        if isStale { return .stale }
        guard let p = percent else { return .unavailable }
        switch p {
        case ..<60:  return .ample
        case ..<80:  return .watch
        case ..<95:  return .tight
        case ..<100: return .low
        default:     return .depleted
        }
    }

    /// 主额度选择用的紧张度权重（规范 §3.2）。数据态视为最高优先。
    public var severity: Int {
        switch self {
        case .ample: return 0
        case .watch: return 1
        case .tight: return 2
        case .low:   return 3
        case .depleted, .stale, .unavailable: return 4
        }
    }

    public var isDataState: Bool { self == .stale || self == .unavailable }

    /// 中文状态名。
    public var label: String {
        switch self {
        case .ample:       return L("status.ample")
        case .watch:       return L("status.watch")
        case .tight:       return L("status.tight")
        case .low:         return L("status.low")
        case .depleted:    return L("status.depleted")
        case .stale:       return L("status.stale")
        case .unavailable: return L("status.unavailable")
        }
    }

    /// 状态主色。
    public var color: Color {
        switch self {
        case .ample:       return DS.Color.ample
        case .watch:       return DS.Color.watch
        case .tight:       return DS.Color.tight
        case .low:         return DS.Color.low
        case .depleted:    return DS.Color.depleted
        case .stale:       return DS.Color.stale
        case .unavailable: return DS.Color.unavailable
        }
    }

    /// 主值 / 进度条所用的浅色变体。
    public var valueColor: Color {
        switch self {
        case .tight:    return DS.Color.tightLight
        case .low:      return DS.Color.lowLight
        case .depleted: return DS.Color.depletedLight
        default:        return color
        }
    }

    /// 进度条渐变。
    public var barGradient: LinearGradient {
        LinearGradient(
            colors: [color, valueColor],
            startPoint: .leading, endPoint: .trailing
        )
    }

    /// 徽章形态。
    public enum BadgeKind { case dot, pill, solidPill }
    public var badgeKind: BadgeKind {
        switch self {
        case .ample, .watch:        return .dot       // 轻量
        case .depleted:             return .solidPill // 红实底强调
        default:                    return .pill
        }
    }

    /// 卡片背景 / 边框是否使用状态色（偏紧及以上用状态色，否则用品牌色，规范 §04）。
    public var usesStatusTintOnCard: Bool { severity >= 2 && !isDataState }
}

// MARK: - Card Model

public enum BillingKind: Sendable { case plan, api }

/// 单行额度展示数据。
public struct QuotaLine: Equatable, Sendable {
    public let name: String
    public let percent: Double?      // 0–100，剩余百分比（数据层存已用，映射时反转）
    public let resetAt: Date?
    public let resetFallback: String?
    public let status: DisplayStatus

    public init(name: String, percent: Double?, resetAt: Date?, resetFallback: String?, status: DisplayStatus) {
        self.name = name
        self.percent = percent
        self.resetAt = resetAt
        self.resetFallback = resetFallback
        self.status = status
    }
}

/// 一个 provider 一张卡（规范设计原则）。
public struct ProviderCardModel: Identifiable, Equatable, Sendable {
    public let id: String
    public let provider: Provider
    public let providerName: String
    public let billing: BillingKind
    public let primary: QuotaLine?
    public let secondary: QuotaLine?
    public let displayStatus: DisplayStatus
    public let apiAvailable: Bool?
    public let lastValidText: String?  // 待刷新态：「上次有效数据 17:10」
    /// 取不到数据时的原因分组，决定副行显示哪句人话；nil 表示无失败。
    public let failure: CollectFailureDisplay?

    public init(
        id: String,
        provider: Provider,
        providerName: String,
        billing: BillingKind,
        primary: QuotaLine?,
        secondary: QuotaLine?,
        displayStatus: DisplayStatus,
        apiAvailable: Bool?,
        lastValidText: String?,
        failure: CollectFailureDisplay? = nil
    ) {
        self.id = id
        self.provider = provider
        self.providerName = providerName
        self.billing = billing
        self.primary = primary
        self.secondary = secondary
        self.displayStatus = displayStatus
        self.apiAvailable = apiAvailable
        self.lastValidText = lastValidText
        self.failure = failure
    }

    public static func == (lhs: ProviderCardModel, rhs: ProviderCardModel) -> Bool { lhs.id == rhs.id }
}

public extension Provider {
    /// 品牌色（背景渐变 / 水印用，无真实 logo 时的占位色）。
    var brandColor: Color {
        switch self {
        case .anthropic:  return Color(hex: 0xD97757)
        case .codex:      return Color(hex: 0x7E8896)
        case .minimax:    return Color(hex: 0xE5484D)
        case .cursor:     return Color(hex: 0x9A9AA5)
        case .kimi:       return Color(hex: 0x171818)
        default:          return DS.Color.accent
        }
    }

    /// 水印 / 字母回退用首字母。
    var watermarkLetter: String {
        String(displayName.prefix(1)).uppercased()
    }
}

// MARK: - Atomic Components

/// 额度进度条（规范 §04 D）。高 7 / r4，状态色渐变；.full 时带发光，底槽白 7%。
public struct QuotaBar: View {
    let percent: Double?
    let status: DisplayStatus
    var desaturated: Bool = false

    @Environment(\.dsLighting) private var lighting

    public init(percent: Double?, status: DisplayStatus, desaturated: Bool = false) {
        self.percent = percent
        self.status = status
        self.desaturated = desaturated
    }

    public var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let progress = min(max((percent ?? 0) / 100, 0), 1)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: DS.Metric.barRadius, style: .continuous)
                    .fill(DS.Color.barTrack)
                if desaturated {
                    RoundedRectangle(cornerRadius: DS.Metric.barRadius, style: .continuous)
                        .fill(DS.Color.stale.opacity(0.4))
                        .frame(width: w * progress)
                } else {
                    RoundedRectangle(cornerRadius: DS.Metric.barRadius, style: .continuous)
                        .fill(status.barGradient)
                        .frame(width: w * progress)
                        .shadow(color: lighting.isRich ? status.color.opacity(0.5) : .clear,
                                radius: lighting.isRich ? 5 : 0, y: 0)
                }
            }
        }
        .frame(height: DS.Metric.barHeight)
    }
}

/// 不可用态的斜纹占位进度条（规范 §3.3）。
public struct UnavailableBar: View {
    public init() {}

    public var body: some View {
        RoundedRectangle(cornerRadius: DS.Metric.barRadius, style: .continuous)
            .fill(DS.Color.barTrack.opacity(0.7))
            .frame(height: DS.Metric.barHeight)
            .overlay(
                GeometryReader { p in
                    Path { path in
                        let step: CGFloat = 8
                        var x: CGFloat = -p.size.height
                        while x < p.size.width {
                            path.move(to: CGPoint(x: x, y: p.size.height))
                            path.addLine(to: CGPoint(x: x + p.size.height, y: 0))
                            x += step
                        }
                    }
                    .stroke(DS.Color.unavailable.opacity(0.35), lineWidth: 3)
                }
                .clipShape(RoundedRectangle(cornerRadius: DS.Metric.barRadius, style: .continuous))
            )
    }
}

/// 状态徽章（点 / pill / 实底 pill，规范 §04 A）。.flat 去发光。
public struct StatusBadge: View {
    let status: DisplayStatus

    @Environment(\.dsLighting) private var lighting

    public init(status: DisplayStatus) { self.status = status }

    public var body: some View {
        switch status.badgeKind {
        case .dot:
            HStack(spacing: 7) {
                Circle()
                    .fill(status.color)
                    .frame(width: DS.Metric.statusDot, height: DS.Metric.statusDot)
                    .shadow(color: lighting.isRich ? status.color.opacity(0.6) : .clear,
                            radius: lighting.isRich ? 4 : 0)
                Text(status.label)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(status.color.opacity(0.95))
            }
        case .pill:
            Text(status.label)
                .font(DS.Font.badge)
                .foregroundStyle(status.valueColor)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(status.color.opacity(0.15), in: Capsule())
                .overlay(Capsule().stroke(status.color.opacity(0.30), lineWidth: 1))
        case .solidPill:
            Text(status.label)
                .font(.system(size: 12.5, weight: .heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(status.color, in: Capsule())
                .shadow(color: lighting.isRich ? status.color.opacity(0.45) : .clear,
                        radius: lighting.isRich ? 7 : 0)
        }
    }
}

/// 倒计时文本（规范 §05）。有 resetAt 时每分钟刷新，否则用 API 回退串。
public struct CountdownText: View {
    let resetAt: Date?
    let fallback: String?
    var omitSuffix: Bool = false

    public init(resetAt: Date?, fallback: String?, omitSuffix: Bool = false) {
        self.resetAt = resetAt
        self.fallback = fallback
        self.omitSuffix = omitSuffix
    }

    public var body: some View {
        if let resetAt {
            TimelineView(.periodic(from: .now, by: 60)) { ctx in
                Text(Self.format(resetAt.timeIntervalSince(ctx.date), omitSuffix: omitSuffix))
            }
        } else if let fallback, !fallback.isEmpty {
            Text(fallback)
        } else {
            Text("--")
        }
    }

    public static func format(_ seconds: TimeInterval, omitSuffix: Bool) -> String {
        let suffix = omitSuffix ? "" : L("countdown.suffix")
        guard seconds >= 60 else { return L("countdown.soon") }
        let totalMin = Int(seconds / 60)
        let days = totalMin / 1440
        let hours = (totalMin % 1440) / 60
        let mins = totalMin % 60
        if days >= 1 { return String(format: L("countdown.days"), days) + suffix }
        if hours >= 1 { return String(format: L("countdown.hoursMinutes"), hours, mins) + suffix }
        return String(format: L("countdown.minutes"), mins) + suffix
    }
}

/// 品牌水印（规范 §04 F）。首字母回退，右下、品牌色、低透明（仅 .full 显示）。
public struct BrandWatermark: View {
    let letter: String
    let color: Color

    public init(letter: String, color: Color) {
        self.letter = letter
        self.color = color
    }

    @Environment(\.dsLighting) private var lighting

    public var body: some View {
        Text(letter)
            .font(.system(size: DS.Metric.watermark, weight: .heavy))
            .foregroundStyle(color.opacity(lighting.watermarkOpacity))
            .offset(x: 12, y: 32)
            .allowsHitTesting(false)
    }
}

// MARK: - Provider Card（规范 §04 / §08）

public struct ProviderCard: View {
    let model: ProviderCardModel

    @Environment(\.dsLighting) private var lighting

    public init(model: ProviderCardModel) { self.model = model }

    private var status: DisplayStatus { model.displayStatus }
    private var isDimmed: Bool { status == .stale }

    /// 卡片背景渐变色：偏紧及以上用状态色，否则用品牌色（规范 §04）。
    private var tint: Color {
        if status.isDataState { return model.provider.brandColor.opacity(0.6) }
        return status.usesStatusTintOnCard ? status.color : model.provider.brandColor
    }

    public var body: some View {
        ZStack {
            if lighting.showsWatermark {
                BrandWatermark(letter: model.provider.watermarkLetter,
                               color: status.isDataState ? DS.Color.unavailable : model.provider.brandColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }

            VStack(alignment: .leading, spacing: 0) {
                header
                switch model.billing {
                case .plan: planBody
                case .api:  apiBody
                }
            }
        }
        .padding(.horizontal, DS.Metric.cardPadding)
        .padding(.vertical, 17)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DS.Metric.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DS.Metric.cardRadius, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        )
        .shadow(color: lighting.isRich ? .black.opacity(0.4) : .clear,
                radius: lighting.isRich ? 12 : 0, y: lighting.isRich ? 8 : 0)
    }

    private var cardBackground: some View {
        ZStack {
            DS.Color.surfaceCard
            // 各档渐变 tint：.full 0.10–0.15 / .muted 0.04 / .flat 0
            LinearGradient(
                colors: [tint.opacity(lighting.tintOpacity(isDataState: status.isDataState)),
                         DS.Color.surfaceCard.opacity(0.4)],
                startPoint: .topLeading, endPoint: .init(x: 0.6, y: 0.6)
            )
        }
    }

    private var borderColor: Color {
        switch status {
        case .low:      return DS.Color.low.opacity(0.18)
        case .depleted: return DS.Color.depleted.opacity(0.30)
        case .stale:    return DS.Color.stale.opacity(0.22)
        case .unavailable: return DS.Color.unavailable.opacity(0.18)
        default:        return DS.Color.cardStroke
        }
    }

    // 名 + 类型标签 + 状态徽章
    private var header: some View {
        HStack {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Text(model.providerName)
                    .font(DS.Font.cardName)
                    .foregroundStyle(isDimmed ? DS.Color.stale : DS.Color.textPrimary)
                Text(model.billing == .api ? L("billing.api") : L("billing.plan"))
                    .font(DS.Font.typeTag)
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.45))
            }
            Spacer()
            StatusBadge(status: status)
        }
    }

    // 订阅卡主体：kicker → 大数字 + 倒计时 → 进度条 → 次额度行
    @ViewBuilder private var planBody: some View {
        if status == .stale {
            Text(L("card.quotaSection"))
                .font(DS.Font.quotaLabel)
                .foregroundStyle(DS.Color.textSecondary)
                .padding(.top, 15)

            Text(model.lastValidText ?? L("card.noData"))
                .font(DS.Font.valueApi)
                .foregroundStyle(DS.Color.stale.opacity(0.7))
                .padding(.top, 7)

            UnavailableBar()
                .padding(.top, 10)
        } else if let primary = model.primary {
            Text(primary.name)
                .font(DS.Font.quotaLabel)
                .foregroundStyle(DS.Color.textSecondary)
                .padding(.top, 15)

            HStack(alignment: .lastTextBaseline) {
                primaryValue(primary.percent)
                Spacer()
                CountdownText(resetAt: primary.resetAt, fallback: primary.resetFallback)
                    .font(DS.Font.captionMono)
                    .foregroundStyle(DS.Color.textTertiary)
                    .padding(.bottom, 3)
            }
            .padding(.top, 4)

            Group {
                if isDimmed {
                    QuotaBar(percent: primary.percent, status: status, desaturated: true)
                } else {
                    QuotaBar(percent: primary.percent, status: status)
                }
            }
            .padding(.top, 12)

            if let lastValid = model.lastValidText {
                Text(lastValid)
                    .font(DS.Font.captionMono)
                    .foregroundStyle(DS.Color.stale.opacity(0.7))
                    .padding(.top, 11)
            } else if let secondary = model.secondary {
                secondaryRow(secondary)
                    .padding(.top, 11)
            }
        }
    }

    // 接口卡主体：kicker → ✓ 可用 / — 不可用
    @ViewBuilder private var apiBody: some View {
        Text(L("card.apiQuota"))
            .font(DS.Font.quotaLabel)
            .foregroundStyle(DS.Color.textSecondary)
            .padding(.top, 14)

        if status == .unavailable {
            HStack(spacing: 10) {
                Text("—")
                    .font(DS.Font.valueApi)
                    .foregroundStyle(DS.Color.unavailable.opacity(0.6))
            }
            .padding(.top, 7)
            UnavailableBar().padding(.top, 10)
            Text(L("card.unavailable"))
                .font(DS.Font.captionMono)
                .foregroundStyle(DS.Color.unavailable.opacity(0.7))
                .padding(.top, 9)
        } else {
            HStack(spacing: 10) {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(status.color)
                Text(L("card.available"))
                    .font(DS.Font.valueApi)
                    .foregroundStyle(DS.Color.textPrimary)
            }
            .padding(.top, 7)
        }
    }

    private func primaryValue(_ percent: Double?) -> some View {
        let color = isDimmed ? DS.Color.stale.opacity(0.55) : status.valueColor
        let text = percent.map { "\(Int($0.rounded()))" } ?? "—"
        return HStack(alignment: .lastTextBaseline, spacing: 0) {
            Text(text)
                .font(DS.Font.valuePrimary)
                .foregroundStyle(color)
            if percent != nil {
                Text("%")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(color)
            }
        }
    }

    // 次额度一行摘要：名 · 剩余% · 倒计时（省略「后」字，规范 §05）
    private func secondaryRow(_ line: QuotaLine) -> some View {
        let pct = line.percent.map { "\(Int($0.rounded()))%" } ?? "--"
        return HStack(spacing: 6) {
            Text("\(line.name) · \(pct) · ")
                .foregroundStyle(DS.Color.textSecondary.opacity(0.85))
            + Text("")
            CountdownText(resetAt: line.resetAt, fallback: line.resetFallback, omitSuffix: true)
                .foregroundStyle(DS.Color.textSecondary.opacity(0.85))
            Spacer(minLength: 0)
        }
        .font(DS.Font.captionMono)
    }
}

// MARK: - Connection Header（规范 §06）

/// 顶栏「连接状态」三态。提到 ConnectionHeader 外层是因为 ConnectionHeader
/// 引入了泛型 trailing extras 后嵌套类型需要 type witness，提层更易用。
public enum ConnectionStatus: Sendable {
    case connected(Date)
    case needsRefresh
    case error
}

public struct ConnectionHeader<TrailingExtras: View>: View {
    /// 兼容旧 API：`ConnectionHeader.Connection` 仍可使用。
    public typealias Connection = ConnectionStatus

    let connection: ConnectionStatus
    let isRefreshing: Bool
    let onRefresh: () -> Void
    @ViewBuilder let trailingExtras: () -> TrailingExtras

    @Environment(\.dsLighting) private var lighting

    public init(connection: ConnectionStatus,
                isRefreshing: Bool,
                onRefresh: @escaping () -> Void,
                @ViewBuilder trailingExtras: @escaping () -> TrailingExtras) {
        self.connection = connection
        self.isRefreshing = isRefreshing
        self.onRefresh = onRefresh
        self.trailingExtras = trailingExtras
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                Text("QuotaPal")
                    .font(DS.Font.appTitle)
                    .foregroundStyle(DS.Color.textPrimary)
                Spacer()
                trailingExtras()
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(DS.Color.accent)
                        .frame(width: DS.Metric.refreshButton, height: DS.Metric.refreshButton)
                        .background(Color.white.opacity(0.06), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 1))
                        .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                        .animation(isRefreshing
                                   ? .linear(duration: 1).repeatForever(autoreverses: false)
                                   : .default, value: isRefreshing)
                }
                .disabled(isRefreshing)
                .accessibilityLabel(L("action.refresh"))
            }

            HStack(spacing: 7) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                    .shadow(color: lighting.isRich ? dotColor.opacity(0.7) : .clear,
                            radius: lighting.isRich ? 6 : 0)
                Text(statusText)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(DS.Color.textPrimary.opacity(0.5))
            }
        }
    }

    private var dotColor: Color {
        switch connection {
        case .connected:    return DS.Color.ample
        case .needsRefresh: return DS.Color.stale
        case .error:        return DS.Color.unavailable
        }
    }

    private var statusText: String {
        switch connection {
        case .connected(let date):
            return String(format: L("conn.connected"), Self.timeFormatter.string(from: date))
        case .needsRefresh:
            return L("conn.stale")
        case .error:
            return L("conn.error")
        }
    }

    private static var timeFormatter: DateFormatter {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
    }
}

public extension ConnectionHeader where TrailingExtras == EmptyView {
    /// 无 trailing 额外按钮（macOS / 旧调用方）。
    init(connection: ConnectionStatus, isRefreshing: Bool, onRefresh: @escaping () -> Void) {
        self.init(connection: connection,
                  isRefreshing: isRefreshing,
                  onRefresh: onRefresh,
                  trailingExtras: { EmptyView() })
    }
}

// MARK: - Skeleton（规范 §06 加载态）

public struct SkeletonCard: View {
    @State private var shimmer = false

    public init() {}

    public var body: some View {
        RoundedRectangle(cornerRadius: DS.Metric.cardRadius, style: .continuous)
            .fill(DS.Color.surfaceCard)
            .frame(height: 132)
            .overlay(
                LinearGradient(
                    colors: [.clear, Color.white.opacity(0.06), .clear],
                    startPoint: .leading, endPoint: .trailing
                )
                .offset(x: shimmer ? 220 : -220)
                .clipShape(RoundedRectangle(cornerRadius: DS.Metric.cardRadius, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: DS.Metric.cardRadius, style: .continuous)
                    .stroke(DS.Color.cardStroke, lineWidth: 1)
            )
            .onAppear {
                withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) {
                    shimmer = true
                }
            }
    }
}

// MARK: - Provider Card · 紧凑行式（macOS popover，跨端设计稿 ②）

/// 紧凑行式 provider 卡，仅在 macOS popover 上下文用。
/// 视觉规格：单行 50pt 高 = 8px 圆点 + 名/类型 + 副行（在名下方）→ Spacer → 右侧 15pt heavy 百分比 + 60×4 进度条。
/// 接口卡右侧改为「✓ 可用」13pt heavy；不可用态右侧灰色 "—"。
public struct ProviderCardCompact: View {
    let model: ProviderCardModel

    public init(model: ProviderCardModel) { self.model = model }

    private var status: DisplayStatus { model.displayStatus }

    public var body: some View {
        VStack(spacing: 0) {
            headerRow
            // 订阅型且有有效额度时，行下挂一条通栏刻度条。
            if model.billing == .plan, let primary = model.primary, primary.percent != nil {
                QuotaScaleBar(percent: primary.percent, status: status)
                    .padding(.top, 7)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        // 设计稿里每个 item 是独立卡面；此前直接坐在面板底色上，无轮廓。
        .background(
            RoundedRectangle(cornerRadius: Self.itemRadius, style: .continuous)
                .fill(DS.Color.surfaceCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Self.itemRadius, style: .continuous)
                .stroke(DS.Color.cardStroke, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: Self.itemRadius, style: .continuous))
    }

    private static let itemRadius: CGFloat = 12

    private var headerRow: some View {
        HStack(spacing: 10) {
            // 状态圆点
            Circle()
                .fill(status.color)
                .frame(width: DS.Metric.statusDot, height: DS.Metric.statusDot)

            // 名 + 类型 tag + 副行
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(model.providerName)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(DS.Color.textPrimary)
                    Text(model.billing == .api ? L("billing.api") : L("billing.plan"))
                        .font(.system(size: 11))
                        .foregroundStyle(DS.Color.textPrimary.opacity(0.40))
                }
                if let subtitle = subtitleText {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(DS.Color.textPrimary.opacity(0.45))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            // 右侧 trailing：百分比 / ✓ 可用 / —（进度条已下移为通栏刻度条）
            trailingContent
        }
    }

    @ViewBuilder private var trailingContent: some View {
        switch model.billing {
        case .plan:
            if let primary = model.primary {
                planTrailing(primary)
            } else {
                Text("—")
                    .font(.system(size: 14))
                    .foregroundStyle(DS.Color.unavailable.opacity(0.6))
            }
        case .api:
            apiTrailing
        }
    }

    private func planTrailing(_ primary: QuotaLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(primary.percent.map { "\(Int($0.rounded()))" } ?? "—")
                .font(.system(size: 15, weight: .heavy)).monospacedDigit()
                .foregroundStyle(status.valueColor)
            if primary.percent != nil {
                Text("%")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(status.valueColor)
            }
        }
    }

    @ViewBuilder private var apiTrailing: some View {
        if status == .unavailable {
            Text("—")
                .font(.system(size: 14))
                .foregroundStyle(DS.Color.unavailable.opacity(0.6))
        } else {
            HStack(spacing: 5) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(status.color)
                Text(L("card.available"))
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(status.color)
            }
        }
    }

    /// 副行：「\(primary.name) · 倒计时」；不可用态 / 待刷新态用对应文案。
    private var subtitleText: String? {
        // 取不到数据时给出具体原因与可做的事，而不是一律「暂不可用」。
        if status == .unavailable {
            guard let failure = model.failure else { return L("card.unavailable") }
            if let hint = failure.hint { return "\(failure.title) · \(hint)" }
            return failure.title
        }
        if status == .stale, let lv = model.lastValidText { return lv }
        guard let primary = model.primary, model.billing == .plan else {
            return model.billing == .api ? L("card.apiQuota") : nil
        }
        let reset = countdownString(resetAt: primary.resetAt, fallback: primary.resetFallback)
        return "\(primary.name) · \(reset)"
    }

    private func countdownString(resetAt: Date?, fallback: String?) -> String {
        if let resetAt {
            return CountdownText.format(resetAt.timeIntervalSince(Date()), omitSuffix: true)
        }
        return fallback ?? "—"
    }
}

/// 紧凑进度条（60×4），不带发光、不响应 dsLighting。
/// 通栏刻度条：轴上标 0/50/90/100，游标落在剩余量位置。
private struct QuotaScaleBar: View {
    let percent: Double?
    let status: DisplayStatus

    private static let ticks: [Double] = [0, 50, 90, 100]
    private static let labelHeight: CGFloat = 11

    private var progress: Double { min(max((percent ?? 0) / 100, 0), 1) }

    var body: some View {
        // spacing 3：游标光环上下各溢出 1.5pt，留出间距避免压到刻度标签。
        VStack(alignment: .leading, spacing: 3) {
            // 角标对齐规则：0% 左对齐刻度、100% 右对齐刻度、中间各档居中于刻度。
            // 用 frame(alignment:)/position 显式定位，不依赖 alignmentGuide 在
            // ZStack 中的传播行为。
            GeometryReader { proxy in
                let w = proxy.size.width
                ZStack(alignment: .topLeading) {
                    ForEach(Self.ticks, id: \.self) { tick in
                        let label = Text("\(Int(tick))%")
                            .font(.system(size: 8))
                            .foregroundStyle(DS.Color.textPrimary.opacity(0.38))
                            .monospacedDigit()
                            .fixedSize()

                        if tick <= 0 {
                            label.frame(width: w, height: Self.labelHeight, alignment: .leading)
                        } else if tick >= 100 {
                            label.frame(width: w, height: Self.labelHeight, alignment: .trailing)
                        } else {
                            label.position(x: w * (tick / 100), y: Self.labelHeight / 2)
                        }
                    }
                }
            }
            .frame(height: Self.labelHeight)

            // ZStack(alignment: .leading) 的垂直对齐是 center，各元素按自身高度自动居中。
            GeometryReader { proxy in
                let w = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(DS.Color.barTrack)
                        .frame(height: 4)

                    // 点线：方案 A 的标志性特征，2 实 3 空。
                    Path { path in
                        path.move(to: .zero)
                        path.addLine(to: CGPoint(x: w, y: 0))
                    }
                    .stroke(DS.Color.textPrimary.opacity(0.22),
                            style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .frame(height: 1)

                    ForEach(Self.ticks, id: \.self) { tick in
                        Rectangle()
                            .fill(DS.Color.textPrimary.opacity(0.16))
                            .frame(width: 1, height: 6)
                            .offset(x: min(w - 1, w * (tick / 100)))
                    }

                    // 游标：中性白细条。深色光环用「更大的底衬」向外扩，
                    // 不能用 stroke——SwiftUI 居中描边会把 2pt 宽的本体几乎吃光。
                    // 位置钳到 [haloInset, w - 2 - haloInset]，避免 0%/100% 时光环探出条形。
                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                        .fill(DS.Color.textPrimary)
                        .frame(width: Self.cursorWidth, height: 8)
                        .background(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(DS.Color.surfaceCard)
                                .frame(width: Self.haloWidth, height: 11)
                        )
                        .offset(x: cursorX(in: w))
                }
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("a11y.remainingQuota"))
        .accessibilityValue(percent.map { "\(Int($0.rounded()))%" } ?? L("a11y.noData"))
    }

    private static let cursorWidth: CGFloat = 2
    private static let haloWidth: CGFloat = 5
    /// 光环相对游标每侧多出的量。
    private static var haloInset: CGFloat { (haloWidth - cursorWidth) / 2 }

    private func cursorX(in width: CGFloat) -> CGFloat {
        let ideal = width * progress - Self.cursorWidth / 2
        let lower = Self.haloInset
        let upper = max(lower, width - Self.cursorWidth - Self.haloInset)
        return min(upper, max(lower, ideal))
    }
}

