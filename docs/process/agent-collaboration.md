# 协作规约

## 原则

- `main` 保持可构建、可测试。
- 先说明问题和版本范围，再实现。
- 架构、平台、依赖和安全模型变更先写 ADR。
- 用户数据、凭据和未公开漏洞不进入 Issue、PR、日志或 fixture。
- 不覆盖工作区中与当前任务无关的修改。

## 版本范围

每个变更必须标明：

- 1.0 macOS 本地；
- 2.0 iOS LAN；
- 3.0 跨网；
- 或仓库/文档。

不得把后续版本实验代码宣传为当前稳定能力。

## 代码位置

- 共享模型、映射、规则和 UI：`QuotaPalKit/`。
- macOS SQLite：`QuotaPalStore/`。
- iOS 壳：`ios/QuotaPal/`。
- macOS 壳：`macos/QuotaPalMac/`。
- 可重复工具：`scripts/`。

## 变更交付

1. 阅读 AGENTS、task-state、相关 ADR。
2. 检查工作区和功能边界。
3. 小步实现并补测试。
4. 运行仓库卫生检查和相关构建。
5. 同步 CHANGELOG、roadmap、task-state。
6. 精确暂存当前功能文件，不使用 `git add .`。
7. PR 按模板说明验证和安全边界。

## Review

Review 优先检查：

- Provider 凭据是否越界；
- 单 Provider 失败是否会拖垮全局；
- SQLite/HTTP/Cloud 真相源是否混淆；
- Local/LAN/Cloud 版本边界是否被破坏；
- 文档是否把 Preview 误报为 Stable；
- 是否包含个人签名或本地环境配置。

## References

- [CONTRIBUTING.md](../../CONTRIBUTING.md)
- [SECURITY.md](../../SECURITY.md)
- [发布检查清单](./release-checklist.md)
- [ADR-0013](../decisions/0013-open-source-release-train.md)
