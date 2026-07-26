//
//  DSLighting.swift
//  QuotaPalKit
//
//  视觉「质感档位」：控制光影强度，按平台/视图注入。
//  - .full：完整光影（投影/发光/内高光/状态色渐变/水印满）——营销预览态
//  - .muted：降噪（去发光去投影、渐变弱化到 0.04、水印降到 6%）
//  - .flat：最扁平（去光影、渐变=0、水印隐藏），仅保留信息结构——macOS Popover
//

import SwiftUI

public enum DSLighting: Sendable {
    case full
    case muted
    case flat

    /// 是否启用富光影（投影 / 发光 / 内高光）。仅 .full。
    public var isRich: Bool { self == .full }

    /// 是否展示水印。.flat 完全隐藏；.full / .muted 显示但透明度不同（见 BrandWatermark）。
    public var showsWatermark: Bool { self != .flat }

    /// 卡片背景渐变 tint 强度（叠在 surfaceCard 上）。
    public func tintOpacity(isDataState: Bool) -> Double {
        switch self {
        case .full:  return isDataState ? 0.10 : 0.15
        case .muted: return 0.04
        case .flat:  return 0
        }
    }

    /// 水印透明度。
    public var watermarkOpacity: Double {
        switch self {
        case .full:  return 0.11
        case .muted: return 0.06
        case .flat:  return 0
        }
    }
}

private struct DSLightingKey: EnvironmentKey {
    static let defaultValue: DSLighting = .full
}

private struct DSCompactRowsKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

public extension EnvironmentValues {
    var dsLighting: DSLighting {
        get { self[DSLightingKey.self] }
        set { self[DSLightingKey.self] = newValue }
    }

    /// MenuBar popover 上下文用紧凑行式 `ProviderCardCompact`；默认 false 用全卡 `ProviderCard`。
    /// macOS QuotaPalMacApp 在 MenuBarExtra scene 注入 true，Window scene 不注入（保持 false）。
    var dsCompactRows: Bool {
        get { self[DSCompactRowsKey.self] }
        set { self[DSCompactRowsKey.self] = newValue }
    }
}
