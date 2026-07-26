# 0004. 不做 Mac 菜单栏 app

**Status**: Superseded by [0007](./0007-macos-native-app.md)
**Date**: 2026-06-19
**Superseded**: 2026-06-21
**Deciders**: 用户 + Mavis

> ⚠️ **本决策已被 [0007](./0007-macos-native-app.md) 取代**。当时（2026-06-19）判断「Mac 端直接用 legacy-collector 自带 dashboard 即可」；后续产品方向转为「自研 macOS 原生 app 取代 legacy-collector、并以本机 clean-room 采集作为 iOS 数据源」，菜单栏 app 由「不做」改为「优先做」。原决策保留存档以记录决策轨迹。

## Context

legacy-collector 本身有 macOS 菜单栏 companion（Beta，详见[归档功能调研](../archive/legacy-provider-feature-research.md) §模块 3）。是否需要另外开发一个独立的 SwiftUI Mac 菜单栏 app，作为 iOS app 的配套？

## Decision

**不做独立 Mac 菜单栏 SwiftUI app**。

Mac 端直接用 legacy-collector 自带的 web dashboard（`http://localhost:9211`）。

## Consequences

### 正面

- **省 1-2 周工作量**：不需要写 macOS target / 菜单栏集成 / popover UI
- **避免重复造轮子**：legacy-collector 菜单栏 Beta 版已经实现"圆形配额仪表 + sparkline + 详细分解"所有功能
- **单一事实来源**：Mac 和 iPhone 看的是同一个 legacy-collector dashboard，不会数据不一致
- **代码量更少**：跨平台 SwiftUI 代码组织更简单（不用考虑 macOS 特定 API）

### 负面

- **Mac 端 UI 不够 native**：web dashboard 是 Material Design 3 风格，不是 macOS native
- **iOS app 和 Mac dashboard 视觉割裂**：风格不一致
- **菜单栏功能受限**：legacy-collector Beta 版菜单栏功能可能不如独立 app 灵活

### 风险

- legacy-collector 菜单栏 Beta 版可能后续不再维护 → 需要重新评估
- legacy-collector web dashboard 改版可能影响体验 → 需要同步关注

## Alternatives Considered

### 备选：跨平台 SwiftUI app（iOS + macOS 双 target）

- **优点**：UI 风格统一、复用代码
- **缺点**：
  - 跨平台 SwiftUI 仍需处理差异（菜单栏、Touch Bar、桌面交互）
  - 工作量 1-2 周
  - legacy-collector 菜单栏功能更完整，无需替代
- **否决理由**：纯增量价值不大

### 备选：完全替换 legacy-collector 菜单栏

- **优点**：UI 完全自己控制
- **缺点**：
  - legacy-collector 菜单栏已经很完整，重写无意义
  - 与 legacy-collector 抢夺功能，方向冲突
- **否决理由**：方向冲突，且 legacy-collector 自带功能已够用

## References

- legacy-collector 菜单栏功能：详见[归档功能调研](../archive/legacy-provider-feature-research.md) §模块 3
- 用户场景：Mac 是开发主力机，一直开着，打开浏览器看 dashboard 无成本
