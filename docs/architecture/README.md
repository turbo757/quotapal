# docs/architecture/ — 工程视角

> 回答"怎么实现"。**不涉及**业务层面（见 [product/](../product/)）。

## 内容

| 文档 | 内容 |
|---|---|
| [overview.md](./overview.md) | 1.0 macOS 本地架构 |
| [cross-platform-plan.md](./cross-platform-plan.md) | 2.0/3.0 未来编译与版本边界 |
| [data-model.md](./data-model.md) | Swift Models 与本地数据契约 |
| [networking.md](./networking.md) | 2.0 网络设计草案 |
| [security.md](./security.md) | 当前本地凭据与未来跨端安全边界 |
| [provider-features.md](./provider-features.md) | 当前 Provider、端点与分版本能力 |

## 维护原则

- 描述**已实现 / 已决定**的技术事实
- 待讨论的技术方案放在 [decisions/](../decisions/) 写 ADR
- 单一权威：同一件事只能在一个文档里详细描述，其他文档引用而非重述

## 关键文档优先级

阅读顺序：
1. [overview.md](./overview.md) — 总览
2. [cross-platform-plan.md](./cross-platform-plan.md) — 知道版本与模块边界
3. [data-model.md](./data-model.md) — 知道数据怎么表达
4. [networking.md](./networking.md) — 知道数据怎么取
5. [security.md](./security.md) — 知道安全边界
