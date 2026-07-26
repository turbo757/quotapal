# 0012. CloudKit 私有库同步 + APNs Relay

**Status**：Accepted
**Date**：2026-07-24
**Deciders**：项目维护者
**Related**：[0008](./0008-local-first-notifications.md)、[0011](./0011-macos-as-legacy-compatible-source.md)

## Context

当前正式数据流是：

`QuotaPalMac 本地采集 → SQLite → 本地 HTTP server → iOS 局域网读取`。

iPhone 离开局域网后无法读取新数据；iOS 本地通知也无法在 App 未运行时接收新的额度事实事件。跨网数据同步与远程事实通知的可靠性、数据范围和安全边界不同，不应通过直接公网暴露 Mac 本地 API 混合解决。

## Decision

跨网版采用两条独立链路，并安排在 3.0.0 交付：

1. 使用用户的 CloudKit private database 同步最新 provider 快照。
2. 使用独立 APNs Relay 投递 95% / 100% 等事实事件。
3. SQLite 继续是 Mac 唯一事实源；CloudKit 只是跨网副本。
4. APNs Relay 不保存 provider 快照或厂商凭据。
5. 厂商 OAuth/API key、局域网 bearer token 和 APNs `.p8` 不进入双端 App 的云同步数据。
6. CloudKit 或 Relay 故障不得阻断本地采集、SQLite、Mac UI、局域网 HTTP 或本地通知。

第一版要求 Mac 与 iPhone 登录同一个 iCloud 账号；跨 Apple ID、多租户和多 Mac 聚合另立决策。

## Consequences

### 正面

- 不公网暴露 QuotaPalMac 的配对和本地 API。
- 数据面与事件面可以独立降级、测试和运维。
- 厂商凭据继续只存在于用户 Mac。

### 负面

- 需要 Apple Developer Program、CloudKit Container、APNs capability 和 Relay 运维。
- CloudKit、APNs 和后台唤醒都不提供绝对准时保证。

### 风险

- iCloud 未登录或系统调度延迟会使快照滞后。
- APNs device token 可能变化，必须支持覆盖注册。
- 不能把“Relay 已接受”误报为“通知已展示或用户已阅读”。

## Alternatives Considered

### 公网 Tunnel 直接暴露 LocalServer

- 优点：实现快。
- 否决理由：扩大 `/pair` 与本地 API 攻击面，且 Mac 离线后没有快照副本。

### 自建数据库同时承担快照与推送

- 优点：控制完整。
- 否决理由：首版需要同时建设账号、权限、数据保留和 APNs，范围过大。

## References

- [0013](./0013-open-source-release-train.md)
- [notifications.md](../architecture/notifications.md)
