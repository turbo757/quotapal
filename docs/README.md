# docs/ — QuotaPal 文档目录

> 所有项目文档的根目录。

## 文档地图

按 **视角 + 端** 分目录组织：

| 子目录 | 视角 | 包含 |
|---|---|---|
| [product/](./product/) | **业务** | 项目概述 / **开源与分版本方案** / 产品路线 / 关键决策摘要 / 不做清单 |
| [architecture/](./architecture/) | **工程** | 整体架构 / **跨平台技术方案（Mac+LAN+Cloud）** / Provider / API / 数据 / 安全 |
| [operations/](./operations/) | **运维** | 本地开发 / 构建 / 排障 |
| [process/](./process/) | **协作** | agent 协作规约 / review / release |
| [decisions/](./decisions/) | **决策** | ADR（架构决策记录） |
| [design/](./design/) | **设计** | 端无关令牌 / 移动端规范 |
| [incidents/](./incidents/) | **事故** | 故障复盘 |
| [archive/](./archive/) | **归档** | 已废弃文档（**勿作为开发依据**） |

## 权威性排序

如果两个文档冲突，按这个顺序认：

1. [decisions/](./decisions/) — ADR 是最权威的决策记录
2. [architecture/](./architecture/) — 工程事实
3. [product/](./product/) — 业务事实
4. [operations/](./operations/) — 操作流程
5. [design/](./design/) — 设计事实
6. [process/](./process/) — 协作流程
7. 其他（task-state / CHANGELOG）

## 阅读路径

**人类新成员**：
- [README.md](../README.md) → [docs/product/overview.md](./product/overview.md) → [docs/architecture/overview.md](./architecture/overview.md)

**Agent**：
- [AGENTS.md](../AGENTS.md) → [task-state.md](../task-state.md) → [docs/decisions/](./decisions/) → 按需深入

**新功能开发**：
- [AGENTS.md](../AGENTS.md) → [docs/architecture/provider-features.md](./architecture/provider-features.md) → 写 ADR（如架构变更）→ 实现

## 文档维护规约

- **新增功能前**：先更新 [architecture/provider-features.md](./architecture/provider-features.md) 登记 + 同步 AGENTS.md
- **架构变更前**：必须先写 ADR，再改代码
- **事故复盘**：写 `incidents/YYYY-MM-DD-xxx.md`
- **归档**：废弃文档移到 `archive/` 并加 `⚠️ 已废弃` 警告
- **文档目录调整**：新增子目录时更新本 README + AGENTS.md
