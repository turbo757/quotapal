# 0008. 本地优先的通知方案（取代 0005「不做通知」）

**Status**: Accepted
**Date**: 2026-06-21
**Deciders**: 用户 + Mavis
**Supersedes**: [0005](./0005-no-notifications.md)

## Context

[0005](./0005-no-notifications.md) 当时决定「iOS 端不做通知」，否决理由有三：① 工作量 +1 周；② 前台轮询触发通知耗电；③ 自建 APNs 服务器与「无服务器」架构冲突；并以「legacy-collector email 通知兜底」作为退路。

两个前提此后发生变化：

1. **架构转向自研 macOS 原生 app**（[0007](./0007-macos-native-app.md)），legacy-collector 退场——「legacy-collector email 兜底」这条退路随之消失，用户失去任何告警手段。
2. **发现「先预测后预埋」式本地通知不需要服务端**：与其等额度真到阈值再推（事件驱动，需设备醒着 = 需 push），不如让 Mac 端用 reset 时间 / burn rate 算出「预计 X 点到阈值」，iOS 用 `UNCalendarNotificationTrigger` 把通知**提前定时**在 X 点——App 关着到点也会响。0005 否决理由②③ 因此不再成立。

详细技术论证见[归档架构调研 §6](../archive/legacy-architecture-research.md#6-通知体系)。

## Decision

**v1 做通知，且全部走纯本地，不引入服务端**：

- **Mac 本地通知**（`UNUserNotificationCenter`）—— P0
- **iOS 定时本地通知**（先预测后预埋 + 三补丁）—— P1
- **服务端 APNs push proxy**（给阈值通知补「精确 + 随地可达」）—— P2，届时一并引入服务端（见[归档架构调研 §1.1](../archive/legacy-architecture-research.md#11-pro-形态预埋重要)）

通知精度按类型分级：

| 通知类型 | v1 精度 |
|---|---|
| Cycle 重置 / 即将重置（reset 时间 API 直接给） | **精确** |
| 阈值预警（burn rate 预测） | **best-effort**（可能误报/漏报，靠三补丁压低） |

三补丁（压低误报/漏报，均不需服务端）：① App 前台/刷新时按最新 burn rate 重排；② BGAppRefresh 偶发唤醒时若能连到 Mac 则重排（仅同局域网有效）；③ 保守预测（宁可早报不晚报）。

## Consequences

### 正面

- 用户重新获得告警能力（0007 后 email 兜底已消失，否则用户裸奔）
- **零服务端**：v1 不违背「无服务器」架构方向，APNs 服务端推迟到 P2 才出现
- 重置类通知精确可靠，覆盖最高频的「窗口重置了，可以继续用」场景

### 负面

- 阈值类通知 v1 是预测式 best-effort，不保证精确——出门在外 + 长期不开 app 时可能不准
- 工作量回到 0005 当初省下的量级（`UNUserNotificationCenter` 集成 + 通知权限 + 预测/预埋/重排逻辑）

### 风险

- 预测不准导致误报，可能引起通知疲劳 → 用保守预测 + 用户可配置阈值/开关缓解
- BGAppRefresh 时机由系统决定且仅同网有效 → 仅作兜底，不作为主路径承诺

## Alternatives Considered

### 备选：维持 0005「完全不做通知」
- 优点：最省工作量
- 缺点：0007 后已无任何兜底，用户彻底无告警
- 否决理由：前提变化，0005 的兜底假设失效

### 备选：v1 直接上服务端 APNs
- 优点：精确 + 随地可达
- 缺点：v1 即引入服务端，违背架构方向；需 Apple Developer + APNs key + relay 运维
- 否决理由：服务端优先级定为 P2；本地方案已覆盖大部分场景

### 备选：iOS 前台轮询触发通知（0005 当初设想的形态）
- 缺点：耗电、后台不可靠、漏报严重
- 否决理由：被「先预测后预埋」方案取代——后者后台关 app 也能响

## References

- [归档架构调研 §6 通知体系](../archive/legacy-architecture-research.md#6-通知体系)：完整技术论证（先预测后预埋、纯本地三补丁、v1/P2 分阶段）
- [0005](./0005-no-notifications.md)：被本决策取代
- [0007](./0007-macos-native-app.md)：自研 macOS app，导致 email 兜底消失的上游决策
