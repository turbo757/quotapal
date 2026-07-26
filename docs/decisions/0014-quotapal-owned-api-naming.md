# 0014. QuotaPal 自有 API 命名

**Status**：Accepted
**Date**：2026-07-24
**Deciders**：QuotaPal maintainer
**Supersedes**：[0011](./0011-macos-as-legacy-compatible-source.md) 的兼容品牌与代码命名

## Context

QuotaPal 早期为了快速验证 iOS → Mac 数据链路，沿用了第三方本地服务的 HTTP 路径、JSON 形状和 `legacy-collector*` Swift 类型名。当前 QuotaPalMac 已经独立完成本机采集、SQLite 持久化、配对鉴权和本地 HTTP 服务，运行时不依赖该第三方服务。

继续使用第三方名称会造成三类误解：

- 用户误以为安装 QuotaPal 前还需要安装额外 daemon；
- 贡献者误以为第三方协议是 QuotaPal 的长期公共契约；
- Swift 公共类型、日志和 User-Agent 暴露与产品身份不一致的名称。

## Decision

从 0.10.0 起，当前产品与代码统一使用 **QuotaPal Local API**：

- `legacy-collectorClient` → `QuotaPalAPIClient`
- `legacy-collectorDataSource` → `QuotaPalRemoteDataSource`
- `legacy-collectorCredentials` → `QuotaPalAPICredentials`
- `legacy-collectorResponse` → `QuotaPalAPIResponse`
- `legacy-collectorError` → `QuotaPalAPIError`
- `legacy-collectorEncoder/Decoder` → `quotaPalEncoder/Decoder`
- 公开文档、UI 文案、注释、User-Agent 和 Keychain service 使用 QuotaPal 命名
- macOS 端移除旧 URL + Basic Auth 调试入口；跨进程访问统一使用配对签发的 Bearer token

0.10.0 暂时保留现有 `/api/...` 路径和 JSON 字段，避免在品牌重命名中同时引入数据契约迁移。后续若需要版本化路径，另写 ADR。

早期 ADR、事故复盘和归档调研可以保留第三方专有名词，以保证历史事实完整；它们不得再作为当前架构入口或产品依赖说明。

## Consequences

### 正面

- 新用户只需要理解 QuotaPalMac 与 QuotaPal iOS，不再面对额外产品名称。
- Swift 公共 API、网络文档和运行时标识与仓库品牌一致。
- 移除 Basic Auth 过渡路径，当前安全模型只剩配对 Bearer token。

### 负面

- 依赖旧 Swift 类型名的下游代码需要同步重命名。
- Keychain service 命名调整后，开发期配对数据需要重新配对。
- 历史文档仍可能出现第三方名称，但会明确标记为历史材料。

### 风险

- 大范围机械重命名可能漏改引用；必须通过包测试和双端 workspace build 验证。
- 保留旧 HTTP 路径可能让贡献者误以为它们已经版本稳定；API spec 必须注明 0.x 可演进。

## Alternatives Considered

### 仅修改 README

- 优点：改动小。
- 缺点：代码和错误类型继续泄露旧品牌，无法真正消除认知依赖。
- 结论：不采用。

### 同时修改所有 HTTP 路径和 JSON 字段

- 优点：彻底重建契约。
- 缺点：品牌迁移与协议迁移耦合，增加双端回归风险。
- 结论：推迟到独立版本化 ADR。

## References

- [0013](./0013-open-source-release-train.md)
- [API spec](../architecture/api-spec.md)
- [Architecture overview](../architecture/overview.md)
