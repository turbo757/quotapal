# 0001. iOS app = legacy-collector 兼容 API 的客户端

**Status**: Superseded by [ADR-0011](./0011-macos-as-legacy-compatible-source.md)（2026-06-22）
**Date**: 2026-06-19
**Deciders**: 用户 + Mavis

---

> ⚠️ **已被 [ADR-0011](./0011-macos-as-legacy-compatible-source.md) 取代**
>
> 本 ADR 决定了 iOS app 只走 HTTP 客户端形态、不直接调厂商 API。这一**形态决策仍然有效**。
>
> 但 **HTTP 服务端身份发生了反转**：
> - 原决策：服务端 = legacy-collector daemon（Go）
> - 现状：服务端 = macOS QuotaPalMac app（Swift，自托管），暴露的 API **仍兼容 legacy-collector 形状**，iOS 端零改动
>
> 此外，鉴权方式从 HTTP Basic Auth → bearer token + 扫码配对（增量 3 / 0.4）。
>
> 详见 [ADR-0011](./0011-macos-as-legacy-compatible-source.md) 与 [ADR-0007](./0007-macos-native-app.md)。

---

## Context（历史背景，2026-06-19 决策时）

iOS app 要展示 Claude / Codex / MiniMax / Cursor 等多个 AI provider 的实时配额。两种架构可选：

**方案 A**：iOS app 直接调各家厂商的 quota API（`api.anthropic.com`、`chatgpt.com/wham/usage` 等）
**方案 B**：iOS app 调本地 Mac 上的 legacy-collector daemon HTTP API（`http://mac.local:9211`）

## Decision（原决策）

**采用方案 B**：iOS app 作为 legacy-collector daemon 的客户端，通过 HTTP API 拉取已轮询好的数据。

iOS app 不直接实现任何 provider 的 quota API 调用逻辑。

## Consequences（原描述）

### 正面

- **复用 legacy-collector 50,000+ 行 Go 代码**：包括 polling 引擎、SQLite 存储、burn rate 计算、异常检测、历史趋势
- **工作量减半**：从 4-6 周降到 1.5-2 周（不需要 8 个 provider 各写一份 Swift 客户端）
- **数据一致性**：iOS app 看到的和 Mac legacy-collector dashboard 看到的完全一致
- **后续 legacy-collector 新增 provider 自动可用**：iOS app 只需新增 1 个 Swift model + 1 个 endpoint 调用
- **法律风险为零**：iOS app 不链接 legacy-collector 代码（GPL-3.0），纯 HTTP 调用不传染协议

### 负面

- **Mac 必须开着**：daemon 不跑就看不到数据（**0.4 后仍成立**：QuotaPalMac 不跑也看不到数据）
- **实时性降低一层**：legacy-collector 默认 60s 轮询 + iOS app 拉 = 最坏 2 分钟延迟
- **依赖本地网络**：iPhone 必须跟 Mac 在同一 WiFi
- **不能离开 Mac 用**：在咖啡店用 iPhone 看不了

### 风险（已 0.4 起部分缓解）

- **Mac 关机**：iOS app 完全不可用 — 仍成立
- **legacy-collector daemon 升级 / 改 API** — **不再适用**：现在服务端是 QuotaPalMac 自托管，iOS / Mac 端代码同 repo 同步演进
- **网络配置**：扫码配对 + Bonjour 发现替代手填 IP（增量 3）

## Alternatives Considered

（同原文，略）

## References

- [ADR-0011](./0011-macos-as-legacy-compatible-source.md) — 取代本 ADR 的服务端身份反转
- [ADR-0007](./0007-macos-native-app.md) — macOS 端从"客户端 legacy-collector"翻为"原生 SwiftUI app"
- [docs/architecture/overview.md](../architecture/overview.md) — 当前架构图
