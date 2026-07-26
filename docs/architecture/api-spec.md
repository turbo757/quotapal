# QuotaPal Local API

> **2.0 设计草案，不适用于 1.0。** 1.0 不含 HTTP server、客户端或配对代码；拆分前实验实现保存在 `codex/v2-ios-lan-preview`。

## 连接与鉴权

- 默认地址：`http://<mac-host>:9211`
- 服务发现：Bonjour `_quotapal._tcp.`
- 配对入口：`POST /pair`
- 数据端点：`Authorization: Bearer <token>`
- token 由 Mac 配对服务签发，iOS 保存到 Keychain `ThisDeviceOnly`
- 不支持 Basic Auth 或未鉴权数据访问

## 端点

### `POST /pair`

请求：

```json
{
  "code": "123456",
  "deviceID": "ios-device-id",
  "deviceName": "Alice’s iPhone"
}
```

成功响应：

```json
{
  "token": "<opaque bearer token>"
}
```

- `200`：配对成功
- `400`：请求 JSON 无效
- `401`：匹配码错误或过期

### `GET /api/capabilities`

返回 QuotaPalMac 平台、版本和菜单栏能力。

```json
{
  "platform": "macOS",
  "version": "0.10.0",
  "menubar_supported": true,
  "menubar_running": true
}
```

### `GET /api/providers/status`

返回 provider 的配置、轮询与可见状态。客户端只请求：

- `configured == true`
- `polling_enabled == true`
- `dashboard_visible == true`

### `GET /api/current?provider=<id>`

通用 provider 快照。当前用于 Anthropic、Cursor、Kimi 和 Gemini。

- `200`：返回快照
- `404`：provider 不支持或冷启动尚无样本

### `GET /api/codex/usage`

返回 Codex 额度快照。

### `GET /api/minimax/current`

返回 MiniMax 额度快照。

### `POST /api/menubar/refresh`

best-effort 刷新请求。当前服务返回 `200`，客户端无论该请求是否成功都会继续读取最新 SQLite 快照。

## 通用状态码

| 状态码 | 含义 | 客户端错误 |
|---|---|---|
| `200...299` | 成功 | — |
| `401` | token 缺失、无效或已撤销 | `QuotaPalAPIError.authFailed` |
| `404` | provider 不支持或尚无快照 | `QuotaPalAPIError.unexpectedStatusCode` |
| `429` | 请求过快 | `QuotaPalAPIError.rateLimited` |
| `500...599` | LocalServer 内部错误 | `QuotaPalAPIError.serverError` |

网络不可达映射为 `QuotaPalAPIError.serviceUnreachable`，解码失败映射为 `QuotaPalAPIError.decodingFailed`。

## JSON 约定

- 日期使用 RFC 3339 / ISO 8601，编码时包含小数秒，解码时兼容有无小数秒。
- 编解码入口为 `JSONEncoder.quotaPalEncoder()` 与 `JSONDecoder.quotaPalDecoder()`。
- 百分比统一为 `0...100`。
- Provider 特有响应先解为 `ProviderSnapshotResponse`，再由 `CardMapping` 映射成 UI 卡片。
- 新增字段优先 optional，避免服务端/客户端小版本错位导致整份快照失败。

## 安全边界

- Local API 只应监听本机/局域网使用场景。
- 不通过公网 Tunnel 暴露 `/pair` 或 `/api/*`。
- Provider OAuth token、API key 和本机凭据不进入响应。
- Bearer token 不写日志、不进入 CloudKit。
- 解除配对后 Mac 端撤销对应 token。

## 演进规则

- 0.x 可以调整路径与字段，但必须同步双端实现、本文和测试。
- 需要引入 `/v1` 或其他版本化路径时先写 ADR。
- 不把第三方服务的实现细节视为 QuotaPal 公共契约。

相关文档：

- [provider-features.md](./provider-features.md)
- [networking.md](./networking.md)
- [security.md](./security.md)
- [ADR-0014](../decisions/0014-quotapal-owned-api-naming.md)
