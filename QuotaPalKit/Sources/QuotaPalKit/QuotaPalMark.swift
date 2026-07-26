//
//  QuotaPalMark.swift
//  QuotaPalKit
//
//  QuotaPal 品牌图形：实底盘上挖出「额度环 + 收口尾」。
//  来自 claude_design《QuotaPal 图标规范》的 `qpMark` SVG mask（100×100 viewBox）：
//    - 底盘：圆心 (50,50)、半径 46 的实色圆
//    - 额度环（挖空）：圆心 (50,49)、半径 30、描边 11
//    - 收口尾（挖空）：环心 (50,49) → 右下 (76,75)，线宽 12、端点圆头
//  环 + 尾收口为字母 Q，整体读作一段额度仪表。
//  macOS 菜单栏使用黑色实底盘 + Alpha，并由系统渲染为模板图标。
//

import SwiftUI

/// QuotaPal 品牌图形。`color` 为实底盘颜色（白色 on 蓝底；黑色用于 macOS 菜单栏模板图）；
/// 额度环与尾以挖空方式呈现，透出其后的背景。
public struct QuotaPalMark: View {
    /// 实底盘颜色（白色 on 蓝底；黑色 on 模板图）。
    public var color: Color

    public init(color: Color = .white) {
        self.color = color
    }

    public var body: some View {
        GeometryReader { proxy in
            let s = min(proxy.size.width, proxy.size.height)
            let u = s / 100.0   // 100 单位画布 → 实际像素
            ZStack {
                // 实底盘 r=46（直径 92u，圆心 50,50）
                Disc(u: u).fill(color)
                // 挖空：额度环 cx50 cy49 r30 stroke 11
                Ring(u: u)
                    .stroke(style: StrokeStyle(lineWidth: 11 * u))
                    .blendMode(.destinationOut)
                // 挖空：收口尾 (50,49)→(76,75) stroke 12 round
                Tail(u: u)
                    .stroke(style: StrokeStyle(lineWidth: 12 * u, lineCap: .round))
                    .blendMode(.destinationOut)
            }
            .frame(width: s, height: s)
            .compositingGroup()   // 把挖空限制在本图层，透出其后背景
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // 以下 Shape 均在 s×s 的 rect 内、按 100 单位坐标绘制（u = s/100）。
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
