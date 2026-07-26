# 0013. 单仓库开源与三阶段发布列车

**Status**：Accepted
**Date**：2026-07-24
**Deciders**：项目维护者
**Related**：[0007](./0007-macos-native-app.md)、[0011](./0011-macos-as-legacy-compatible-source.md)、[0012](./0012-cloudkit-private-sync-and-apns-relay.md)

## Context

QuotaPal 已同时存在 macOS 本地采集、iOS 局域网客户端和跨网同步实验代码。如果第一次开源就把全部能力作为一个稳定产品发布，贡献者需要同时处理双端签名、本地网络、CloudKit 和 APNs，构建门槛和安全审计范围都过大。

另一方面，拆成多个仓库会让共享模型、局域网协议和版本兼容关系失去单一真相源。

## Decision

QuotaPal 采用单一 GitHub 仓库、统一版本号和三阶段正式发布：

| 版本 | 稳定范围 |
|---|---|
| 1.0.0 | macOS 本地采集、SQLite、菜单栏、本地通知 |
| 2.0.0 | iOS + Mac 局域网配对、Bearer、Bonjour、Dashboard |
| 3.0.0 | CloudKit 跨网快照 + APNs Relay 事实事件 |

0.10.0 作为开源准备版本，只做仓库、构建、文档、许可证和 CI 整理，不新增产品功能。

补充约束：

- `main` 始终保持可构建、可测试；正式版本用 Git Tag 固化。
- iOS 和跨网源码可以提前存在于仓库，但不得在对应版本前宣传为稳定交付。
- 默认开源构建不得要求维护者的 Apple Team、CloudKit Container 或 APNs 密钥。
- 跨网能力必须通过独立模块和组合层注入，不能成为 Mac 本地能力的启动前提。
- 开源项目使用 Apache-2.0；第三方依赖许可单独列明。
- 产品名称和图标不因代码许可证自动授予第三方商标权。

## Consequences

### 正面

- 首次开源可以围绕清晰、可独立运行的 Mac 核心建立信任。
- 共享模型和协议仍在一个仓库中演进。
- 没有 Apple Developer 账号的贡献者也能运行测试和 unsigned build。

### 负面

- 仓库中可能存在“源码已完成但尚未稳定发布”的功能，需要清晰状态标记。
- 维护者需要同时维护产品版本、能力矩阵和发布检查清单。

### 风险

- 若仅按目录区分而不建立编译边界，CloudKit 仍可能意外进入默认构建。
- 若版本文档不同步，用户会把实验能力误解为正式能力。

## Alternatives Considered

### macOS、iOS、Relay 拆为三个仓库

- 优点：每个仓库表面更简单。
- 否决理由：共享模型、API 契约、版本兼容和安全边界容易分裂。

### 第一次开源即发布全部双端和跨网能力

- 优点：功能看起来完整。
- 否决理由：签名、云配置、Relay 运维和验证门槛过高，无法形成可信的首版验收线。

## References

- [开源与分版本调整方案](../product/open-source-release-plan.md)
- [版本规范](../operations/versioning.md)
- [发布检查清单](../process/release-checklist.md)
