# docs/operations/ — 运维视角

> 回答"怎么跑起来 / 出了问题怎么办"。

## 内容

| 文档 | 内容 |
|---|---|
| [local-dev.md](./local-dev.md) | 本地开发环境搭建 + Xcode 项目 + 跑模拟器 / 真机 |
| [../archive/legacy-daemon-integration.md](../archive/legacy-daemon-integration.md) | 历史第三方迁移参考（已废弃） |
| [troubleshooting.md](./troubleshooting.md) | 常见问题与排障 |
| [versioning.md](./versioning.md) | 单仓库版本与 Tag 规范 |

## 维护原则

- 步骤要**可执行**：每一步都给具体命令
- 问题诊断要给**决策树**：症状 → 可能原因 → 验证方法 → 修复
- 排障文档从 [AGENTS.md](../../AGENTS.md) 外迁过来

## 阅读顺序

新成员上手：
1. [local-dev.md](./local-dev.md) — 搭建环境
2. [troubleshooting.md](./troubleshooting.md) — 遇到问题查这里
3. [versioning.md](./versioning.md) — 准备发布时阅读
