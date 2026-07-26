# docs/incidents/ — 事故复盘

> 故障 / bug / 异常状态的复盘记录。

## 索引（时间倒序）

| 日期 | 标题 | 严重度 | 状态 |
|---|---|---|---|
| [2026-06-19](./2026-06-19-anthropic-token-and-binary-overwrite.md) | Anthropic 配额停止刷新（OAuth token 过期 + legacy-collector self-upgrade 覆盖 patch） | 🔴 高 | ✅ 已修复 |
| [2026-06-19](./2026-06-19-legacy-collector-anthropic-unmarshal-bug.md) | legacy-collector Anthropic /usage 响应 unmarshal 失败 | 🔴 高 | ✅ 已修复 |

## 复盘模板

```markdown
# YYYY-MM-DD. 标题

**日期**：YYYY-MM-DD
**严重度**：🔴 高 / 🟡 中 / 🟢 低
**状态**：🚧 进行中 / ✅ 已修复 / ⚠️ 已知未修
**影响范围**：xxx

## 症状

描述用户看到什么。

## 诊断过程

逐步排查 + 命令 + 输出。

## 根因

为什么会发生。

## 修复

具体怎么改的（含代码 diff / 文件路径）。

## 教训

下次如何避免 / 提早发现。

## References

相关 issue / 文档 / 链接。
```

## 什么时候写事故复盘

满足以下任一条件：

- ✅ 影响了用户（功能不可用 / 数据错误）
- ✅ 花了超过 30 分钟才诊断清楚
- ✅ 根因不直观（不能从代码直接看出）
- ✅ 修复涉及代码 / 配置 / 文档 改动

## 什么时候不写

- 5 分钟内修的小 bug → 写到 CHANGELOG 即可
- 单纯的 typo / 文档错误 → 改完即忘
- 一次性环境问题（网络抖动等）