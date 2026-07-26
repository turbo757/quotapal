# docs/archive/ — 已废弃归档

> ⚠️ **警告：此目录下的文档已废弃，**勿作为开发依据**。仅供考古 / 了解历史决策用。**

## 归档规则

满足以下任一条件的文档会被移到此处：

- 内容已被新文档替代
- 方案已废弃 / 不再使用
- 仅用于理解历史背景

归档流程：
1. 移动文档到 `archive/`
2. 在文档顶部加 `⚠️ 已废弃 / Deprecated at YYYY-MM-DD` 警告
3. 更新本 README 索引
4. 保留原文件结构，不删除

## 索引

| 文件 | 废弃原因 | 替代文档 |
|---|---|---|
| [legacy-provider-feature-research.md](./legacy-provider-feature-research.md) | 早期第三方功能清单与 iOS MVP 映射 | [Provider 与产品能力清单](../architecture/provider-features.md) |
| [legacy-architecture-research.md](./legacy-architecture-research.md) | 早期第三方架构调研 | [整体架构](../architecture/overview.md) |
| [legacy-daemon-integration.md](./legacy-daemon-integration.md) | 已退役的第三方 daemon 接入说明 | [本地开发](../operations/local-dev.md) |

## References

- [docs/README.md](../README.md) — 当前文档框架
- [docs/decisions/README.md](../decisions/README.md) — 决策记录
