# 屏幕规格（iOS 端）

> MVP 三个核心屏幕的规格说明。

## 屏幕清单

| 屏幕 | 路径 | 优先级 | 数据源 |
|---|---|---|---|
| 连接 Mac | `ios/QuotaPal/Views/Login/LoginView.swift` | 🔴 P0 | 扫码 / 匹配码（不需远程数据） |
| Dashboard | `ios/QuotaPal/Views/Home/DashboardView.swift` | 🔴 P0 | QuotaPalMac Local API |
| ProviderDetail | `ios/QuotaPal/Views/ProviderDetail/ProviderDetailView.swift` | 🟡 P1 | `/api/history` |

---

## 1. 连接 Mac（首次启动 / 已解除配对）

### 用途

iOS 首次启动或已解除配对时显示。引导用户用扫码或匹配码与 Mac 上的 QuotaPalMac 建立配对（详见 [ADR-0014](../../decisions/0014-quotapal-owned-api-naming.md)）。

旧 URL + 用户名 + 密码三字段表单已废（CHANGELOG 0.4「过渡清理」），现 iOS 端只走扫码 / 匹配码两条路径，bearer token 存 Keychain。

### 布局（0.5 设计稿 ②）

```
┌──────────────────────────────────────┐
│                                      │
│              [QuotaPal 蓝渐变方块]    │  ← hero icon (78×78)
│                                      │
│           连接你的 Mac                │  ← 26pt heavy
│  连接 Mac 后，即可在 iPhone 上查看    │  ← 副标 15pt 50%
│         AI 服务额度与状态。           │
│                                      │
│                                      │
│  ┌────────────────────────────────┐  │
│  │  [⎚]      连接 Mac              │  │  ← 主按钮（54pt，蓝渐变 + 阴影）
│  └────────────────────────────────┘  │
│  ┌────────────────────────────────┐  │
│  │       传输匹配码                 │  │  ← 次按钮（50pt，白底 5%）
│  └────────────────────────────────┘  │
│                                      │
└──────────────────────────────────────┘
```

### 路径

| 按钮 | 行为 |
|---|---|
| 连接 Mac | 进 `PairingFlowView(entryMode: .scan)` 全屏扫码（蓝色角标 + 扫描线，设计稿 ③） |
| 传输匹配码 | 进 `PairingFlowView(entryMode: .manual)` 底部 sheet（6 单元格 + 内联错误，设计稿 ④） |

### 状态

| 状态 | UI |
|---|---|
| idle | 双按钮可点击 |
| scanning | 全屏 AVCapture + 角标 / 扫描线 / 顶栏关闭 + 「手动输入匹配码」回退入口 |
| matching | sheet 6 单元格，当前位蓝色边 + 外发光；满 6 位自动提交 |
| error | 内联红色 "匹配码错误，请重新输入"（`PairingClient.invalidCode`） |
| success | 关闭 sheet → 跳 Dashboard（bearer token 已存 Keychain） |

拆分前参考实现位于 `codex/v2-ios-lan-preview` 分支的
`ios/QuotaPal/Views/Login/LoginView.swift` 与
`ios/QuotaPal/Pairing/PairingFlowView.swift`。

---

## 2. Dashboard

### 用途

主屏幕。展示 4 个 provider 的当前配额。

### 布局

```
┌──────────────────────────────────────┐
│  QuotaPal                  [↻]  [⚙] │  ← 导航栏
├──────────────────────────────────────┤
│ [Anthropic][Codex][MiniMax][Cursor]  │  ← Provider tab bar（横向滚动）
├──────────────────────────────────────┤
│                                      │
│ ┌──────────────────────────────────┐ │
│ │ 5-Hour Limit                     │ │  ← 卡片 1
│ │ ▓▓▓▓▓░░░░░  52%                  │ │
│ │                  3h 24m 后重置   │ │
│ │ [healthy]                        │ │
│ └──────────────────────────────────┘ │
│                                      │
│ ┌──────────────────────────────────┐ │
│ │ Weekly All-Model                 │ │  ← 卡片 2
│ │ ▓▓░░░░░░░  18%                  │ │
│ │                  4d 12h 后重置   │ │
│ │ [healthy]                        │ │
│ └──────────────────────────────────┘ │
│                                      │
│ ┌──────────────────────────────────┐ │
│ │ ...                              │ │
│                                      │
│ ──────────────────────────────────── │
│ 上次更新：17:25:03                   │  ← Footer 元数据
└──────────────────────────────────────┘
```

### 交互

| 元素 | 行为 |
|---|---|
| ↻ 刷新按钮 | 触发 `DashboardViewModel.refresh()` |
| ⚙ 设置按钮 | 跳转 Settings（v1.0） |
| Provider tab | 切换显示不同 provider 卡片 |
| 卡片 | 点击进入 ProviderDetail（v1.0） |
| 下拉刷新 | ScrollView `.refreshable` modifier |

### 状态

| 状态 | UI |
|---|---|
| loading | 卡片位置显示 `ProgressView` |
| empty | "该 provider 暂未配置" |
| error | 整屏错误 + 重试按钮 |
| stale | 卡片显示 `stale` badge + 灰进度条 |
| success | 正常显示 |

### 数据刷新

- **进 app 立即拉一次**
- **前台每 60s 自动轮询**
- **下拉手动刷新**
- **后台 → 前台时刷新一次**（`.onChange(of: scenePhase)`）

---

## 3. ProviderDetail（v1.0）

### 用途

点 Dashboard 卡片进入，看该 provider 的历史趋势。

### 布局

```
┌──────────────────────────────────────┐
│ [< Codex                              │  ← back + provider name
├──────────────────────────────────────┤
│                                      │
│  5-Hour Limit                         │  ← quota 名称
│  ┌──────────────────────────────────┐│
│  │                                  ││
│  │  [Swift Charts 趋势图 1h]        ││  ← Area chart
│  │  ▁▂▃▅▇█▇▅▃                       ││
│  │                                  ││
│  └──────────────────────────────────┘│
│  [1h] [6h] [24h] [7d] [30d]            │  ← 时间范围切换
│                                      │
│  Insights                             │
│  • 当前速率：8.5 %/h                  │
│  • 预测：5h 用到 52%                  │
│  • 状态：healthy                      │
│                                      │
└──────────────────────────────────────┘
```

### 交互

| 元素 | 行为 |
|---|---|
| back | 返回 Dashboard |
| 时间范围按钮 | 切换 chart 时间窗口（重新请求 `/api/history`） |
| chart | 静态展示，可滚动 / 缩放（Swift Charts） |

---

## 通用规则

### 顶部导航栏

- 大标题：仅 Dashboard 用（iOS 大标题风格）
- 其他屏：标准 inline title
- 右上角工具按钮：图标 + 简短文字（用图标即可）

### 安全区

- 顶部：尊重 notch / Dynamic Island
- 底部：尊重 home indicator

### 旋转

- 支持横屏（iPhone）
- iPad 暂不考虑（v1.0 不做）

## References

- [components.md](./components.md) — 卡片 / 按钮 / 进度条样式
- [states.md](./states.md) — loading / empty / error
- [api-mapping.md](./api-mapping.md) — 视图 ↔ endpoint 映射
