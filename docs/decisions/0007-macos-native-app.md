# 0007. 自研 macOS 原生 app（菜单栏 + 本地采集）取代 legacy-collector

**Status**: Accepted
**Date**: 2026-06-21
**Deciders**: 用户 + Mavis
**Supersedes**: [0004](./0004-no-mac-menubar-app.md)

## Context

[0004](./0004-no-mac-menubar-app.md) 当初决定「不做 Mac 菜单栏 app，Mac 端直接用 legacy-collector 自带 dashboard」，前提是 **legacy-collector 长期可用、QuotaPal 只做 iOS 客户端**。

此后产品方向变化（详见 [cross-platform-plan.md](../architecture/cross-platform-plan.md)）：

- 目标从「legacy-collector 的 iOS 客户端」升级为「**自有跨平台产品，逐步取代 legacy-collector**」。
- 核心约束浮现：Claude Code / Codex 等**本地 OAuth token 只存在于 Mac 本地**（Keychain / dotfile），iOS 物理上采集不到 → 必须有一个常驻 Mac 的进程负责采集，并把数据喂给 iPhone。
- legacy-collector 是 GPL，长期依赖它有许可与可维护性风险；且其 dashboard 是 Material Design 3，与 QuotaPal 视觉割裂。

「常驻 Mac、负责采集、对外供数」恰好就是一个菜单栏 app 的形态——于是 0004 的前提不再成立。

## Decision

**自研 macOS 原生 SwiftUI app（MenuBarExtra 菜单栏 + 主窗口），逐步取代 legacy-collector。**

- **形态**：优先菜单栏常驻（quota 是「瞥一眼」场景），App 自身常驻即替代 daemon 的「常在线」，**不内置独立 daemon/helper**。
- **数据**：mac app 自身做 **clean-room 本地采集**（读本机凭据 → 调 provider 官方 usage 接口），不引入任何 legacy-collector 代码（只依据公开「事实」：凭据路径 / 接口形状）。
- **复用**：UI / 模型 / 映射管线全部走 `QuotaPalKit`，与 iOS 共享，菜单栏壳只做平台 API。
- **对外供数**：mac app 起本地 HTTP server（[FlyingFox](../architecture/cross-platform-plan.md)，MIT），暴露 legacy-collector **兼容形状**端点，iOS 改个地址即零改动接入。
- **分发**：非 MAS（Developer ID 签名 + 公证），因 App Sandbox 读不了本地工具凭据。

## Consequences

### 正面

- **iOS 数据源不再依赖 legacy-collector**：本地工具型 provider 也能采集（iOS 物理做不到的部分由 mac 补齐）。
- **视觉统一**：两端共用 QuotaPalKit 的设计系统，不再有 dashboard 风格割裂。
- **去 GPL 依赖**：网络边界 + clean-room 隔离，无许可传染风险。
- **协议兼容**：iOS 把登录地址指向 mac app 即可，几乎不动代码。

### 负面

- **工作量回升**：需写 macOS target、菜单栏集成、本地采集器、本地 server（0004 当初正是为省这部分）。
- **非沙盒 / 非商店**：读本地凭据需放弃 MAS，分发改 `.dmg` + 公证。
- **维护采集器**：provider 接口非官方/易变，需 adapter 隔离 + 失败保留旧快照。

### 风险

- 首次读 Keychain / 本地网络会触发系统授权弹窗 → 需首启说明引导。
- provider 接口变更 → adapter 隔离、标注实验性、失败降级。

## Alternatives Considered

### 备选：维持 0004（继续用 legacy-collector dashboard）

- **优点**：零额外工作量。
- **否决理由**：无法摆脱对 GPL 工具的长期依赖；且无法把「本地工具采集」纳入自有产品闭环。

### 备选：mac 端做独立后台 daemon/helper（而非菜单栏 app）

- **优点**：纯后台、无 UI。
- **否决理由**：App 本就需常驻 UI 看 quota，再拆后台进程重复；LaunchAgent 签名/授权坑多。

### 备选：上架 Mac App Store（沙盒）

- **否决理由**：沙盒读不了 Anthropic 的 Keychain 条目 / Codex dotfile，核心功能架构级做不到。详见 [cross-platform-plan.md](../architecture/cross-platform-plan.md) §3。

## References

- [cross-platform-plan.md](../architecture/cross-platform-plan.md) — 完整技术方案与决策记录
- [0004](./0004-no-mac-menubar-app.md) — 被本 ADR 取代的原决策
- [0001](./0001-ios-as-legacy-client.md) — iOS 仍是「legacy-collector 兼容形状 API」的客户端，只是该 API 改由自有 mac app 提供
