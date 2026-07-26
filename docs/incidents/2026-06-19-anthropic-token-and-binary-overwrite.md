# 2026-06-19. Anthropic 配额数据停止刷新（OAuth token 过期 + legacy-collector self-upgrade 覆盖 patch）

**日期**：2026-06-19
**严重度**：🔴 高（Anthropic provider 完全不可用 4.5 小时）
**状态**：✅ 已修复（2026-06-19 23:00）
**影响范围**：所有用 legacy-collector v2.12.4+patch 的用户，依赖 Claude Pro 订阅的 OAuth 鉴权

---

## 时间线

| 时间 | 事件 |
|---|---|
| **17:41 CST** | 原始 OAuth access token 过期（`expiresAt: 2026-06-19 17:41:52`） |
| **18:11 CST** | legacy-collector polling 重试 3 次失败后**永久暂停**（`authPaused = true`） |
| 18:11 - 22:48 | 数据一直 stale，其他 provider（Codex/MiniMax/Cursor）正常 |
| **22:48 CST** | 用户报告"legacy-collector 的 claude 没有刷新额度数据" |
| 22:51 | 重启 daemon，发现 token 真失效，auth retry 重新计数 |
| 22:55 | 用户跑 `claude login` 触发 OAuth 刷新 → keychain 写入新 token（`expiresAt: 06-20 06:56`） |
| 22:57 | 发现 **legacy-collector 已经 self-upgrade 到 v2.12.5**，**覆盖了我之前 patch 的 binary** |
| 22:57 | v2.12.5 的 binary 又撞上新格式问题（`extra_usage` 字段 unmarshal 失败） |
| **23:00 CST** | 备份 v2.12.5 binary + 用 v2.12.4 source + 我的 patch 重新编译 + 替换 + 重启 → 恢复 |

---

## 症状

iOS app（QuotaPal Debug）和 legacy-collector web dashboard 显示：

```json
GET /api/current?provider=anthropic
{
  "capturedAt": "2026-06-19T09:41:26Z",   ← 5 小时前
  "quotas": [
    { "name": "five_hour", "utilization": 0, "isStale": true },
    { "name": "seven_day", "utilization": 100, "isStale": true }
  ]
}
```

`isStale: true` + `ageSeconds: 18000+` = **数据一直没更新**。

`/api/providers/status` 显示 `isPolling: true`，看起来 polling 在跑，但实际数据没更新。

---

## 诊断过程

### 1. 看 daemon 日志，发现 polling 已 paused

```bash
grep "anthropic" ~/.legacy-collector/data/.legacy-collector.log | tail -20
```

```
22:51:08 INFO  "Anthropic token auto-detected from macOS Keychain"
22:51:08 INFO  "Anthropic token refreshed from credentials"
22:51:09 WARN  "Anthropic auth error, forcing credential re-read" 
                  error="anthropic: unauthorized - invalid API key"
22:51:09 INFO  "Anthropic token auto-detected from macOS Keychain"
22:51:10 ERROR "Anthropic auth retry failed" 
                  error="anthropic: unauthorized - invalid API key"
                  failure_count=1 max_failures=3
```

### 2. 往上翻历史日志，找到"暂停"事件

```bash
grep -E "PAUSED|auth retry failed" ~/.legacy-collector/data/.legacy-collector.log | tail
```

```
18:11:20 ERROR "Anthropic auth retry failed" 
              error="anthropic: unauthorized - invalid API key"
              failure_count=3 max_failures=3
18:11:20 ERROR "Anthropic polling PAUSED due to repeated auth failures"
              failure_count=3
              action="Re-authenticate with 'claude auth' to resume polling"
```

**关键发现**：4.5 小时前已经暂停。

### 3. 看 polling agent 代码（`internal/agent/anthropic_agent.go`）

```go
const maxAuthFailures = 3
```

达到 3 次失败后 `authPaused = true`，**之后即使 token 恢复了也不会自动 polling**。

### 4. 检查 keychain token 状态

```bash
security find-generic-password -s "Claude Code-credentials" -w
```

```json
{
  "claudeAiOauth": {
    "accessToken": "sk-ant-oat01-...-oyvP4AAA",
    "expiresAt": 1781862112466,   // = 2026-06-19 17:41:52（已过期 5 小时）
    "subscriptionType": "pro"
  }
}
```

**Token 真的失效了**，不是 legacy-collector 误判。

