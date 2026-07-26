# 0006. legacy-collector 集成 Kimi（Moonshot AI）

**Status**: Accepted
**Date**: 2026-06-20
**Deciders**: 用户 + Mavis

## Context

用户订阅了 Kimi Code（Moonshot AI），希望 legacy-collector 能像追踪 Anthropic / Codex / Cursor 一样追踪 Kimi 的 5h/周额度。

调研发现：

| 模式 | 凭证 | quota API | 状态 |
|---|---|---|---|
| OAuth 订阅（kimi-code） | `access_token` + `refresh_token` 存 `~/.kimi-code/credentials/kimi-code.json` | `GET https://api.kimi.com/coding/v1/usages` | ✅ 实测通过 |
| API key（moonshot.cn 开放平台） | `sk-xxx` | 12+ endpoint 全 404 | ❌ 不支持 |

Kimi CLI（`MoonshotAI/kimi-cli`，Apache-2.0）源码里有完整 OAuth + quota 调用逻辑：

- **OAuth host**: `https://auth.kimi.com`
- **client_id** 公开硬编码：`17e5f671-d194-4dfb-9706-5516cb48c098`
- **Refresh**: `POST /api/oauth/token`，`grant_type=refresh_token`
- **Quota**: `GET /api.kimi.com/coding/v1/usages`，Bearer 鉴权
- **access_token 寿命**: 15 分钟
- **refresh_token 寿命**: ~90 天

## Decision

### 1. 只集成 OAuth 订阅模式（kimi-code）

Moonshot 开放平台没有 quota API，**第一阶段不接 API key 模式**。等 Moonshot 官方出 API 再补（v2.0）。

### 2. 凭证自动检测：从 `~/.kimi-code/credentials/kimi-code.json` 读取

跟 Cursor / Anthropic 一样的"自动检测"模式：
- 用户已登录 Kimi CLI（`~/.kimi-code/credentials/kimi-code.json` 存在）
- legacy-collector 在每次 poll 前读这个文件拿 access_token
- 跟 Claude Code 的 Keychain 模式区别：Kimi 用明文 JSON，不用 Keychain

### 3. 凭证管理：legacy-collector 自己 refresh，独立锁文件

- **OAuth refresh 流程**：legacy-collector 检测到 `expires_at - now < 60s` 时调 `POST /api/oauth/token` 换 token
- **跨进程锁**：用**独立锁文件** `~/.kimi-code/credentials/legacy-collector-kimi.lock`
  - 不复用 Kimi CLI 的 `kimi-code.lock`，避免依赖 Kimi CLI 实现细节
  - legacy-collector 锁失败 → fallback 重新 load 文件（看别人是否已刷）
  - 写文件用 `tmp + fsync + os.Rename`（POSIX atomic rename），不会半写坏

### 4. Token 死亡恢复：让用户跑 `kimi login`

- refresh 返回 401/403 → legacy-collector 标记 "kimi token expired"
- iOS app 端显示红色 banner + 操作指引（v1.0 暂不做，先在 daemon log 报警）
- legacy-collector **不**自己跑 device flow（太复杂，让用户跑）

## Architecture

```
┌─────────────────────────────────────────────────┐
│ legacy-collector daemon (5 min poll)                      │
│                                                  │
│  kimi_agent.poll()                              │
│   ├─ DetectKimiCredentials(logger)              │
│   │   └─ 读 ~/.kimi-code/credentials/kimi-code.json│
│   │                                              │
│   ├─ token.expires_at - now < 60s?              │
│   │   ├─ no  → 直接用 access_token              │
│   │   └─ yes → flock(legacy-collector-kimi.lock)         │
│   │             └─ POST /api/oauth/token        │
│   │                └─ atomic write 文件         │
│   │                                              │
│   ├─ GET /v1/usages + Bearer                     │
│   │   └─ ParseUsagesResponse()                   │
│   │                                              │
│   └─ store.InsertKimiSnapshot(snapshot)         │
│      └─ tracker.Process(snapshot)                │
└─────────────────────────────────────────────────┘
```

