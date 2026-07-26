# 0003. iOS 最低版本：17.0

**Status**: Accepted
**Date**: 2026-06-19
**Deciders**: 用户 + Mavis

## Context

需要选择 iOS app 的最低支持版本。决定会影响：

- 可用的 SwiftUI 特性
- 可用的 Swift 标准库 API
- 设备覆盖率
- 用户体验（低版本 iOS 的 SwiftUI bug）

## Decision

**iOS 最低版本：17.0**

理由：用 `@Observable` macro（iOS 17+ 引入）大幅简化 ViewModel 代码。

## Consequences

### 正面

- **`@Observable` macro**：免去 `ObservableObject` + `@Published` 的样板代码
- **NavigationStack**：替代 deprecated 的 `NavigationView`
- **Swift Charts 增强**：更多交互能力
- **`.scrollPosition` / `.containerRelativeFrame` 等**：简化布局代码
- **实测环境匹配**：用户本地 Xcode 26.5 + iOS 26.5 simulator，原生支持

### 负面

- **设备覆盖率降低**：iOS 17 发布于 2023-09，截至 2026-06 大部分活跃设备已升级，但仍有少量旧设备不支持
- **无法服务 iOS 16 用户**：约 5-10% 用户可能用不了（估算）

### 风险

- 几乎没有。@Observable / NavigationStack 都是 Apple 官方长期支持的 API

## Alternatives Considered

### 备选：iOS 16.0

- **优点**：覆盖更多设备（约 +5-10%）
- **缺点**：
  - 必须用 `ObservableObject` + `@Published`，代码冗长
  - `NavigationStack` 不能用，要用 deprecated 的 `NavigationView`
  - 部分 Swift Charts API 受限
- **否决理由**：代码复杂度换 5-10% 用户覆盖率，对自用项目不值

### 备选：iOS 18.0

- **优点**：能用最新 SwiftUI 特性
- **缺点**：
  - 设备覆盖率更低（2024-09 发布，截至 2026-06 不到 2 年）
  - Apple Silicon Mac 模拟器只装了 iOS 26.5，开发不友好
- **否决理由**：过度前沿，自用项目不需要

## References

- [docs/operations/local-dev.md](../operations/local-dev.md) §3 环境与工具
- Apple `@Observable` 文档：https://developer.apple.com/documentation/observation/observable()
- 用户本地环境实测：macOS 26.5.1 / Xcode 26.5 / Swift 6.3.2 / iOS 26.5 simulator