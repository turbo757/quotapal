# 0015. 1.0 源码与运行时仅包含 macOS 本地能力

**Status**：Accepted
**Date**：2026-07-25
**Deciders**：QuotaPal maintainer
**Related**：[0013](./0013-open-source-release-train.md)、[0014](./0014-quotapal-owned-api-naming.md)

## Context

ADR-0013 已把稳定版本划分为 1.0 macOS 本地、2.0 iOS/LAN、3.0 CloudKit/APNs，
但 0.10.0 开源准备分支仍把 iOS target、配对、Bearer、Bonjour 和 LocalServer
保留在同一源码树中，QuotaPalMac 启动时也会默认启动 LAN 服务。

如果直接把该状态标记为 1.0，用户虽然拿不到正式 iOS 安装包，Mac App 仍会监听局域网
端口并显示配对入口，源码归档也会包含尚未进入稳定范围的 iOS 功能。这与“1.0 是纯
macOS 本地版”的产品承诺不一致。

## Decision

1. `1.0.0` 的发布分支、源码归档和 macOS 运行时只包含本地能力：
   - Provider 本机采集；
   - SQLite/WAL；
   - 菜单栏与可选 Dock 入口；
   - Claude statusline bridge；
   - Mac 本地通知。
2. 1.0 移除 iOS target、配对、Bearer、Bonjour、QuotaPal Local API server 和
   FlyingFox 依赖；Mac App 不监听 LAN 端口，也不展示设备配对入口。
3. 0.10.0 完整双端代码保存在 `codex/v2-ios-lan-preview` 分支，作为 2.0 开发基线。
4. 2.0 开发时以独立 `QuotaPalLAN` 模块恢复并整理双端能力，不把 LAN 代码重新混入
   1.0 的本地核心。
5. 产品文档可以说明 iOS/LAN 是后续 2.0 计划，但 1.0 README、CI 和构建入口不得把
   它描述成当前可用或 Preview 功能。

## Consequences

### 正面

- 1.0 的产品承诺、源码内容和运行时行为一致。
- Mac 用户不会在未使用跨设备功能时暴露本地 HTTP 监听端口。
- 首次开源构建只需理解一个 App target，依赖和 CI 更简单。
- 2.0 可以围绕明确的 LAN 模块边界演进，而不是继续扩大共享包。

### 负面

- 2.0 需要从保留分支恢复并重新整合 iOS/LAN 代码。
- 1.0 与 2.0 分支并行期间，macOS 核心修复需要主动同步。
- 删除现有配对迁移后，旧开发数据库中可能保留未使用的 `paired_device` 表；1.0
  不读取该表，也不主动删除用户数据。

### 风险

- 删除 LAN 代码时可能误删 macOS 本地共用模型；必须通过包测试和 macOS workspace
  unsigned build验证。
- 2.0 若直接整体合并旧分支，可能重新引入 0.10.0 文档和版本口径；应按模块选择性恢复。

## Alternatives Considered

### 只是不发布 iOS 安装包

- 优点：改动最小。
- 缺点：Mac 运行时仍启动 LAN 服务，源码归档仍包含 iOS 功能。
- 结论：不采用。

### 保留源码，通过运行时开关隐藏 LAN

- 优点：后续恢复容易。
- 缺点：1.0 源码和依赖仍包含未发布能力，开关也增加测试组合。
- 结论：不采用。

## References

- [开源与分版本调整方案](../product/open-source-release-plan.md)
- [产品路线图](../product/roadmap.md)
- [整体架构](../architecture/overview.md)
