# AGENTS.md

> AI Agent 在 QuotaPal 项目工作的入口文档。先读本文件，再读 [task-state.md](./task-state.md)。

## 项目一句话

QuotaPal 1.0 是 local-first macOS AI 额度管家：在本机采集、保存并展示额度，不提供 iOS、局域网或跨网访问。

## 必读文档（按顺序）

1. [task-state.md](./task-state.md)
2. [docs/architecture/overview.md](./docs/architecture/overview.md)
3. [docs/architecture/provider-features.md](./docs/architecture/provider-features.md)
4. [docs/operations/local-dev.md](./docs/operations/local-dev.md)
5. [docs/decisions/README.md](./docs/decisions/README.md)

## 关键技术事实

- **版本边界**：1.0 Mac 本地；2.0 计划 iOS + LAN；3.0 计划 CloudKit + APNs Relay。
- **1.0 排除项**：源码与构建图不含 iOS target、LocalServer、配对、Bearer、Bonjour、QR 或 CloudKit/APNs。
- **事实源**：Mac SQLite 是唯一事实源，QuotaPalMac UI 读取本地快照。
- **通知**：1.0 只做 Mac 本地通知。
- **macOS 入口**：菜单栏始终保留；Dock 图标由设置开关控制；关窗不退出，明确退出才停止采集。
- **平台**：macOS 14+；Xcode 26.5+。
- **构建**：只从根 `QuotaPal.xcworkspace` 构建 `QuotaPalMac`。
- **后续代码**：拆分前双端实现保存在 `codex/v2-ios-lan-preview`，不得直接混回 1.0。

## 项目结构

```text
quotapal/
├── README.md
├── AGENTS.md
├── CHANGELOG.md
├── task-state.md
├── LICENSE
├── Config/
├── .github/
├── docs/
├── QuotaPalKit/       ← 本地模型、采集、映射、规则与 UI
├── QuotaPalStore/     ← macOS SQLite/GRDB
├── macos/             ← QuotaPalMac
└── scripts/
```

## 协作约定

- Agent 负责调研、Swift 代码、文档与 debug 分析；用户负责 Xcode 操作、真实凭据验收和业务判断。
- 通用本地能力写到 `QuotaPalKit/`；持久化写到 `QuotaPalStore/`；App 专属代码写到 `macos/QuotaPalMac/`。
- 不把网络服务或移动端代码加回 1.0；未来工作从 2.0 分支提取到 `QuotaPalLAN`。
- 架构、平台、依赖和安全模型变更必须先写 ADR。
- 开源贡献遵守 [CONTRIBUTING.md](./CONTRIBUTING.md)。

## 关键决策

| ADR | 决策 | 状态 |
|---|---|---|
| [0002](./docs/decisions/0002-quotapal-naming.md) | 项目命名：QuotaPal | Accepted |
| [0007](./docs/decisions/0007-macos-native-app.md) | 自研 macOS 原生 app | Accepted |
| [0009](./docs/decisions/0009-claude-statusline-bridge.md) | Claude Code statusline 桥接 | Accepted |
| [0013](./docs/decisions/0013-open-source-release-train.md) | 单仓库三阶段发布 | Accepted |
| [0015](./docs/decisions/0015-macos-only-1-0-release-boundary.md) | 1.0 严格 macOS-only 代码边界 | Accepted |

0003、0008、0012、0014 等 iOS/LAN/Cloud 决策保留为后续版本设计历史，不代表 1.0 已包含对应实现。

## 明确不做

- 不在 1.0 添加 iOS、LAN server、配对或跨网能力。
- 不用公网 Tunnel 暴露本机数据。
- 不上传 Provider 凭据。
- 不做 Touch ID / Face ID、多 Mac 聚合、iPad 或 Mac Catalyst。

## 文档维护

- 新增 Provider 前更新 [provider-features.md](./docs/architecture/provider-features.md)。
- 架构变更前先写 ADR。
- 事故写入 `docs/incidents/`；废弃材料移到 `docs/archive/` 并标明状态。

## 当前状态

**1.0.0 macOS 本地版收尾**（2026-07-25）：

- 开源基础与本地采集链路已完成。
- iOS/LAN 已从 1.0 源码和 workspace 隔离。
- Claude / Codex 已有运行验证。
- Kimi / Cursor / MiniMax / Gemini collectors 待真实凭据验证。
- 当前剩余验证和提交见 [task-state.md](./task-state.md)。
