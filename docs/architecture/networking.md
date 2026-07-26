# Networking

> **2.0 设计草案，不适用于 1.0。** QuotaPal 1.0 不监听网络端口；以下链路需在 2.0 通过独立 `QuotaPalLAN` 模块重新落地。

## 2.0 计划路径

QuotaPalMac 计划通过 QuotaPal Local API 把最新 SQLite 快照提供给已配对的 iOS 客户端。

```text
iOS QuotaPalRemoteDataSource
  → QuotaPalAPIClient
  → HTTP + Bearer
  → QuotaPalMac LocalServer
  → LocalSnapshotService
  → QuotaStore
```

`QuotaPalAPIClient` 只连接 QuotaPalMac，不依赖额外 daemon。

## 发现和配对

- QR payload 包含首次连接所需 host、port、一次性 code、fingerprint 和协议版本。
- 六位码路径使用 Bonjour `_quotapal._tcp.` 找到 Mac。
- iOS 按 fingerprint 识别同一实例，并在 IP 变化后更新地址。
- 配对成功后，iOS Keychain 保存 Bearer；Mac SQLite 只保存 hash。

## 请求契约

```http
GET /api/capabilities
Authorization: Bearer <token>
Accept: application/json
```

主要状态：

| 状态 | 含义 |
|---|---|
| 2xx | 成功 |
| 400 | 请求或 Provider 参数无效 |
| 401 | 未配对、Token 无效或已解除 |
| 404 | Provider 尚无成功快照 |
| 5xx | LocalServer/Store 内部错误 |

Provider 上游失败主要写入 `provider_state`，不等同于本地 HTTP 鉴权失败。

## 刷新

- Mac `QuotaAgent` 按 Provider 独立轮询并写 SQLite。
- iOS 启动、回前台和手动刷新时重新读取 Mac 当前缓存。
- iOS 刷新不强制触发 Provider 实时请求。
- 单个 Provider 失败不阻断其他 Provider。

## 传输边界

- LAN HTTP 使用 ATS local-network 豁免。
- LocalServer 不直接暴露到公网。
- 2.0 不包含 CloudKit。
- 3.0 使用 CloudKit private database 同步最新快照，不复用 LAN Bearer。
- APNs 只传最小事实事件，不作为快照真相源。

## 版本兼容

- `/api/capabilities` 上报 Mac App Bundle 版本。
- JSON 字段通过 `JSONEncoder.quotaPalEncoder()` 与 `JSONDecoder.quotaPalDecoder()` 保持一致。
- 破坏性协议变化必须增加 schema/protocol 版本并提供兼容窗口。
