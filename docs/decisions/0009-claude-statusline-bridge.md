# 0009. qp 自有 Claude Code statusline 桥接采集 Anthropic 配额

**Status**: Accepted
**Date**: 2026-06-21
**Deciders**: 用户 + Mavis

## Context

增量 1（基础数据层）落地后，运行时发现 **Anthropic `/api/oauth/usage` 端点在持续轮询下必然 429**：

- 该端点约 5 请求/token 即触发 429，按 access-token 计、随窗口重置（详见[归档架构调研 §2.3](../archive/legacy-architecture-research.md#23-轮询失败--退避策略)）
- Claude.app / `claude` CLI 与 qp agent 共用同一 OAuth token，叠加耗尽配额
- 后台 agent 持续按固定间隔轮询，加重限流并产生大量无效请求

实测：`provider_state.anthropic` 连续失败 102 次、全部 429、从未成功。Codex 不受影响（不限流）。

legacy-collector 在同一机器上与 Claude 共存却不 429，机制为 **statusline 桥接**：向 Claude Code 的 `settings.json` 注入一段片段，捕获 CC 每次渲染状态栏时输出的 JSON（含 `rate_limits`）到本地文件；agent 主要读该文件，仅低频回退 API。这是 Anthropic 本地配额的唯一 zero-429 手段。

## Decision

**qp 采用 statusline 桥接作为 Anthropic 采集主数据源，但以 qp 自有、可控的方式实现，替代 legacy-collector。**

1. **qp 自有路径**：桥接写 `~/.quotapal/data/anthropic-statusline.json`，不依赖 legacy-collector 的 `~/.legacy-collector/data/`。
2. **注入用户手动触发、可回退**：macOS Dashboard 提供桥接状态行与启用/停用按钮；改 `~/.claude/settings.json` 前自动备份至 `settings.json.quotapal-backup`，保留其他键，幂等、原子写。检测到 legacy-collector 片段时按钮为「替换为 qp」。
3. **statusline 优先采集**：`ClaudeUsageCollector` 先读 qp 文件（新鲜 <5min 且数据合法），命中则零 API 调用；陈旧/缺失才回退 OAuth usage API。
4. **失败指数退避**：`QuotaAgent` 连续失败时退避（interval·2^n，封顶 30min），避免对限流端点持续无效重试。默认轮询间隔 60s→120s。

**不采用** legacy-collector 的 token-refresh-bypass（429 时刷新 token 换新限流窗口）——复杂且会消耗 CC 一次性 refresh token，推迟到桌面端场景确有需要时再评估。

## Consequences

### 正面

- `claude` CLI 使用场景下 Anthropic 采集 **zero-429**（实测 `consecutive_failures` 归零、样本来自 statusline）
- qp 完全自包含，不依赖 legacy-collector 存在
- 注入可逆、有备份，对用户配置侵入可控

### 负面

- **引入修改用户 `~/.claude/settings.json` 的行为**——这是有副作用的操作，需长期维护其安全性（备份/幂等/原子写）
- statusline 仅在用 `claude` CLI 时新鲜；**纯 Claude.app 桌面端重度使用期间**文件陈旧 → 回退 API → 仍可能 429（此时退避生效、按 `isStale` 标灰，不堆错误）
- 桥接替换会使 legacy-collector 的数据捕获停止（替代 legacy-collector 的预期结果）

### 风险

- CC 的 statusline JSON 形状（`rate_limits.{five_hour,seven_day}`）若未来变更，需跟进解析；已加合法性闸门，异常数据触发 API 回退而非崩溃

## Alternatives Considered

### 备选：仅拉长间隔 + 退避，不做 statusline
- 缺点：治标不治本，桌面端 + CLI 共用 token 下仍会周期性 429
- 否决理由：无法达成 zero-429

### 备选：token-refresh-bypass（legacy-collector 完整方案）
- 优点：桌面端场景也能避 429
- 缺点：消耗 CC 一次性 refresh token、复杂、需 `IsClaudeCodeRunning` 检测配合
- 否决理由：复杂度高，本增量推迟；先用 statusline 覆盖 CLI 场景

### 备选：直接读 legacy-collector 已注入的文件
- 优点：零注入、零风险
- 缺点：依赖 legacy-collector 存在，违背「替代 legacy-collector」目标
- 否决理由：用户明确要求 qp 自包含

## References

- [归档架构调研 §2.2 / §2.3](../archive/legacy-architecture-research.md#22-claude-code-凭证冲突避免)：CC 凭证冲突与退避策略调研
- 实现：`QuotaPalKit/Sources/QuotaPalKit/Bridge/ClaudeBridgeManager.swift`、`AnthropicStatusline.swift`
- [0007](./0007-macos-native-app.md)：自研 macOS app（本桥接是其本地采集的一环）
