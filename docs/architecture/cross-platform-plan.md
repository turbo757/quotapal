# 跨平台技术方案

> **2.0/3.0 设计草案，不是 1.0 当前实现。** 1.0 仅包含 macOS 本地链路；拆分前双端代码保存在 `codex/v2-ios-lan-preview`。

| 项 | 值 |
|---|---|
| 当前版本 | 1.0.0 macOS 本地版 |
| 平台 | macOS 14+ |
| 原则 | local-first、单一事实源、共享契约、云能力可选 |
| 决策 | [ADR-0013](../decisions/0013-open-source-release-train.md) |

## 当前架构

```text
Provider
   ↑
LocalCollectors ← LocalCredentials / Claude statusline
   ↓
QuotaAgent
   ↓
QuotaPalStore (SQLite/WAL，Mac 唯一事实源)
   ├── macOS Dashboard
   ├── Mac local notifications
   └── LocalServer → Bearer → iOS LAN client (2.0 Preview)
```

`QuotaPalKit` 共享模型、映射、采集器协议、通知规则和 UI；`QuotaPalStore` 隔离 macOS-only GRDB。

## 当前目录

```text
QuotaPalKit/      iOS/macOS 共享 Swift package
QuotaPalStore/    macOS-only SQLite package
macos/            QuotaPalMac
ios/              iPhone companion Preview
docs/             产品、架构、运维、设计和 ADR
scripts/          可重复执行的项目工具
```

0.10.0 不为追求目录外观进行大规模搬家。后续按编译边界逐步形成：

```text
QuotaPalLAN/      2.0 HTTP、配对、Bearer、Bonjour、LAN Client
QuotaPalCloud/    3.0 CloudKit、Envelope、Outbox、跨网 Loader
relay/            3.0 APNs Relay
```

## macOS 技术决策

- SwiftUI 菜单栏 App，Dock 可选。
- App 自身常驻，不增加 daemon/helper。
- 非 Mac App Store 分发；读取其他工具凭据需要非沙盒。
- FlyingFox 提供本地 HTTP，GRDB 提供 SQLite。
- Provider collector 隔离上游契约；失败保留最后快照。

## 局域网路径（2.0）

```text
iOS Dashboard
  → QuotaPalRemoteDataSource
  → HTTP + Bearer
  → QuotaPalMac LocalServer
  → SQLite snapshot
```

- 配对在局域网完成。
- Token 只存 iOS Keychain，Mac 只存 hash。
- Bonjour 负责发现和地址变化恢复。
- 2.0 不含 CloudKit entitlement。

## 跨网路径（3.0）

```text
数据面：Mac SQLite → CloudKit private database → iOS
事件面：Mac fact event → APNs Relay → APNs → iOS
```

- SQLite 仍是唯一事实源。
- CloudKit 只保存最新展示快照。
- iOS 按 `LAN → CloudKit → Cache` 降级。
- Relay 不保存快照或厂商凭据。
- `.p8` 只存在 Relay。
- 不承诺秒级或 exactly-once。

## 开源构建

- Xcode 工程不含个人 Development Team。
- 默认 bundle identifiers 为 `dev.quotapal.ios` 和 `dev.quotapal.macos`。
- unsigned build 不需要 Apple Developer 账号。
- signed device build 由贡献者选择自己的 Team 和 Bundle ID。
- CloudKit/APNs 配置不进入 0.10.0 默认构建。

## API 命名

`QuotaPalAPIClient`、`QuotaPalRemoteDataSource` 与 `quotaPalEncoder/Decoder` 是 QuotaPal 自有公共命名。0.10 调整了开发期 Keychain service，旧 Preview 配对需要重新建立。

## 版本路线

| 版本 | 技术交付 |
|---|---|
| 0.10.0 | 开源配置、许可证、CI、文档、敏感信息检查 |
| 1.0.0 | Mac 本地链路独立验收 |
| 2.0.0 | LAN 模块与 iOS 稳定验收 |
| 3.0.0 | Cloud 模块、Relay 和不同网络验收 |

## References

- [整体架构](./overview.md)
- [安全模型](./security.md)
- [通知架构](./notifications.md)
- [开源与分版本调整方案](../product/open-source-release-plan.md)
