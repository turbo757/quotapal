# 版本规范

QuotaPal 使用单仓库、统一 SemVer 和 `vX.Y.Z` Git Tag。

## 版本语义

- `0.x`：正式开源发布前的准备和兼容整理。
- `1.0.0`：macOS 本地稳定版。
- `2.0.0`：iOS 局域网双端稳定版。
- `3.0.0`：CloudKit/APNs 跨网版。
- patch：不改变产品边界的兼容修复。

## 版本源

以下位置必须一致：

| 位置 | 字段 |
|---|---|
| iOS 工程 | `MARKETING_VERSION` |
| macOS 工程 | `MARKETING_VERSION` |
| LocalServer | 从 macOS Bundle 注入的版本 |
| CHANGELOG | 对应版本段 |

`CURRENT_PROJECT_VERSION` 是独立递增的构建号。

## 发布步骤

1. 确认版本范围与 ADR 一致。
2. 同步双端 `MARKETING_VERSION` 和 build number。
3. 将 CHANGELOG 的完成项切入对应版本。
4. 更新 roadmap、task-state 和发布检查清单。
5. 运行仓库卫生检查、包测试和双端 unsigned build。
6. 对正式 App 产物执行签名、公证或 TestFlight 验收。
7. 合并到 `main` 后创建 annotated tag：`vX.Y.Z`。
8. 从该 tag 生成 GitHub Release。

## 当前版本

**0.10.0（2026-07-24）**：开源准备版。完成许可证、公开构建配置、贡献与安全文档、GitHub 模板、CI 和三阶段版本边界。
