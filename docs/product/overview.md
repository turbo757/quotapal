# 项目概述

| 项 | 值 |
|---|---|
| 项目名 | QuotaPal |
| 定位 | Local-first AI 额度管家 |
| 当前版本 | 1.0.0 macOS 本地版 |
| 平台 | macOS 14+ |
| 许可证 | Apache-2.0 |
| 目标用户 | 同时使用多个 AI 服务的开发者与重度用户 |

## 一句话定位

> 在 Mac 菜单栏统一查看 Claude、Codex、Kimi、Cursor、MiniMax、Gemini 等 AI 服务的额度；后续通过 iPhone 局域网伴侣和跨网版本扩展可达性。

## 核心问题

- 多个 AI 服务的额度分散，难以统一判断可用性。
- 额度周期不同，容易在工作中途被限流。
- 本地工具型 Provider 的登录态只存在于 Mac，手机无法直接采集。
- Provider 接口可能变化，需要隔离失败并保留最后有效快照。

## 产品原则

1. Mac 是本地工具型 Provider 的唯一采集端。
2. Provider 凭据不写入 QuotaPal SQLite，也不离开 Mac。
3. SQLite 是 Mac 的唯一事实源。
4. 单个 Provider 失败不影响其他卡片。
5. 实验性 Provider 明确标记 Preview，不包装成稳定能力。
6. 云能力不能成为 Mac 本地能力的启动前提。

## 发布范围

| 版本 | 稳定能力 |
|---|---|
| 0.10.0 | 开源仓库、构建、许可证、安全、贡献与 CI 准备 |
| 1.0.0 | macOS 本地采集、SQLite、菜单栏、本地通知 |
| 2.0.0 | iOS + Mac 局域网配对、Bearer、Bonjour、Dashboard |
| 3.0.0 | CloudKit 最新快照与 APNs Relay 事实事件 |

完整方案见 [open-source-release-plan.md](./open-source-release-plan.md)。

## 明确边界

- 不支持 Touch ID / Face ID 解锁。
- 1.0 源码和构建图不含 iOS、LAN server 或跨网能力。
- 2.0 不承诺脱离局域网可用。
- 3.0 不承诺秒级实时或 exactly-once 通知。
- v1 不做 iPad、Mac Catalyst 或多 Mac 聚合。
- 不复制第三方项目代码；Provider 采集与 QuotaPal 数据模型通过 clean-room 实现。

## References

- [产品规划](./product-plan.md)
- [路线图](./roadmap.md)
- [关键决策摘要](./decisions-summary.md)
- [整体架构](../architecture/overview.md)
- [ADR 索引](../decisions/README.md)