## File Mapping (legacy-collector fork)

| 文件 | 改动 |
|---|---|
| `internal/api/kimi_types.go` | 新建：类型定义 |
| `internal/api/kimi_client.go` | 新建：HTTP client（/usages） |
| `internal/api/kimi_oauth.go` | 新建：凭证读写 + 独立锁 + refresh |
| `internal/store/kimi_store.go` | 新建：SQLite 操作 |
| `internal/tracker/kimi_tracker.go` | 新建：burn rate + reset 检测 |
| `internal/agent/kimi_agent.go` | 新建：polling agent |
| `internal/web/kimi_handlers.go` | 新建：`/api/kimi/current` endpoint |
| `internal/store/store.go` | 改：加 `kimi_snapshots` / `kimi_quota_values` schema |
| `main.go` | 改：注册 kimi factory + 加到 default provider list |
| `internal/web/handlers.go` | 改：`case "kimi": h.currentKimi(w, r)` |

## Consequences

### 正面

- **复用现有 Cursor/Anthropic 模板**：90% 结构相同，主要是 JSON 字段映射差异
- **用户零配置**：已登录 Kimi CLI → legacy-collector 自动检测 token
- **独立锁避免依赖**：Kimi CLI 改锁路径不影响 legacy-collector
- **atomic write 兜底**：即使 race 也不损坏凭证文件

### 负面

- **首次集成 1-2 天**：8 个新文件 + 3 处改动 + 重编译
- **不接 API key 模式**：用 moonshot.cn API key 的用户看不到 quota
- **需要 Kimi CLI**：用户必须先跑过 `kimi login`（否则没有 credentials 文件）
- **legacy-collector 跟 Kimi CLI 共用凭证**：理论上有 race（最坏浪费 1 次 refresh API 调用）

### 风险

- **Kimi CLI 改 credentials JSON 格式**：legacy-collector 解析失败 → fallback 提示用户跑 `kimi login`
- **Kimi 改 /usages 响应格式**：legacy-collector 解析失败 → 上游兼容性问题（跟 Anthropic unmarshal bug 同性质）
- **Moonshot 收回 kimi-cli OAuth client_id**：legacy-collector refresh 失败 → 用户需重跑 `kimi login`
- **token 永久死亡**：refresh 拿不到新 token → 用户必须重跑 `kimi login`（legacy-collector 没 UI 引导，靠 daemon log）

## Verification

集成完成后：
1. `curl -u admin:your_password http://127.0.0.1:9211/api/kimi/current` 返回真实数据
2. `watch -n 30 'curl -s -u admin:your_password http://127.0.0.1:9211/api/kimi/current | jq'` 看到数据持续刷新
3. 跑 `kimi login` 后 legacy-collector 自动检测新凭证
4. 跑 `kimi logout` 后 legacy-collector 报 token 死亡（daemon log）
5. daemon log 看 `Kimi quota refreshed` / `Kimi auth recovered`
6. Dashboard PWA 显示 Kimi 卡片

## iOS App 适配 (后续 v1.1)

不在本次范围。后续在 QuotaPal iOS app 加：
- `Provider.kimi` enum
- `KimiCard` 视图（5h + Weekly）
- Bundle ID `com.quotapal.app`

## 参考资料

- kimi-cli 源码：`~/work/kimi-cli-src/`
  - `src/kimi_cli/auth/oauth.py` — OAuth 流程 + 锁
  - `src/kimi_cli/ui/shell/usage.py` — `/usages` 端点 + 解析
  - `src/kimi_cli/auth/platforms.py` — base_url + client_id
- MoonshotAI/kimi-cli GitHub：https://github.com/MoonshotAI/kimi-cli
- 实测响应：见 session log 2026-06-20
