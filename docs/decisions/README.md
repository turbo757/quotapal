# docs/decisions/ — 架构决策记录（ADR）

> **ADR**（Architecture Decision Records）记录项目的关键架构决策，包含：背景、决策、后果、备选。

## 为什么需要 ADR

- **避免重提**：已经否决的方案，下次有人提"要不我们 X" 时直接引用 ADR
- **上下文**：新人接手时知道"为什么这样选"，而不是只看代码猜
- **可追溯**：决策有据可查，出问题能定位"是当时哪里没考虑到"

## 编号规则

- 4 位零填充数字：`NNNN-short-title.md`
- 例：`0001-ios-as-legacy-client.md`
- 一旦发出**永不删除**：被否决的保留为 `Status: Rejected`，被替代的改为 `Status: Superseded by NNNN`

## 状态机

```
Proposed → Accepted → (Deprecated | Superseded by NNNN)
   │
   └→ Rejected
```

## ADR 模板

```markdown
# NNNN. 决策标题

**Status**：Proposed / Accepted / Rejected / Deprecated / Superseded by [NNNN]
**Date**：YYYY-MM-DD
**Deciders**：列出谁参与决策

## Context

描述当时的背景、约束、驱动因素。

## Decision

一句话总结 + 具体内容。

## Consequences

### 正面
- ...

### 负面
- ...

### 风险
- ...

## Alternatives Considered

### 方案 A：xxx
- 优点：...
- 缺点：...
- 否决理由：...

### 方案 B：xxx
- ...

## References

相关文档、讨论、链接。
```

## 索引

| 编号 | 标题 | 状态 | 日期 |
|---|---|---|---|
| [0001](./0001-ios-as-legacy-client.md) | iOS app = legacy-collector 客户端（不直接调厂商 API） | ⤴️ Superseded by [0011](./0011-macos-as-legacy-compatible-source.md) | 2026-06-19 |
| [0002](./0002-quotapal-naming.md) | 项目命名：QuotaPal | ✅ Accepted | 2026-06-19 |
| [0003](./0003-ios17-min-target.md) | iOS 最低版本：17.0 | ✅ Accepted | 2026-06-19 |
| [0004](./0004-no-mac-menubar-app.md) | 不做 Mac 菜单栏 app | ⤴️ Superseded by [0007](./0007-macos-native-app.md) | 2026-06-19 |
| [0005](./0005-no-notifications.md) | iOS 端不做通知 | ⤴️ Superseded by [0008](./0008-local-first-notifications.md) | 2026-06-19 |
| [0006](./0006-kimi-integration.md) | legacy-collector 集成 Kimi（Moonshot AI） | ✅ Accepted | 2026-06-20 |
| [0007](./0007-macos-native-app.md) | 自研 macOS 原生 app（菜单栏 + 本地采集）取代 legacy-collector | ✅ Accepted | 2026-06-21 |
| [0008](./0008-local-first-notifications.md) | 本地优先的通知方案（取代 0005） | ✅ Accepted | 2026-06-21 |
| [0009](./0009-claude-statusline-bridge.md) | qp 自有 Claude Code statusline 桥接采集 | ✅ Accepted | 2026-06-21 |
| [0011](./0011-macos-as-legacy-compatible-source.md) | QuotaPalMac 自托管 legacy-collector 兼容 API | ✅ Accepted | 2026-06-22 |
| [0012](./0012-cloudkit-private-sync-and-apns-relay.md) | CloudKit 私有库同步 + APNs Relay | ✅ Accepted | 2026-07-24 |
| [0013](./0013-open-source-release-train.md) | 单仓库开源与三阶段发布列车 | ✅ Accepted | 2026-07-24 |
| [0014](./0014-quotapal-owned-api-naming.md) | QuotaPal 自有 API 命名 | ✅ Accepted | 2026-07-24 |
| [0015](./0015-macos-only-1-0-release-boundary.md) | 1.0 源码与运行时仅包含 macOS 本地能力 | ✅ Accepted | 2026-07-25 |

## 什么时候必须写 ADR

- 架构变更（如改技术栈、引入新框架）
- 平台 / 范围变更（如加 iPad / Mac Catalyst）
- 关键依赖变更（如换 legacy-collector 后端）
- 安全模型变更（如改鉴权方式）
- 明确否决某方案（如"我们不做 X"）

## 什么时候不用写 ADR

- 局部代码重构
- 文档格式调整
- 不影响架构的 bug 修复
- 命名规范调整

**判断原则**：3 个月后回来看这个变更，能不能从代码直接看出来决策原因？能看出来就不用写，看不出来就要写。
