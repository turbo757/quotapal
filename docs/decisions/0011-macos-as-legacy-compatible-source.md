# 0011. macOS QuotaPalMac 自托管 legacy-collector 兼容 API

**Status**: Accepted
**Date**: 2026-06-22
**Deciders**: 用户 + Mavis
**Supersedes**: [ADR-0001](./0001-ios-as-legacy-client.md)（部分，服务端身份反转）
**Related**: [ADR-0007](./0007-macos-native-app.md)、[ADR-0009](./0009-claude-statusline-bridge.md)

## Context

ADR-0001（2026-06-19）规定 iOS app = legacy-collector daemon HTTP 客户端。但在 0.4 增量 1 + Step 4a-4b（2026-06-21）执行了两次反转：

1. **增量 1**：架构从 collect-on-demand 翻为 **后台 Agent → SQLite Store → UI/HTTP 三层**，macOS 端不再被动消费 legacy-collector，而是自带后台轮询
2. **Step 4a**：macOS 端启用 **clean-room 本地采集**（`LocalCredentials` 读本机 Claude/Codex OAuth → `LocalCollectors` 直采厂商 usage API），不再依赖 legacy-collector daemon
3. **Step 4b**：macOS 端起 **对外 HTTP server（FlyingFox）**，暴露 legacy-collector 兼容形状 API（`/api/capabilities` `/api/providers/status` `/api/<provider>/current`）

iOS 端**形态完全不变**：仍是 HTTP 客户端、仍解 legacy-collector 形状 JSON、`legacy-collectorClient` 代码一行未改。

## Decision

**iOS app 仍是 HTTP 客户端，但服务端身份从 legacy-collector daemon 反转为 QuotaPalMac 自托管 server，保持 legacy-collector API 形状兼容**。

具体含义：
- HTTP API 路径 / 字段名 / JSON 形状 **严格对齐** legacy-collector（iOS 端零改动）
- 数据来源 = macOS 本机直采厂商 API（不经 legacy-collector daemon）
- 鉴权从 HTTP Basic Auth → bearer token（增量 3 起）

## Consequences

### 正面

- **iOS 零回归**：`legacy-collectorClient` / `Endpoints` / `QuotaPalModels` 代码不变
- **数据更准**：直采厂商 usage API（如 Anthropic `oauth/usage`、Codex `wham/usage`），不经 legacy-collector 多一层缓存
- **不依赖 legacy-collector daemon**：用户无需安装 / 配置 legacy-collector，QuotaPalMac 自给自足
- **历史样本可控**：QuotaPalMac 自己用 GRDB（QuotaPalStore）落盘，不与 legacy-collector 的 SQLite 抢路径

### 负面

- **每加一个 provider 都要在 QuotaPalMac 写采集器**（不再"加 legacy-collector 就有"），但增量小、Swift 类型一致
- **凭据读取依赖 macOS Keychain / dotfile**：仅 `#if os(macOS)`，iOS 沙盒读不到（无影响，iOS 不参与采集）

### 风险

- **API 形状偏离 legacy-collector**：若 legacy-collector 升级改了形状，QuotaPalMac 不会自动跟随；需要 grep `legacy-collectorEncoder/Decoder` 同步
- **多 server 实例**：若用户同时跑 legacy-collector 和 QuotaPalMac 在同一端口会冲突，已在 task-state.md 记录变通方案（`QP_SERVER_PORT=9212`）

## References

- [CHANGELOG.md](../../CHANGELOG.md) 0.4 增量 1 / Step 4a / Step 4b
- [QuotaPalKit/Sources/QuotaPalKit/LocalCollectors.swift](../../QuotaPalKit/Sources/QuotaPalKit/LocalCollectors.swift)
- `codex/v2-ios-lan-preview:QuotaPalKit/Sources/QuotaPalKit/LocalSnapshotService.swift`
- `codex/v2-ios-lan-preview:macos/QuotaPalMac/LocalServer.swift`