### 5. 用 token 直接调 API 验证

```bash
curl -H "Authorization: Bearer $token" \
     -H "anthropic-beta: oauth-2025-04-20" \
     https://api.anthropic.com/api/oauth/usage
```

```json
{
  "type": "error",
  "error": { "type": "authentication_error", "message": "Invalid authentication credentials" }
}
```

**Anthropic 服务端拒绝 token**。确实是过期。

### 6. 用 claude CLI 触发 OAuth 刷新

```bash
claude login  # 弹浏览器，Pro 账号授权
```

keychain 更新：

```json
{
  "expiresAt": 1781909804272   // = 2026-06-20 06:56:44（8 小时后过期）
}
```

直接调 API 返回正常：

```json
{
  "five_hour":  { "utilization": 100.0, "resets_at": "..." },
  "seven_day":  { "utilization": 7.0,   "resets_at": "..." },
  "extra_usage": { "is_enabled": false, ... }
}
```

### 7. legacy-collector daemon 重启后又报错

```
23:00:05 INFO  "Anthropic token refreshed from credentials"
23:00:11 ERROR "Failed to fetch Anthropic quotas"
              error="anthropic: invalid response: 
              json: cannot unmarshal array into Go value of type api.AnthropicQuotaEntry"
```

**Token 已经有效，但 binary 又踩到新坑**。

### 8. 发现 legacy-collector 已 self-upgrade 到 v2.12.5

```bash
ls -la ~/.legacy-collector/bin/legacy-collector
# -rwxr-xr-x  turbo  staff  18748690  Jun 19 17:13  legacy-collector
#                              ↑ Jun 19 17:13 比我的 patch 时间晚
```

```bash
md5sum ~/.legacy-collector/bin/legacy-collector ~/.legacy-collector/backup/legacy-collector-v2.12.4-original
# 037264cea4...  legacy-collector          ← v2.12.5（self-upgrade）
# b8613ac12c...  legacy-collector-v2.12.4-original  ← 我的 patched 备份
```

**v2.12.5 binary 不包含我的 patch，且不识别 Anthropic 新增的 `extra_usage` 字段**。

---

## 根因（双根因）

### 根因 1：legacy-collector polling 永久暂停，无自动恢复

- **代码位置**：`internal/agent/anthropic_agent.go`
- **行为**：连续 3 次 401/403 → `authPaused = true` → 之后即使 token 恢复也不再 polling
- **错误日志建议**：`Re-authenticate with 'claude auth' to resume polling`
- **设计缺陷**：
  - 没有"token 变更后重置 authPaused"的逻辑
  - 没有"定时重试"的 fallback
  - 用户只能手动重启 daemon 才能恢复

### 根因 2：legacy-collector self-upgrade 覆盖 patched binary

- **代码位置**：`internal/update/`（推测）+ `cmd/legacy-collector/main.go` 的 update check
- **行为**：daemon 启动时检查 GitHub release，发现新版本自动下载替换 binary
- **设计缺陷**：
  - 不区分"原版"和"用户 patched"版本
  - 替换前不验证本地修改
  - 替换后不备份

**两个根因叠加效应**：
- 即使根因 1 修了（用户 `claude login`），legacy-collector 还是不工作（被 v2.12.5 覆盖）
- 即使根因 2 修了（关闭 auto-update），用户还是看不到新数据（authPaused 还在）

---

## 修复

### 步骤 1：用户跑 `claude login` 刷 token

```bash
claude login
# 浏览器授权，CLI 自动写新 token 到 keychain
```

### 步骤 2：备份 v2.12.5 binary

```bash
cp ~/.legacy-collector/bin/legacy-collector ~/.legacy-collector/backup/legacy-collector-v2.12.5-broken
```

### 步骤 3：用 v2.12.4 source + patch 重新编译

```bash
cd ~/work/legacy-collector
~/.local/go/bin/go build -o /tmp/legacy-collector-patched .
```

### 步骤 4：替换 binary

```bash
~/.legacy-collector/bin/legacy-collector stop
cp /tmp/legacy-collector-patched ~/.legacy-collector/bin/legacy-collector
chmod +x ~/.legacy-collector/bin/legacy-collector
```

### 步骤 5：重启 daemon

```bash
~/.legacy-collector/bin/legacy-collector
```

### 步骤 6：验证恢复

