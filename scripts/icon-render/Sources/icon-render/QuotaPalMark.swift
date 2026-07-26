//
//  QuotaPalMark.swift
//  icon-render
//
//  AppIcon 渲染体：蓝阶渐变底（浅 / 深）+ 超椭圆圆角 + 顶部柔光 + 挖空品牌标。
//  来自 claude_design《QuotaPal 图标规范》的 `qpMark` SVG mask（100×100 viewBox）：
//    - 底盘：圆心 (50,50) 半径 46 实色圆
//    - 额度环（挖空）：cx 50 cy 49 r 30 stroke 11
//    - 收口尾（挖空）：50,49 → 76,75 stroke 12 round
//

import SwiftUI

struct QuotaPalIcon: View {
    /// 输出像素尺寸（正方形）。
    let size: CGFloat
    /// 是否带 macOS App Icon 圆角。
    var rounded: Bool = true
    /// 深色档：深蓝渐变底（规范 §3 深色版本）。
    var dark: Bool = false

    /// macOS App Icon 使用的连续圆角比例。
    private var radius: CGFloat { rounded ? size * 0.2344 : 0 }

    /// 底板渐变（155° 蓝阶）：浅色 #6C9BFF→#4F7AE6→#3A63C8；深色 #243150→#162041→#0C1124。
    private var plateColors: [Color] {
        dark
            ? [Color(hex: 0x243150), Color(hex: 0x162041), Color(hex: 0x0C1124)]
            : [Color(hex: 0x6C9BFF), Color(hex: 0x4F7AE6), Color(hex: 0x3A63C8)]
    }

    /// 左上柔光（规范：浅色径向白 28%；深色淡蓝 22%）。
    private var highlightColor: Color {
        dark ? Color(hex: 0x78A5FF).opacity(0.22) : Color.white.opacity(0.28)
    }

    var body: some View {
        ZStack {
            // 渐变底（155° ≈ 左上 → 右下）
            LinearGradient(
                colors: plateColors,
                startPoint: UnitPoint(x: 0.15, y: 0),
                endPoint: UnitPoint(x: 0.85, y: 1)
            )

            // 顶部镜面柔光（规范 80×60 radial）
            RadialGradient(
                colors: [highlightColor, .clear],
                center: UnitPoint(x: 0.30, y: 0.18),
                startRadius: 0,
                endRadius: size * 0.46
            )

            // 品牌标（实底盘挖空环+尾，规范图形占底板 ≈75% 直径）。
            // 轻微落影增体积（规范：图形含轻微落影）。
            QuotaPalMark(color: .white)
                .frame(width: size * 0.75, height: size * 0.75)
                .shadow(color: Color(hex: 0x1E2856).opacity(0.25),
                        radius: size * 0.012, x: 0, y: size * 0.006)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

// MARK: - 品牌标（与 QuotaPalKit.QuotaPalMark 同源；本工具自包含，故就地复制）

/// 实底盘上挖出额度环 + 收口尾，透出其后背景。
struct QuotaPalMark: View {
    var color: Color = .white

    var body: some View {
        GeometryReader { proxy in
            let s = min(proxy.size.width, proxy.size.height)
            let u = s / 100.0
            ZStack {
                Disc(u: u).fill(color)
                Ring(u: u)
                    .stroke(style: StrokeStyle(lineWidth: 11 * u))
                    .blendMode(.destinationOut)
                Tail(u: u)
                    .stroke(style: StrokeStyle(lineWidth: 12 * u, lineCap: .round))
                    .blendMode(.destinationOut)
            }
            .frame(width: s, height: s)
            .compositingGroup()
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private struct Disc: Shape {
        let u: CGFloat
        func path(in rect: CGRect) -> Path {
            Path(ellipseIn: CGRect(x: (50 - 46) * u, y: (50 - 46) * u,
                                   width: 92 * u, height: 92 * u))
        }
    }
    private struct Ring: Shape {
        let u: CGFloat
        func path(in rect: CGRect) -> Path {
            Path(ellipseIn: CGRect(x: (50 - 30) * u, y: (49 - 30) * u,
                                   width: 60 * u, height: 60 * u))
        }
    }
    private struct Tail: Shape {
        let u: CGFloat
        func path(in rect: CGRect) -> Path {
            Path { p in
                p.move(to: CGPoint(x: 50 * u, y: 49 * u))
                p.addLine(to: CGPoint(x: 76 * u, y: 75 * u))
            }
        }
    }
}

// MARK: - Hex Color

extension Color {
    init(hex: UInt32) {
        self.init(
            red:   Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue:  Double(hex & 0xFF) / 255.0
        )
    }
}
