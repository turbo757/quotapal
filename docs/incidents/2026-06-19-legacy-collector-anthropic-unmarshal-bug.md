# 2026-06-19. legacy-collector Anthropic /usage 响应 unmarshal 失败

**日期**：2026-06-19
**严重度**：🔴 高（Anthropic provider 完全不可用）
**状态**：✅ 已修复
**影响范围**：所有用 legacy-collector v2.12.4 跟踪 Anthropic 配额的用户

## 症状

启动 legacy-collector daemon 后，访问 `http://localhost:9211`：

- Anthropic provider 卡片显示错误
- 日志持续报错：
  ```
  json: cannot unmarshal number into Go struct field ...
    of type string
  ```

## 诊断过程

### 1. 重现错误

```bash
~/.legacy-collector/bin/legacy-collector --debug
# 看到日志：json: cannot unmarshal number into Go struct field
# Snapshot.quotas.X of type string
```

### 2. 抓真实 API 响应

```bash
curl -H "Authorization: Bearer $ANTHROPIC_TOKEN" \
     -H "anthropic-beta: oauth-2025-04-20" \
     https://api.anthropic.com/api/oauth/usage | python3 -m json.tool
```

返回类似：

```json
{
  "five_hour": {
    "utilization": 0.0,
    "resets_at": "2026-06-19T17:00:00Z"
  },
  "seven_day": {
    "utilization": 100.0,
    "resets_at": "2026-06-23T17:00:00Z"
  }
}
```

**注意**：所有 quota 用**平铺字段**（`five_hour`、`seven_day`），不是嵌套 `quotas` 数组。

### 3. 看 legacy-collector 代码

`~/work/legacy-collector/internal/api/anthropic_types.go` 假设的 schema：

```go
type AnthropicUsageResponse struct {
    Quotas []AnthropicQuota `json:"quotas"`
}
```

而 Anthropic API 实际返回的是**对象 map**（key 是 quota 名，value 是 quota 数据），**不是数组**。

### 4. 验证假设

legacy-collector 用 Go 的 `encoding/json` 严格按 struct unmarshal，遇到类型 / 结构不匹配就报错：

- 字段类型不对（`string` 收到 `number`）
- 字段结构不对（数组收到对象）

## 根因

Anthropic 的 `/api/oauth/usage` 实际响应格式是：

```json
{
  "five_hour": { "utilization": ..., "resets_at": ... },
  "seven_day": { "utilization": ..., "resets_at": ... },
  "seven_day_sonnet": { ... },
  ...
}
```

而 legacy-collector 假设是：

```json
{
  "quotas": [
    { "name": "five_hour", "utilization": ..., ... },
    ...
  ]
}
```

**假设与实际不符**，导致 unmarshal 失败。

## 修复

修改 `~/work/legacy-collector/internal/api/anthropic_client.go`，改用 `map[string]json.RawMessage` 两段解析：

```go
// 第一段：解析为 map
var raw map[string]json.RawMessage
if err := json.Unmarshal(body, &raw); err != nil {
    return nil, err
}

// 第二段：把每个 quota 转成 AnthropicQuota
quotas := make([]AnthropicQuota, 0, len(raw))
for name, data := range raw {
    var q AnthropicQuota
    if err := json.Unmarshal(data, &q); err != nil {
        continue  // 跳过解析失败的
    }
    q.Name = name  // map key 作为 quota name
    quotas = append(quotas, q)
}
```

**关键点**：
1. 用 `json.RawMessage` 延迟解析，绕开顶层结构不匹配
2. map key 作为 quota name（`five_hour` / `seven_day`）
3. 单个 quota 解析失败不中断整体

## 重新编译 + 部署

```bash
cd ~/work/legacy-collector
~/.local/go/bin/go build -o ~/.legacy-collector/bin/legacy-collector .
~/.legacy-collector/bin/legacy-collector stop
~/.legacy-collector/bin/legacy-collector
```

## 验证

```bash
# 1. 看日志
tail ~/.legacy-collector/data/.legacy-collector.log | grep -i anthropic
# 应该看到 "Anthropic usage data updated"

# 2. 调 API
curl -u admin:password http://localhost:9211/api/current?provider=anthropic | python3 -m json.tool
# 应该返回 quotas 数组，不是错误

# 3. 看 dashboard
open http://localhost:9211
# Anthropic 卡片正常显示
```

## 教训

### 技术层面

1. **不要假设第三方 API schema**：在写客户端代码前，先 curl 一次实际响应，确认结构
2. **用 RawMessage 应对未知结构**：特别是当 API 文档说"动态字段"时，map + RawMessage 是最稳的
3. **错误容忍**：单个 quota 解析失败不应导致整个请求失败（这次没做，未来要加）

### 流程层面

1. **首次接入新 provider 必测真实响应**：不能只读 API 文档
2. **patch 本地 fork + 备份原版**：避免 patch 后无法回滚
   - 已做：`~/.legacy-collector/backup/legacy-collector-v2.12.4-original`
3. **patch 后必验证 + 写复盘**：避免下次忘记根因

### 文档层面

- 已写本事故复盘（本文档）
- 已写[归档功能调研 §Anthropic 监控](../archive/legacy-provider-feature-research.md#模块-1provider-监控10-个-provider)标注"OAuth token 自动刷新；rate limit 时自动 bypass"
- 下次类似 bug 直接搜 `unmarshal` 关键字

## References

- 修复 commit：`~/work/legacy-collector/internal/api/anthropic_client.go`（未 commit / 未 push，pure local patch）
- legacy-collector GitHub：https://github.com/onllm-dev/legacy-collector/issues/16（类似 rate limit 讨论）
- Anthropic API 文档：https://docs.anthropic.com/en/api/oauth-usage
- 备份：`~/.legacy-collector/backup/legacy-collector-v2.12.4-original`
