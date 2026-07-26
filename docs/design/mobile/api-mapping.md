# 视图 ↔ QuotaPal Local API 映射

> iOS 端每个 view 调用哪些 QuotaPal Local API endpoint，对应 [screens.md](./screens.md) 的设计。

## Login → 无

- 不调任何 endpoint
- 用户输完 → 点击登录 → 才调 `providers()` 测试连接

## Dashboard → 4 个 endpoint

| Tab | Endpoint | Method | Query |
|---|---|---|---|
| Anthropic | `/api/current` | GET | `?provider=anthropic` |
| Codex | `/api/codex/usage` | GET | — |
| MiniMax | `/api/minimax/current` | GET | — |
| Cursor | `/api/current` | GET | `?provider=cursor` |

**额外**：
- `/api/providers/status` — 启动时探测哪些 provider 已启用
- `/api/capabilities` — 读取 QuotaPalMac 版本与能力（可选）

**轮询频率**：
- 进 app：立即拉一次
- 前台：每 60s 拉一次当前 tab
- 后台 → 前台：拉一次
- 手动下拉刷新：立即拉

## ProviderDetail → 1 个 endpoint（v1.0）

| Endpoint | Method | Query |
|---|---|---|
| `/api/history` | GET | `?provider=codex&range=6h` |

**参数**：
- `provider`：从 Dashboard 传入
- `range`：用户在 tab 切换（1h / 6h / 24h / 7d / 30d）

**Insights 数据**（v1.0 可选）：
- `/api/insights?provider=xxx` （如果需要）

## Settings → 仅展示（v1.0）

不调任何 endpoint（v1.0 只展示本地信息）。

| 信息 | 来源 |
|---|---|
| Mac 地址 | 本地 UserDefaults |
| QuotaPalMac 版本 | `/api/capabilities` |
| Provider 列表 | `/api/providers/status` |
| 退出登录 | 本地操作 |

## 完整 endpoint → Swift 方法映射

| QuotaPal Local API endpoint | Swift 方法（`QuotaPalAPIClient`） | 返回类型 |
|---|---|---|
| `/api/providers/status` | `providers()` | `[ProviderStatus]` |
| `/api/current?provider=x` | `currentQuota(provider:)` | `[Quota]` |
| `/api/codex/usage` | `codexUsage()` | `CodexSnapshot` |
| `/api/minimax/current` | `minimaxCurrent()` | `MiniMaxSnapshot` |
| `/api/capabilities` | `capabilities()` | `CapabilitiesResponse` |
| `/api/history?provider=x&range=y` | `history(provider:range:)` | `HistoryResponse` |
| `/api/codex/accounts/usage` | `codexAccountsUsage()`（v1.0） | `[CodexSnapshot]` |
| `/api/minimax/accounts/usage` | `minimaxAccountsUsage()`（v1.0） | `[MiniMaxSnapshot]` |
| `/api/insights?provider=x` | `insights(provider:)`（v1.0） | `InsightsResponse` |
| `/api/cycles?provider=x` | `cycles(provider:)`（v1.0） | `CyclesResponse` |

完整 endpoint 列表见 [../../architecture/provider-features.md §附录](../../architecture/provider-features.md#附录-api-endpoint-列表)。

## References

- [screens.md](./screens.md) — 屏幕规格
- [components.md](./components.md) — 组件库
- [../../architecture/networking.md](../../architecture/networking.md) — QuotaPalAPIClient 实现
- [../../architecture/data-model.md](../../architecture/data-model.md) — 数据模型 + API 契约
