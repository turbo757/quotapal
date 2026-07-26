# 设计令牌（端无关）

> **端无关**设计规则：色板、字号、间距、圆角、状态色。所有端（iOS / 未来其他端）共用。

## 1. 颜色

### 1.1 状态色（4 个固定值）

用于表示配额健康度。深浅模式用相同值（亮度足够）。

| 状态 | 含义 | Hex | SF Color | 用途 |
|---|---|---|---|---|
| `healthy` | 健康 | `#10B981` | `.green` | 进度条 / 状态 badge |
| `warning` | 注意 | `#F59E0B` | `.orange` | 进度条 / 状态 badge |
| `critical` | 警告 | `#F97316` | `.orange` | 进度条 / 状态 badge（深一档） |
| `danger` | 危险 | `#EF4444` | `.red` | 进度条 / 状态 badge |
| `stale` | 数据过期 | `#9CA3AF` | `.gray` | 进度条 / 状态 badge |

**Swift 引用**：
```swift
extension Color {
    static let statusHealthy = Color(red: 0x10/255, green: 0xB9/255, blue: 0x81/255)
    static let statusWarning = Color(red: 0xF5/255, green: 0x9E/255, blue: 0x0B/255)
    static let statusCritical = Color(red: 0xF9/255, green: 0x73/255, blue: 0x16/255)
    static let statusDanger = Color(red: 0xEF/255, green: 0x44/255, blue: 0x44/255)
    static let statusStale = Color(red: 0x9C/255, green: 0xA3/255, blue: 0xAF/255)
}
```

### 1.2 主题色（用系统色，自动适配深浅）

| 用途 | iOS 系统色 | 浅色 | 深色 |
|---|---|---|---|
| 主背景 | `systemBackground` | 白 | 黑 |
| 卡片背景 | `secondarySystemBackground` | 浅灰 | 深灰 |
| 分组背景 | `tertiarySystemBackground` | 更浅灰 | 更深灰 |
| 填充（进度条底） | `tertiarySystemFill` | 浅灰 | 中灰 |
| 主文字 | `label` | 黑 | 白 |
| 次文字 | `secondaryLabel` | 深灰 | 浅灰 |
| 弱文字 | `tertiaryLabel` | 中灰 | 中灰 |
| 主题蓝 | `tintColor` | 系统蓝 | 系统蓝 |

**Swift 引用**：直接用 `Color(.systemBackground)` 等。

### 1.3 避免使用

- ❌ 纯黑 `#000000` / 纯白 `#FFFFFF`（用 `label` / `systemBackground`）
- ❌ 透明度过低的灰（影响深色模式对比度）
- ❌ 鲜艳的纯红 / 纯绿（用 status color）

## 2. 字号

用 iOS Dynamic Type 标准样式，自动适配用户字号偏好。

| 角色 | SwiftUI Font | 实际 pt | 用途 |
|---|---|---|---|
| 大标题 | `.largeTitle` | 34 | 屏幕主标题 |
| 标题 1 | `.title` | 28 | 卡片大标题 |
| 标题 2 | `.title2` | 22 | 卡片次标题 |
| 标题 3 | `.title3` | 20 | — |
| 中标题 | `.headline` | 17 | 按钮文字 |
| 正文 | `.body` | 17 | 主要内容 |
| 标注 | `.callout` | 16 | — |
| 小标 | `.subheadline` | 15 | 次要内容 |
| 脚注 | `.footnote` | 13 | 辅助说明 |
| 极小 | `.caption` | 12 | 时间戳 / 元数据 |
| 极极小 | `.caption2` | 11 | — |

**SwiftUI 自动适配**：用户调大 / 调小系统字号时自动跟随。

## 3. 间距（8pt 网格）

| 用途 | 值 |
|---|---|
| 屏幕外边距 | 16pt |
| 卡片内边距 | 16pt |
| 卡片间距 | 12pt |
| 组件内间距 | 8pt |
| 文字行距 | 4-8pt |
| 极小间距（icon + 文字） | 4pt |

**Swift 引用**：
```swift
extension CGFloat {
    static let screenPadding: CGFloat = 16
    static let cardPadding: CGFloat = 16
    static let cardSpacing: CGFloat = 12
    static let componentSpacing: CGFloat = 8
}
```

## 4. 圆角

| 元素 | 圆角 |
|---|---|
| 屏幕级卡片 | 12pt |
| 组件级（如按钮、输入框） | 10pt |
| 小元素（如 badge） | 6pt |
| 圆形元素 | 50%（完美圆） |

**Swift 引用**：
```swift
extension CGFloat {
    static let cornerRadiusCard: CGFloat = 12
    static let cornerRadiusComponent: CGFloat = 10
    static let cornerRadiusSmall: CGFloat = 6
}
```

## 5. 阴影

iOS SwiftUI 用 `.shadow()` modifier：

| 元素 | 阴影 |
|---|---|
| 卡片（悬浮感） | `radius: 4, y: 2, opacity: 0.08` |
| 弹窗 / Alert | `radius: 16, y: 8, opacity: 0.16` |
| 普通元素 | 无阴影 |

**Swift 引用**：
```swift
.shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
```

## 6. 字体

- **唯一字体**：SF Pro（系统字体）
- **不用**第三方字体（避免 bundle 增大）
- **不用**自定义字重（用 system bold / semibold）

## 7. 图标

- **优先用** SF Symbols（系统图标）
- 自定义 icon 仅在必要时（如 app icon）

常用 SF Symbols：

| 用途 | SF Symbol |
|---|---|
| 刷新 | `arrow.clockwise` |
| 设置 | `gearshape` |
| 错误 | `exclamationmark.triangle` |
| 成功 | `checkmark.circle` |
| 警告 | `exclamationmark.circle` |
| 加载 | `ProgressView` |
| 退出 | `arrow.right.square` |
| 眼睛 / 查看 | `eye` |

## 8. 状态（UI 反馈）

| 状态 | UI |
|---|---|
| loading | `ProgressView` 居中 |
| empty | SF Symbol（大）+ 一句话说明 + 可选 CTA |
| error | SF Symbol `exclamationmark.triangle` + 错误描述 + 重试按钮 |
| success | SF Symbol `checkmark.circle` + 一句话（一般 toast） |

## 9. 动画

- **优先用** SwiftUI 内置动画（`.animation()` modifier）
- **时长**：0.2-0.3s（短促）
- **缓动**：默认 `easeInOut`
- **避免**：花哨动画、3D 效果、过长的转场

## 10. 无障碍（Accessibility）

- 所有交互元素加 `.accessibilityLabel`
- 颜色不能是唯一信息载体（配合文字 / 图标）
- 字号用 Dynamic Type
- 触摸目标 ≥ 44×44pt

## 11. 国际化

v1.0 默认中文（zh-Hans），预留英文接口。

**字符串提取**：MVP 阶段可硬编码中文字符串，v1.0 抽 `Localizable.strings`。

## References

- [mobile/README.md](./mobile/README.md) — iOS 端特有规范
- [mobile/screens.md](./mobile/screens.md) — 屏幕规格
- [mobile/components.md](./mobile/components.md) — 组件库
- Apple Human Interface Guidelines：https://developer.apple.com/design/human-interface-guidelines