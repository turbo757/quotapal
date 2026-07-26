# PRD：系统集成 + 设置（增量 4）

> 精简版，仅覆盖本增量。

## 背景与问题

当前 macOS app **关掉就停止采集**，必须一直开着（甚至靠 Xcode）。要让 qp「装上即常驻、不用管」，需要：开机自启 + 后台常驻 + 一个设置入口。同时配对/扫码入口需要更合理的归位与退出方式。

## 目标

qp 成为真正的后台常驻菜单栏工具：开机自启、关窗不退出、有设置页管理自启与已配对设备、有明确退出方式。

## 范围

**本增量做**：开机自启 + 关窗不退出 + 菜单栏面板入口整理（设置/扫码）+ 设置页（自启开关 + 已配对设备 + 解除 + Dock 图标开关）+ 退出入口

**本增量不做**（推迟）：采集间隔/端口设置（固定 120s / 9211）、桥接开关（默认逻辑、静默无 UI）

## 功能点

### A. 后台常驻 / 开机自启

| 功能点 | 说明 |
|---|---|
| 开机自启 | `SMAppService.mainApp` 注册登录项；设置页开关控制 register/unregister |
| 关窗不退出 | 关闭面板/窗口仅收起 UI，采集 agent + HTTP server 继续后台运行 |
| 显示形态 | 默认菜单栏模式（`.accessory`，不占 Dock）；设置页可切换为 Dock + 菜单栏双入口（`.regular`） |

### B. 菜单栏面板

点菜单栏图标弹出面板（沿用现有 `MenuBarExtra` + DashboardScreen）：

```
┌──────────────────────────┐
│ QuotaPal      [⚙️] [扫码]  │  右上：设置 · 扫码（绑定后隐藏）
│ ──────────────────────── │
│ [Claude 卡片]             │
│ [Codex 卡片]              │
│ ...                       │
│                  [退出 ⏻] │  右下：退出 QuotaPal
└──────────────────────────┘
```

| 功能点 | 说明 |
|---|---|
| ⚙️ 设置入口 | 右上角，进入设置页 |
| 扫码入口 | 右上角；**未绑定时显示，绑定后隐藏**（信息移至设置页） |
| 退出入口 | **右下角「退出 QuotaPal」** → `NSApplication.shared.terminate`（终止采集/server/app） |
| 桥接 | 静默自动注入，无任何 UI |

### C. 设置页（⚙️ 进入）

| 功能点 | 说明 |
|---|---|
| 开机自启开关 | 开/关 SMAppService 登录项；状态持久化（UserDefaults） |
| Dock 图标开关 | 开/关 `app.showDockIcon`；打开后显示 Dock 图标，关闭后恢复仅菜单栏 |
| 已配对设备 | 绑定后显示设备名 + 配对时间 + 最近活跃；未绑定时提示去扫码 |
| 解除设备 | 每台设备「解除」→ 删设备表项 → 该 iOS 后续 401；解除后扫码入口在面板恢复显示 |

### D. Dock 双入口（设置页开关控制）

| 功能点 | 说明 |
|---|---|
| 持久化 | `app.showDockIcon=false` 为默认；用户切换后下次启动沿用 |
| 运行时切换 | Toggle 立即调用 `NSApp.setActivationPolicy(.regular/.accessory)`，不要求重启 |
| 面板一致性 | 菜单栏图标与 Dock 图标都打开同一个 `380 x 560` 紧凑面板 |
| Dock 点击 | 仅开关打开时有 Dock 入口；点击 Dock 图标展开菜单栏面板 |
| 默认开窗 | Dock 点击事件由 app 消费，不自动打开独立主窗口 |

## 桥接静默注入（确认逻辑）

首次启动检测桥接未装则**静默注入**（改 `~/.claude/settings.json`，已备份/幂等，见 [ADR-0009](../decisions/0009-claude-statusline-bridge.md)）。无 UI、无提示、无开关——属采集必要前提。原 Dashboard 顶部的桥接行移除。

## 数据 / 实现要点

- **持久化**：自启状态、显示偏好等存 `UserDefaults`
- **关窗不退出**：窗口关闭不触发 app 终止；采集 agent + HTTP server 继续后台运行
- **Dock 显示**：`app.showDockIcon` 决定 `.regular` / `.accessory`；菜单栏入口始终保留
- **菜单栏面板控制**：使用可编程控制的菜单栏 popover；Dock reopen 优先触发该 popover
- **设备表**：复用增量 3 的 `paired_device`（PairingStore）；解除 = 删除该行（需补 `PairingStore.removeDevice` + `GRDBQuotaStore` 实现）
- **绑定状态判断**：设备表是否有记录 → 决定面板扫码入口显隐 + 设置页设备区

## 验收标准

- 开机后 qp 自动在菜单栏出现并开始采集（开了自启时）
- 关闭面板后，curl server 仍返数据（后台未退出）
- 「退出 QuotaPal」后，菜单栏图标消失、server 端口不再监听
- 设置页关「开机自启」→ 重启后不再自动拉起
- 设置页开「在 Dock 展示图标」→ Dock 图标出现；关闭后 Dock 图标消失
- 开启 Dock 图标后点击 Dock 图标 → 展开菜单栏面板，不闪屏、不自动打开独立主窗口
- 已绑定 iOS 后，面板扫码入口隐藏、设备出现在设置页
- 设置页「解除」后，该 iOS 请求 401、面板扫码入口恢复

## 影响的现有代码

- `macos/QuotaPalMac/QuotaPalMacApp.swift`：activationPolicy 双模式、菜单栏 popover、Dock reopen、关窗不退出、SMAppService
- `macos/QuotaPalMac/DashboardScreen.swift`：移除桥接行；扫码行 → 面板右上入口（绑定后隐藏）；加 ⚙️ 设置入口 + 右下退出
- 新增 `macos/QuotaPalMac/SettingsView.swift`：自启开关 + 已配对设备 + 解除
- 新增 `macos/QuotaPalMac/LoginItem.swift`（或并入 App）：SMAppService 封装
- 新增 `macos/QuotaPalMac/DockIconVisibility.swift`：Dock 开关偏好 + activation policy 封装
- 新增 `macos/QuotaPalMac/StatusBarController.swift`：菜单栏图标 + 可编程展开 popover
- `QuotaPalKit` PairingStore + `QuotaPalStore` GRDBQuotaStore：补 `removeDevice` / 列出设备
- 桥接静默注入：App 启动时 `ClaudeBridgeManager.default.install()`（若未装）

## 实现拆分（建议）

- **Step A**：后台常驻（activationPolicy + 关窗不退出 + SMAppService + 桥接静默注入）+ 退出入口。运行时验证：关窗后台存活、退出生效、自启。
- **Step B**：设置页 + 面板入口整理（设置/扫码显隐）+ 设备解除。
