# 1.0 整体架构

> QuotaPal 1.0 是 macOS-only 本地应用。iOS、LAN 与跨网能力不在本版本源码或构建图中。

## 一句话架构

QuotaPalMac 使用本机凭据采集各 Provider 的额度，写入本地 SQLite，
菜单栏界面和通知规则读取同一份快照；没有本地 HTTP server 或远程客户端。

```text
Provider 本机凭据
       │
       ▼
LocalCredentials ──► LocalCollectors
                          │
                          ▼
                    AgentManager
                          │
                          ▼
                 GRDBQuotaStore / SQLite
                    │            │
                    ▼            ▼
             DashboardScreen   本地通知
```

## 分层

| 层 | 职责 | 主要位置 |
|---|---|---|
| App | 菜单栏、可选 Dock、生命周期装配 | `macos/QuotaPalMac/QuotaPalMacApp.swift` |
| UI | Dashboard 与本地设置 | `macos/QuotaPalMac/` |
| Agent | Provider 独立轮询与失败隔离 | `QuotaPalKit/Sources/QuotaPalKit/Agent/` |
| Collector | 本机凭据发现与额度请求 | `QuotaPalKit/Sources/QuotaPalKit/LocalCredentials.swift`、`LocalCollectors.swift` |
| Store | 最新快照、历史、健康与通知账本 | `QuotaPalStore/Sources/QuotaPalStore/GRDBQuotaStore.swift` |
| Bridge | Claude Code statusline 本地桥接 | `QuotaPalKit/Sources/QuotaPalKit/Agent/ClaudeBridgeManager.swift` |

## 数据边界

- Mac SQLite 是唯一事实源。
- Provider OAuth token、API key 和 cookie 不写入 QuotaPal SQLite。
- 1.0 不监听网络端口，不签发配对 token，不发布 Bonjour 服务。
- 单个 Provider 失败只更新其健康状态，不中断其他 Provider。
- 关窗不退出；明确退出才停止采集。

## 依赖边界

- `QuotaPalKit`：无远程 Swift Package 依赖的本地核心。
- `QuotaPalStore`：macOS-only，依赖 GRDB。
- `QuotaPalMac`：组装 Kit 与 Store。
- 1.0 不依赖 FlyingFox、CloudKit 或 APNs relay。

## 后续版本

2.0 计划在独立 `QuotaPalLAN` 模块恢复 iOS、配对、Bearer、Bonjour 和
本地 API；3.0 再加入 CloudKit/APNs。拆分前实现保存在
`codex/v2-ios-lan-preview`，不能直接混入 1.0。

详见 [ADR-0015](../decisions/0015-macos-only-1-0-release-boundary.md)。
