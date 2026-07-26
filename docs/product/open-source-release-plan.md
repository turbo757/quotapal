# QuotaPal 开源与分版本调整方案

> 本文定义公开仓库的产品范围、版本边界与迁移顺序。发布列车见 [ADR-0013](../decisions/0013-open-source-release-train.md)，1.0 严格边界见 [ADR-0015](../decisions/0015-macos-only-1-0-release-boundary.md)。

## 目标

- 首次开源聚焦可独立运行的 macOS 本地能力。
- iOS 局域网客户端和跨网能力分别作为后续正式版本。
- 1.0 公开源码与构建图只保留 macOS 本地能力。
- 默认构建不依赖维护者 Apple Team、CloudKit 或 APNs。
- iOS/LAN 拆分前实现保存在 `codex/v2-ios-lan-preview`，不进入 1.0。

## 版本范围

| 版本 | 定位 | 稳定能力 |
|---|---|---|
| 0.10.0 | 开源准备版 | 公开构建配置、许可证、贡献规范、安全说明、CI、文档同步 |
| 1.0.0 | macOS 本地版 | 本地采集、SQLite、菜单栏、Mac 本地通知 |
| 2.0.0 | iOS 局域网双端版 | 配对、Bearer、Bonjour、本地 HTTP、iOS Dashboard |
| 3.0.0 | 跨网版 | CloudKit 最新快照、LAN/Cloud/Cache 降级、APNs Relay |

## 仓库边界

```text
QuotaPalKit      1.0 本地模型、映射、采集、规则与 UI
QuotaPalStore    SQLite、本地历史和通知账本
macos/           macOS App 壳
docs/            当前文档与后续版本设计
```

2.0 开发时再加入 `QuotaPalLAN` 和 `ios/`；3.0 再加入
`QuotaPalCloud` 和 `relay/`。这些未来目录不应以空壳或未发布代码进入 1.0。

## 发布原则

- `main` 只接受通过测试、文档同步且不泄露本地配置的变更。
- 版本使用 `vX.Y.Z` Tag；GitHub Release 只描述该版本已经交付的能力。
- Provider 集成区分 Stable、Preview、Unavailable。
- 不承诺非官方 Provider 接口永久可用。
- 不将 Relay 接受、APNs 接受、系统展示和用户阅读混为一个状态。

## 验收线

### 0.10.0

- 无个人 Team 和个人 Bundle ID。
- 无 CloudKit/APNs entitlement。
- 有许可证、第三方许可、贡献指南、安全政策和行为准则。
- 有 Package 测试及双端 unsigned build CI。
- README 与当前架构一致。
- 当前文件和 Git 历史通过敏感信息扫描。

### 1.0.0

- Mac 本地能力可独立使用。
- 源码与 workspace 不含 iOS、LAN server、CloudKit 或 Relay。
- 新用户能够按 README 从源码构建。

### 2.0.0

- 同局域网扫码或匹配码配对成功。
- LocalServer 强制 Bearer。
- 地址漂移后 Bonjour 可恢复。
- 构建不需要 CloudKit。

### 3.0.0

- 不同网络读取最新云快照。
- SQLite 保持唯一事实源。
- 旧 revision 不回滚 UI。
- `.p8` 只在 Relay secret store。
- CloudKit/Relay 故障不影响本地链路。