```bash
tail -50 ~/.legacy-collector/data/.legacy-collector.log | grep -iE "anthropic"
```

✅ 看到 `Anthropic poll complete source=api quota_count=2 max_utilization=100`

```bash
curl -u admin:your_password http://localhost:9211/api/current?provider=anthropic
```

✅ 返回 `isStale: false` + 实时 `utilization`

---

## 教训

### 工程层面

1. **legacy-collector 应该有 polling 自动恢复机制**
   - 检测到 token 变更（keychain mtime 或值变化）时重置 `authPaused`
   - 或每天定时重试一次，log "trying recovery"
   - **不应该让用户必须重启 daemon**

2. **legacy-collector self-upgrade 应该尊重用户 patch**
   - 检测本地 binary 与 GitHub release md5 不同时，警告而非覆盖
   - 提供 `--no-update` flag 或 `legacy-collector_NO_UPDATE` env var
   - 替换前必须 backup

3. **关键运维操作应该"双保险"**
   - 备份 binary（已有：v2.12.4-original ✅）
   - 备份 source patch（**没有**：本次未 commit ⚠️）
   - 备份 keychain token 状态

### 流程层面

1. **patch 必须 commit 到 git** —— 本次 patch 在 working tree 但未 commit，下次 `git pull` 可能冲突
2. **应该监控数据 staleness** —— 写个 cron 每小时检查 `isStale`，stale > 30min 报警
3. **测试 legacy-collector 升级前先备份** —— 包括 binary + source patch + .env + sqlite
4. **README 应该说明 OAuth 刷新方法** —— `claude login` 不是显而易见的

### 文档层面

1. **本 incident doc** 应该被 README 引用
2. **上一个 unmarshal bug**（`docs/incidents/2026-06-19-legacy-collector-anthropic-unmarshal-bug.md`）和本次都是 Anthropic 相关，应该有"系列"概念

---

## 后续建议

### 短期（本周内）

- [ ] **Commit 当前 patch 到 git**（避免丢失）
- [ ] **Disable legacy-collector auto-update**（防止再次覆盖）
- [ ] **写 cron 监控脚本**：检测 `isStale: true` > 30min 时通知
- [ ] **把 patched binary 也存一份到项目目录**：`ios/legacy-collector-patched/`（备份）

### 中期（v2.12.6 之前）

- [ ] **给 legacy-collector 提 PR**：在 `internal/agent/anthropic_agent.go` 加 token 变更检测 + authPaused 自动重置
- [ ] **给 legacy-collector 提 issue**：self-upgrade 覆盖用户 patch 的问题
- [ ] **等 legacy-collector 官方修 extra_usage 字段** 后再升 v2.12.6

### 长期（v2.13+）

- [ ] 关注 legacy-collector GitHub release notes 里的 Anthropic 相关改动
- [ ] 升级前在 worktree 测试，确认 patch 不冲突

---

## 备份状态

| Binary | 路径 | MD5 | 备注 |
|---|---|---|---|
| 原版 v2.12.4 | `~/.legacy-collector/backup/legacy-collector-v2.12.4-original` | b8613ac12c18db0b44fd11ab951ee12c | 第一次安装时的原版 |
| **v2.12.5 (broken)** | `~/.legacy-collector/backup/legacy-collector-v2.12.5-broken` | 037264cea415d522910842b05f07a85a | self-upgrade 后的坏版本 |
| **当前 v2.12.4 + patch** | `~/.legacy-collector/bin/legacy-collector` | 561f58b8d0618c4460e23538c3521608 | 重新编译的修复版 |

---

## References

- **上一个 Anthropic bug**：[2026-06-19-legacy-collector-anthropic-unmarshal-bug.md](./2026-06-19-legacy-collector-anthropic-unmarshal-bug.md)
- **legacy-collector 源码**：`~/work/legacy-collector/internal/agent/anthropic_agent.go`（含 `maxAuthFailures = 3` 常量）
- **patch diff**：`git diff ~/work/legacy-collector/internal/api/anthropic_client.go`（未 commit）
- **legacy-collector GitHub**：https://github.com/onllm-dev/legacy-collector
- **legacy-collector 安装**：https://legacy-collector.onllm.dev
- **Anthropic OAuth API**：`https://api.anthropic.com/api/oauth/usage`
- **Claude Code CLI**：`/Users/turbo/.local/bin/claude`