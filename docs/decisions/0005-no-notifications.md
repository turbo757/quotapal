# 0005. iOS 端不做通知

**Status**: Superseded by [0008](./0008-local-first-notifications.md)
**Date**: 2026-06-19
**Superseded**: 2026-06-21
**Deciders**: 用户 + Mavis

> ⚠️ **本决策已被 [0008](./0008-local-first-notifications.md) 取代**。当时（2026-06-19）判断「iOS 不做通知、靠 legacy-collector email 兜底」；随产品方向转为自研 macOS 原生 app（[0007](./0007-macos-native-app.md)），通知改为「v1 做纯本地通知（Mac 本地 + iOS 定时本地，零服务端），服务端 APNs 留 P2」。关键转折是发现「先预测后预埋」式本地通知不需要服务端即可覆盖大部分场景，且 legacy-collector email 兜底随 legacy-collector 退场而消失。原决策保留存档以记录决策轨迹。

## Context

legacy-collector 有完整的通知系统（email + web push + 阈值告警 + reset 通知，详见[归档功能调研](../archive/legacy-provider-feature-research.md) §模块 8）。

iOS app 是否需要：

1. **iOS 本地通知**（基于 legacy-collector 数据触发阈值告警）
2. **集成 legacy-collector web push**（legacy-collector 推 push 到 iOS app）

## Decision

**iOS app 不做通知**（v1.0 不做，v2.0+ 看用户反馈决定）。

iOS app 仅展示数据，不主动推送任何通知。

## Consequences

### 正面

- **省 1 周工作量**：不需要：
  - 集成 `UNUserNotificationCenter`
  - 实现本地通知触发逻辑
  - 申请通知权限
  - 处理 push token 注册（如果接 legacy-collector push）
- **避免通知疲劳**：用户明确表示不要
- **代码更简洁**：不需要写通知相关逻辑
- **iOS app 隐私友好**：不请求通知权限

### 负面

- **用户必须主动打开 app**：不能被动接收告警
- **错过 80% 阈值提醒**：如果 quota 接近上限，iOS app 不会主动通知
- **依赖 legacy-collector email 通知**：Mac 端仍可通过 legacy-collector email 配置收告警

### 风险

- 用户可能忘记检查 → 配额用完影响工作流
- 但 legacy-collector email 通知仍能补位

## Alternatives Considered

### 备选：iOS 本地通知

- **优点**：用户能被动接收告警
- **缺点**：
  - 工作量 +1 周
  - 需要 UNUserNotificationCenter 集成
  - 前台轮询触发通知会耗电
  - 用户明确表示不要
- **否决理由**：用户明确否决

### 备选：集成 legacy-collector web push

- **优点**：legacy-collector 已经实现 push 协议（VAPID + Web Push）
- **缺点**：
  - legacy-collector web push 设计给浏览器，不直接对接 iOS native
  - 需要中间层（Web Push → APNs）= 新组件
  - 实现复杂
- **否决理由**：复杂度不匹配价值

### 备选：APNs 直接推（自建服务器）

- **优点**：标准 iOS 推送方案
- **缺点**：
  - 需要 server（vapor / flask / cloudflare worker）
  - 需要 Apple Developer 账号 + APNs 证书
  - 与"无服务器"架构冲突
- **否决理由**：架构方向冲突

## References

- legacy-collector 通知系统：详见[归档功能调研](../archive/legacy-provider-feature-research.md) §模块 8
- 用户偏好：自用项目，PM 视角，关注 MVP 闭环而非功能堆叠
- legacy-collector email 通知：仍可作为兜底（Mac 端配置 SMTP）
