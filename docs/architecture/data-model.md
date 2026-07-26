# 数据模型

> QuotaPalKit 中的共享模型同时服务于 Mac SQLite 快照、QuotaPal Local API 和 iOS Dashboard。

## 设计原则

- Mac SQLite 是唯一事实源。
- Provider 原始响应先转换为 QuotaPal 模型，不把厂商 JSON 直接暴露给 UI。
- 百分比统一为 `0...100`。
- 时间统一使用 `Date`；Local API 使用 RFC 3339 / ISO 8601。
- Provider 独有字段允许 optional，单 provider 解码失败不能拖垮整页。
- Provider 凭据、Bearer token 和刷新 token 不属于快照模型。

## 核心类型

| 类型 | 职责 |
|---|---|
| `Provider` | Provider 稳定标识 |
| `ProviderStatus` | 配置、轮询、可见性和健康状态 |
| `ProviderSnapshotResponse` | Provider 特有快照联合类型 |
| `CurrentResponse` | 通用 provider 快照 |
| `CodexSnapshot` | Codex 专用快照 |
| `MiniMaxSnapshot` | MiniMax 专用快照 |
| `GenericQuota` | 已统一的额度项目 |
| `QuotaValue` | utilization、used/limit 等值形态 |
| `ProviderCardModel` | UI 卡片模型 |

源文件：

- `QuotaPalKit/Sources/QuotaPalKit/QuotaPalModels.swift`
- `QuotaPalKit/Sources/QuotaPalKit/CardMapping.swift`

## 数据流

```text
Provider API
  → LocalCollector
  → ProviderSnapshotResponse
  → QuotaStore / SQLite
  → StoreSnapshotBuilder
  → LocalSnapshotService
  → QuotaPal Local API
  → QuotaPalAPIClient
  → QuotaPalRemoteDataSource
  → CardMapping
  → ProviderCardModel
```

macOS Dashboard 可直接从 Store 进入 `CardMapping`；iOS 通过 Local API 获取相同快照。两条路径最终使用相同卡片模型。

## 快照与新鲜度

每份快照至少需要：

- provider 标识
- 捕获时间 `capturedAt`
- 一个或多个 quota
- 可选 reset 时间
- 可选来源与错误状态

`StoreSnapshotBuilder` 根据捕获时间补充：

- `isStale`
- `lastUpdatedAt`
- `ageSeconds`

当前超过 30 分钟视为过时。UI 必须区分“旧数据仍可展示”和“完全无数据”。

## 状态语义

| 状态 | 含义 |
|---|---|
| healthy | 使用正常 |
| warning | 接近阈值 |
| critical / exhausted | 已达到高风险或上限 |
| stale | 有快照但已过时 |
| unavailable | 当前 provider 无法提供有效快照 |

状态由纯规则映射，不能依赖 UI 文案反推。

## 编解码

使用：

```swift
let decoder = JSONDecoder.quotaPalDecoder()
let encoder = JSONEncoder.quotaPalEncoder()
```

编码器输出带小数秒的 ISO 8601；解码器兼容有无小数秒。

## 错误

网络客户端统一抛出 `QuotaPalAPIError`：

- `invalidURL`
- `authFailed`
- `serviceUnreachable`
- `rateLimited`
- `decodingFailed`
- `serverError`
- `unexpectedStatusCode`
- `unknown`

用户文案不得暴露 token、响应 body 中的敏感字段或本机凭据路径。

## 演进规则

- 新 provider 先登记 [provider-features.md](./provider-features.md)。
- 新字段同步更新模型、API spec 和解析测试。
- 破坏性字段或路径变更先写 ADR。
- CloudKit envelope 与 Local API snapshot 分层，不把云同步元数据塞进 provider 模型。

相关文档：

- [api-spec.md](./api-spec.md)
- [networking.md](./networking.md)
- [security.md](./security.md)
