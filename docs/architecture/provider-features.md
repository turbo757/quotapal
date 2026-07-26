# Provider 与产品能力清单

> QuotaPal 当前功能登记入口。新增 provider、端点或用户能力前，先更新本文并同步 `AGENTS.md`。

## 发布边界

| 版本 | 稳定范围 |
|---|---|
| 0.10.0 | 开源构建、许可证、协作规范与 CI |
| 1.0.0 | macOS 本地采集、SQLite、菜单栏和本地通知 |
| 2.0.0 | iOS、配对、Bearer、Bonjour 与 QuotaPal Local API |
| 3.0.0 | CloudKit 最新快照与 APNs Relay |

## Provider 状态

| Provider | 本机凭据来源 | 采集状态 | 1.0 定位 |
|---|---|---|---|
| Claude Code | Keychain / statusline bridge | 已运行验证 | Stable |
| Codex | `~/.codex/auth.json` | 已运行验证 | Stable |
| Kimi Code | `~/.kimi-code/credentials/kimi-code.json` | 代码完成 | Preview |
| Cursor | 本机数据库 / Keychain | 代码完成 | Preview |
| MiniMax | Token Plan key | 代码完成，待有效凭据 | Preview |
| Gemini CLI | `~/.gemini/oauth_creds.json` | 代码完成 | Preview |

Provider 凭据只在 Mac 本机读取，不通过网络服务或日志上传。

## 1.0 macOS 能力

- 后台按 provider 独立轮询，单 provider 失败不拖垮其他 provider。
- SQLite/WAL 保存最新快照、历史样本和 provider 健康状态。
- 菜单栏常驻；设置允许切换 Dock 图标。
- Mac 本地通知默认关闭，支持接近上限、达到上限和 reset-soon。
- QuotaPalMac UI 读取本机 SQLite 快照。

## 2.0 LAN 能力（规划）

- 下列能力不在 1.0 源码；拆分前实现保存在 `codex/v2-ios-lan-preview`。
- 2.0 需先建立独立 `QuotaPalLAN` 模块，再恢复配对、Bearer、Bonjour、本地 API 与 iOS Dashboard。
- 不使用公网 Tunnel，不开放未鉴权访问。

## QuotaPal Local API（2.0 设计契约）

| Method | Path | 用途 |
|---|---|---|
| `GET` | `/api/capabilities` | 服务版本和能力 |
| `GET` | `/api/providers/status` | Provider 配置与健康状态 |
| `GET` | `/api/current?provider=<id>` | 通用 provider 快照 |
| `GET` | `/api/codex/usage` | Codex 快照 |
| `GET` | `/api/minimax/current` | MiniMax 快照 |
| `POST` | `/api/menubar/refresh` | best-effort 刷新请求 |
| `POST` | `/pair` | 提交一次性匹配码并签发 token |

详细字段、状态码和日期格式见 [api-spec.md](./api-spec.md)。

## 3.0 Cloud 能力

- Mac SQLite 继续是唯一事实源。
- CloudKit 私有库只保存最新额度快照，不上传 provider 凭据或 LAN token。
- iOS 读取顺序为 LAN → CloudKit → 本地缓存。
- APNs Relay 只处理事实事件，不保存额度快照；生产 `.p8` 只进入 Relay secret store。

## 明确不做

- 1.0/2.0 自建 APNs 服务、SMTP 或 Web Push。
- 公网暴露 QuotaPalMac 配对与本地 API。
- 上传 provider 凭据、LAN bearer token 或 APNs `.p8`。
- 1.0 的 iPad、Mac Catalyst、多 Mac 切换和生物识别解锁。

## 历史材料

早期第三方能力与架构调研已移至：

- [legacy-provider-feature-research.md](../archive/legacy-provider-feature-research.md)
- [legacy-architecture-research.md](../archive/legacy-architecture-research.md)

这些文件只用于追溯，不代表当前产品依赖或命名。
