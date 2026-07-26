# 关键决策摘要

> 完整决策与上下文见 [docs/decisions](../decisions/README.md)。

| 主题 | 当前决策 | ADR |
|---|---|---|
| 项目形态 | 单一 GitHub 仓库，统一版本号 | [0013](../decisions/0013-open-source-release-train.md) |
| 首个稳定版本 | 1.0 macOS-only，本地源码与运行时 | [0015](../decisions/0015-macos-only-1-0-release-boundary.md) |
| iOS | 2.0 局域网伴侣，iPhone only、iOS 17+ | [0003](../decisions/0003-ios17-min-target.md) / [0013](../decisions/0013-open-source-release-train.md) |
| macOS | 原生菜单栏 App，自研本地采集 | [0007](../decisions/0007-macos-native-app.md) |
| 服务端 | 1.0 无服务端；QuotaPal Local API 留到 2.0 | [0015](../decisions/0015-macos-only-1-0-release-boundary.md) |
| 鉴权 | 1.0 无配对鉴权；2.0 再引入 | [0015](../decisions/0015-macos-only-1-0-release-boundary.md) |
| 通知 | 本地优先，跨网事实事件留 3.0 | [0008](../decisions/0008-local-first-notifications.md) |
| 跨网数据 | CloudKit private database 最新快照 | [0012](../decisions/0012-cloudkit-private-sync-and-apns-relay.md) |
| 跨网通知 | 独立 APNs Relay，不存快照 | [0012](../decisions/0012-cloudkit-private-sync-and-apns-relay.md) |
| 许可证 | Apache-2.0，第三方许可单列 | [0013](../decisions/0013-open-source-release-train.md) |

## 安全边界

- 厂商凭据只存在用户 Mac。
- SQLite 是 Mac 唯一事实源。
- 1.0 不签发或保存局域网配对 Token。
- CloudKit 只同步展示快照。
- APNs `.p8` 只存在 Relay secret store。

## 明确不做

- Touch ID / Face ID。
- v1 iPad / Mac Catalyst。
- v1 多 Mac 聚合。
- SMTP / Web Push。
- 直接公网暴露 LocalServer。
- 秒级或 exactly-once 的跨网通知承诺。
