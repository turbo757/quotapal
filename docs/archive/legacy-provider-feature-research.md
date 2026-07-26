# ⚠️ 已废弃：早期第三方功能清单与 iOS MVP 映射

> ⚠️ 本文保留 legacy-collector 能力盘点和早期 iOS endpoint 映射，不能作为当前发布版本依据。当前版本边界见 [open-source-release-plan.md](../product/open-source-release-plan.md) 与 [ADR-0013](../decisions/0013-open-source-release-train.md)。

| 项 | 值 |
|---|---|
| 项目名 | **QuotaPal** |
| 文档版本 | v0.1 |
| 基础来源 | legacy-collector v2.12.4 源码 + README |
| 文档用途 | **iOS app 功能边界定义 + legacy-collector API endpoint 映射 + 实现优先级框架** |
| 最后更新 | 2026-06-19 |

---

## 目录

- [1. 文档目的](#1-文档目的)
- [2. 优先级定义](#2-优先级定义)
- [3. legacy-collector 完整功能清单（17 个模块）](#3-legacy-collector-完整功能清单17-个模块)
- [4. QuotaPal iOS MVP 功能框架](#4-quotapal-ios-mvp-功能框架)
- [5. iOS 端数据源映射（legacy-collector endpoint → iOS 调用）](#5-ios-端数据源映射legacy-collector-endpoint--ios-调用)
- [6. iOS 端技术选型（基于已确认决策）](#6-ios-端技术选型基于已确认决策)
- [7. 明确不做的特性](#7-明确不做的特性)
- [8. 下一步](#8-下一步)

---

## 1. 文档目的

本文档是 **QuotaPal iOS app 的功能边界定义**：

1. **完整盘点 legacy-collector 提供的所有能力**（避免遗漏）
2. **明确 QuotaPal 范围内 / 范围外的功能**
3. **给出 iOS app 与 legacy-collector HTTP API 的映射关系**（开发时直接对照）
4. **定义实现优先级**（P0 MVP / P1 v1.0 / P2 v2.0）

后续所有 iOS app 设计、API 调用、UI 实现都基于本文档。**新增功能必须先在此文档登记，再开始编码**。

---

## 2. 优先级定义

| 标记 | 含义 |
|---|---|
| 🔴 **P0** | iOS MVP 必须有（无此功能不发版） |
| 🟡 **P1** | v1.0 应有（MVP 后立即加） |
| 🟢 **P2** | v2.0 再考虑（看用户反馈再排） |
| ⚪ **不做** | legacy-collector 后端特性 / 超出当前 scope，QuotaPal 不实现 |

---

## 3. legacy-collector 完整功能清单（17 个模块）

### 模块 1：Provider 监控（10 个 provider）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Synthetic 监控 | 轮询 `/v2/quotas`，显示 subscription / search / tool call 配额 | 🟡 P1 |
| Z.ai 监控 | 轮询 `/monitor/usage/quota/limit`，跟踪 token / time / tool call 配额 | 🟡 P1 |
| Anthropic 监控 | 调 `/api/oauth/usage`，跟踪 5h / 7d / Monthly 等动态配额；OAuth token 自动刷新；rate limit 时自动 bypass | 🔴 P0 |
| Codex 监控 | 调 `chatgpt.com/backend-api/wham/usage`，跟踪 LLMs / Review Requests 配额 | 🔴 P0 |
| Kimi Code 监控 | 读 `~/.kimi-code/credentials/kimi-code.json`，调 `api.kimi.com/coding/v1/usages`，跟踪 Kimi Code 订阅额度（OAuth，不走 Moonshot API key） | 🟡 P1 |
| GitHub Copilot 监控 | 通过 GitHub Copilot 内部 API 跟踪 Interactions / Chat / Completions（Beta） | 🟢 P2 |
| MiniMax Coding Plan | 调 MiniMax API，跨 M2 / M2.1 / M2.5 共享配额池 + 5h 滚动窗口 | 🔴 P0 |
| OpenRouter 监控 | 跟踪 credits / 日 / 周 / 月花费 | 🟢 P2 |
| Gemini CLI 监控 | 跟踪 2.5/3.x Pro / Flash / Flash Lite 模型 24h 配额（Beta） | 🟢 P2 |
| Cursor 监控 | 跟踪 Individual / Team / Enterprise 账户；OAuth 自动刷新；burn rate 预测；按需花费 | 🟡 P1 |
| Grok 监控 | 本地 auth.json + grok.com gRPC-web bearer 跟踪 Credits（Build / SuperGrok 计划） | 🟢 P2 |
| Antigravity 监控 | 本地 IDE / agy CLI，跟踪 Claude / Gemini / GPT，支持 both/cli/ide 数据源切换 | 🟢 P2 |

### 模块 2：Web Dashboard UI

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Material Design 3 主题 | 自动深浅模式（系统偏好检测 + 持久化） | 🟢 P2 |
| Provider 标签页 | 每个配置的 provider 一个 tab | 🔴 P0 |
| 配额卡片 | utilization% + 进度条 + reset 倒计时 + 状态 badge + 消费速率 + 预测 | 🔴 P0 |
| Time-series 图表 | Chart.js area chart，时间范围 1h / 6h / 24h / 7d / 30d | 🟡 P1 |
| Insights 视图 | burn rate 预测、周期平均、使用方差、趋势检测、跨配额比分析 | 🟡 P1 |
| Cycle Overview | 跨配额关联表，每个计费周期峰值时所有配额值 | 🟢 P2 |
| Sessions 视图 | 每次 agent run 一个 session，跟踪峰值消费 | 🟢 P2 |
| Settings 页面 | general / providers / notifications / SMTP / menubar tabs | 🟡 P1 |
| PWA 安装 | sw.js + manifest.json，可作为 PWA 安装 | ⚪ 不做 |
| All 视图 | 跨所有 provider 的并排对比 | 🟡 P1 |

### 模块 3：macOS Menubar Companion（Beta）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| 菜单栏图标 | macOS 顶部菜单栏常驻 | ⚪ 不做 |
| Standard 视图 | 圆形配额仪表 + reset metadata | ⚪ 不做 |
| Detailed 视图 | 扩展卡片 + sparkline + 完整配额分解 | ⚪ 不做 |
| 配置面板 | Settings > Menubar：启用 / 默认视图 / 刷新 / 阈值 / 排序 | ⚪ 不做 |

**理由**：用户已确认 iOS app = legacy-collector 客户端，Mac 端不需要单独 SwiftUI app（用 legacy-collector 自带 web dashboard 即可）。

> 现状更新：上表描述的是 **legacy-collector 自带 Menubar Companion**，不是 QuotaPalMac。QuotaPal 已通过 [ADR-0007](../decisions/0007-macos-native-app.md) 转为自研 macOS 原生 app；以下登记当前 QuotaPalMac 系统入口能力。

### 模块 3b：QuotaPalMac 原生系统入口

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| 菜单栏常驻 | QuotaPalMac 启动后保留菜单栏图标，点击弹出配额面板 | 🔴 P0 |
| 后台常驻 | 关闭窗口不退出 app，采集 agent 与本地 HTTP server 继续运行 | 🔴 P0 |
| Dock 图标开关 | 设置页「在 Dock 展示图标」控制 `.accessory` / `.regular`，默认隐藏 Dock | 🟡 P1 |
| 统一面板布局 | 菜单栏图标与 Dock 图标都打开同一个 `380 x 560` 紧凑面板 | 🟡 P1 |
| Dock 点击展开面板 | 开启 Dock 图标后，点击 Dock 展开菜单栏面板；不自动打开独立主窗口 | 🟡 P1 |

### 模块 4：多账号管理

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Codex 多账号 | dashboard UI 跟踪多个 ChatGPT 账户（Beta） | 🟡 P1 |
| MiniMax 多账号 | dashboard UI 跟踪多个 MiniMax 订阅，独立 region/API key | 🟡 P1 |

### 模块 5：Polling 引擎（后端）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| 并行轮询 | 每 provider 一个 goroutine，并行抓数据 | ⚪ 不做 |
| 间隔可配 | 默认 120s（10-3600s），`legacy-collector_POLL_INTERVAL` | ⚪ 不做 |
| Token 自动刷新 | Anthropic / Cursor / Codex 在过期前自动刷新 | ⚪ 不做 |
| Provider toggle | Settings UI 可单独启用 / 禁用 provider | ⚪ 不做 |
| Provider reload | 不重启 daemon 热重载配置 | ⚪ 不做 |

### 模块 6：数据存储（后端）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| SQLite WAL 模式 | 持久化历史快照 | ⚪ 不做 |
| 自动迁移 | 首次运行时从 `./legacy-collector.db` 迁到 `~/.legacy-collector/data/` | ⚪ 不做 |
| 日志轮转 | 50 MB / 3 backups | ⚪ 不做 |

### 模块 7：认证与安全

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Basic Auth + Session cookie | HTTP API 双重认证 | 🔴 P0 |
| 默认凭据 admin/changeme | 首次安装默认账号 | 🔴 P0 |
| 密码修改 | 通过 dashboard 改密码，SHA-256 存 SQLite | 🟢 P2 |
| Token 加密 | Anthropic OAuth token 加密存 | ⚪ 不做 |
| SMTP 密码加密 | AES-256-GCM，key 从 admin 密码派生 | ⚪ 不做 |
| 参数化 SQL | 防注入 | ⚪ 不做 |
| 密钥 redact | .env 密钥不写日志 | ⚪ 不做 |
| VAPID 密钥自动生成 | ECDSA P-256 存数据库 | ⚪ 不做 |
| Web Push payload 加密 | RFC 8291 ECDH + HKDF + AES-128-GCM | ⚪ 不做 |

### 模块 8：通知系统（Beta）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Email 通知 | SMTP 发送告警邮件 | ⚪ 不做 |
| Web Push 通知 | VAPID 协议，浏览器推送 | ⚪ 不做 |
| Mac 阈值告警 | 后台采集成功后判断 95% / 100%，本地系统通知 | 🔴 P0 |
| Mac Reset 通知 | 按 provider `resetAt` 预排“即将刷新”通知 | 🔴 P0 |
| iOS Reset 通知 | Dashboard 成功同步后按最新 `resetAt` 预排 iOS 本地通知；设置页支持开关、提前时间和测试通知 | ✅ P1 |
| iOS 预测阈值 | 基于历史 burn rate 预排，明确标注 best-effort | 🟡 P1 |
| 模拟告警 | 设置页发送测试通知，验收权限与系统横幅 | 🔴 P0 |
| Per-quota 阈值覆盖 | 每个 quota 单独配阈值 | 🟢 P2 |

**边界**：本地通知按 [ADR-0008](../decisions/0008-local-first-notifications.md) 工作；Mac 本地事实事件和 iOS `resetAt` 预排均不依赖云端。无 APNs Relay 时，不承诺 App 未运行或离开局域网后的实时阈值提醒。实现契约见 [notifications.md](../architecture/notifications.md)。

### 模块 9：API Integrations（自埋点）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| JSONL 摄取 | tail `~/.legacy-collector/api-integrations/` 目录 | 🟢 P2 |
| Per-integration 跟踪 | token volume / 请求数 / 花费 / 趋势 | 🟢 P2 |
| 多 provider 累计 | 跨多个 API key 和 provider 累计用量 | 🟢 P2 |
| 健康检查 | 摄取状态、文件状态 API | 🟢 P2 |
| 保留期配置 | 默认 60 天，可配 | 🟢 P2 |

### 模块 10：Codex Auto Quota-Starter（Beta）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| 自动启动窗口 | 检测未启动的 5h/weekly 窗口，自动发送请求（~62 tokens / ping） | ⚪ 不做 |
| Per-window 配置 | Settings > Providers > Codex 控制 | ⚪ 不做 |
| 速率限制 | 5 pings / 4h / window | ⚪ 不做 |

**理由**：纯后端能力，iOS app 不涉及。

### 模块 11：Self-Update

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| CLI self-update | `legacy-collector update` 从 GitHub releases 更新 | ⚪ 不做 |
| Dashboard self-update | 顶部 footer badge 显示有可用更新 | ⚪ 不做 |
| Systemd 自动重启 | 检测到 systemd 后自动 restart 服务 | ⚪ 不做 |
| Standalone PID 重启 | spawn 新 binary，PID file 接管 | ⚪ 不做 |
| Magic bytes 校验 | ELF / Mach-O / PE 校验 | ⚪ 不做 |

### 模块 12：CLI

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| legacy-collector 命令 | start / stop / status / update / setup | ⚪ 不做 |
| 交互式 setup | `legacy-collector setup` 配置 API key | ⚪ 不做 |
| Foreground debug | `--debug` 输出 stdout | ⚪ 不做 |
| Test mode | `--test` 隔离 PID/log 文件 | ⚪ 不做 |

### 模块 13：监控集成

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Prometheus /metrics | 暴露 metrics 端点（Grafana / Alertmanager） | ⚪ 不做 |
| Bearer token 保护 | `legacy-collector_METRICS_TOKEN` 可选 | ⚪ 不做 |

### 模块 14：配置管理（后端）

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| .env 文件 | 加载 API key | ⚪ 不做 |
| 多 region | ZAI_REGION / MINIMAX_REGION (global / cn) | ⚪ 不做 |
| Auto-detect | Anthropic / Cursor / Codex 自动从系统凭据检测 | ⚪ 不做 |

### 模块 15：Codex Statusline

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Codex CLI 注入 | 在 Codex CLI 中显示 legacy-collector 数据 | ⚪ 不做 |

### 模块 16：Docker 部署

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| Distroless 镜像 | ~10-12 MB | ⚪ 不做 |
| Alpine 变体 | ~15 MB 含 shell | ⚪ 不做 |
| docker-compose | 一键启动 | ⚪ 不做 |
| 资源限制 | 64M 内存限制 + 日志轮转 | ⚪ 不做 |

### 模块 17：Antigravity 数据源切换

| 功能点 | 功能描述 | 优先级 |
|---|---|---|
| 数据源切换 | both / cli (agy) / ide，可在 Settings 切换 | 🟢 P2 |

---

## 4. QuotaPal iOS MVP 功能框架

### 4.1 MVP 范围（🔴 P0，6 项）

**目标**：1-2 周交付可演示版本，能登录 legacy-collector + 看 4 个核心 provider 的当前配额。

| # | 功能 | 数据源（legacy-collector endpoint） | iOS 端实现要点 |
|---|---|---|---|
| 1 | 登录（basic auth） | `/login` + Basic Auth header | 3 字段输入（Mac 地址 / 用户名 / 密码） |
| 2 | Provider 标签页 | `/api/providers/status` | 横向滚动 tab，4 个已配置 provider |
| 3 | 配额卡片（Anthropic） | `/api/current?provider=anthropic` | 列表卡片，多 quota |
| 4 | 配额卡片（Codex） | `/api/codex/usage` | 2 张卡（5h + Weekly） |
| 5 | 配额卡片（MiniMax） | `/api/minimax/current` | 2 张卡（general + video，每张 5h + 周） |
| 6 | 配额卡片（Cursor） | `/api/current?provider=cursor` | 列表卡片 |

**配额卡片展示字段**（P0 最小集）：
- provider name + icon
- quota name（如 "5-Hour Limit" / "Weekly"）
- utilization 百分比（带进度条）
- status badge（healthy / warning / critical）
- reset 倒计时（如 "4h 37m"）
- time until reset（仅展示，不做交互）

### 4.2 v1.0 范围（🟡 P1，~12 项）

**目标**：MVP 后立即追加，覆盖剩余 6 个 provider + 趋势图 + 多账号。

**新增 provider 卡片**：
- Synthetic 监控（`/api/current?provider=synthetic`）
- Z.ai 监控（`/api/current?provider=zai`）
- Cursor 监控（`/api/current?provider=cursor`，已在 P0，**提升 P1 质量**）
- OpenRouter / Gemini / Grok / Copilot 任选（看用户实际用哪些）

**新增视图**：
- Provider Detail 页：点卡片进入，看该 provider 的历史趋势
- Time-series 图（Chart.js 替代 → Swift Charts）：1h / 6h / 24h / 7d / 30d
- Insights 摘要：burn rate、跨 quota 比
- All 视图：所有 provider 并排
- Settings（查看 only）：显示当前 Mac 信息、版本号、Provider 列表

**多账号**：
- Codex 多账号（`/api/codex/accounts/usage`）
- MiniMax 多账号（`/api/minimax/accounts/usage`）

### 4.3 v2.0 范围（🟢 P2，~11 项）

**目标**：根据用户反馈决定优先级。

| 功能 | 备注 |
|---|---|
| 剩余 provider（Copilot / OpenRouter / Gemini / Grok / Antigravity） | 看实际使用频率 |
| Cycle Overview | 跨配额关联表 |
| Sessions 视图 | 历史 session |
| API Integrations 跟踪 | JSONL 自埋点 |
| 密码修改 | legacy-collector UI 能力，iOS 端可选 |
| Material 主题适配 | iOS 端根据系统设置自动切换 |
| Antigravity 数据源切换 | 显示当前数据源 |

### 4.4 不做清单（⚪，跨所有 legacy-collector 后端能力）

- Mac 菜单栏 app（用 legacy-collector web dashboard 替代）
- 无 APNs Relay 时，不把局域网能力宣传为跨网实时推送
- SMTP / Web Push（不复用 legacy-collector 浏览器通知栈）
- Multipeer / QR token 同步（不需要，legacy-collector 在 Mac 端管 token）
- Keychain 同步到 iCloud（OAuth token 不适合 iCloud 同步）
- Touch ID / Face ID 解锁（用户确认不做）
- iOS Widget（v3.0+ 再说）
- legacy-collector 自更新（iOS app 不更新 Mac daemon）
- 配置 legacy-collector（iOS app 只读，不能改 .env / 启停 daemon）

---

## 5. iOS 端数据源映射（legacy-collector endpoint → iOS 调用）

### 5.1 MVP 必须调用的 endpoint

| iOS 功能 | legacy-collector endpoint | 方法 | 鉴权 | 备注 |
|---|---|---|---|---|
| 登录 | `/login` 或 Basic Auth header | POST / Header | - | HTTP 401 = 凭据错 |
| Provider 列表（哪些已配） | `/api/providers/status` | GET | Basic Auth | 返回 enabled 状态 |
| Anthropic 当前配额 | `/api/current?provider=anthropic` | GET | Basic Auth | 走统一 endpoint |
| Codex 当前配额 | `/api/codex/usage` | GET | Basic Auth | 单独 endpoint，含 resetsAt |
| MiniMax 当前配额 | `/api/minimax/current` | GET | Basic Auth | 单独 endpoint |
| Cursor 当前配额 | `/api/current?provider=cursor` | GET | Basic Auth | 走统一 endpoint |

### 5.2 v1.0 新增调用

| iOS 功能 | legacy-collector endpoint | 方法 |
|---|---|---|
| 历史趋势（chart） | `/api/history?provider={x}&range=6h` | GET |
| Codex 多账号 | `/api/codex/accounts/usage` | GET |
| MiniMax 多账号 | `/api/minimax/accounts/usage` | GET |
| 平台/版本探测 | `/api/capabilities` | GET |
| 周期信息 | `/api/cycles?provider={x}` | GET |
| 摘要 | `/api/summary` | GET |

### 5.3 v2.0 后续

| iOS 功能 | legacy-collector endpoint |
|---|---|
| Insights | `/api/insights?provider={x}` |
| Cycle Overview | `/api/cycle-overview` |
| Sessions | `/api/sessions` |
| API Integrations | `/api/api-integrations/current` + `/history` + `/health` |
| 密码修改 | `PUT /api/password`（**⚠️ 改 legacy-collector 密码会破坏当前 iOS app 登录态，需要同步）** |
| Settings 读取 | `/api/settings` |

---

## 6. iOS 端技术选型（基于已确认决策）

| 项 | 选择 | 备注 |
|---|---|---|
| UI 框架 | SwiftUI | iOS 17+ |
| HTTP | URLSession (async/await) | 标准库 |
| JSON | Codable | 标准库 |
| 登录凭据存储 | iOS Keychain | 密码单独存（不存 OAuth token） |
| 网络发现 | 手动输入 IP / hostname | v1.0 再加 Bonjour 自动发现 |
| 鉴权 | Basic Auth（admin / 密码） | iOS app 存密码，无 FaceID |
| 设备 | iPhone only | iPad / Mac Catalyst 后做 |
| HTTPS | HTTP + ATS 豁免（同 WiFi） | 外网用 Cloudflare Tunnel 后做 |
| 刷新策略 | 进 app 拉一次 + 前台每 60s 轮询 | 用户可手动下拉刷新 |
| Bundle ID | `com.quotapal.app`（暂定） | 用户最终确定 |
| 产品显示名 | `QuotaPal` | EN + 中文 |
| 项目根 | `~/work/quotapal/` | 单仓库开源；0.10.0 为公开准备版 |

---

## 7. 明确不做的特性

| 类别 | 不做项 | 原因 |
|---|---|---|
| Mac 端 | 菜单栏 SwiftUI app | 用户确认不需要，用 legacy-collector web dashboard |
| iOS 端 | 后台连续轮询或秒级阈值通知承诺 | iOS 后台调度与本地网络均不保证持续运行 |
| iOS 端 | Touch ID / Face ID | 用户确认不需要 |
| iOS 端 | 多 Mac 实例切换 | v1.0 单实例优先 |
| iOS 端 | Keychain iCloud 同步 | 安全风险，OAuth token 不适合同步 |
| iOS 端 | iOS Widget | v3.0+ 再说 |
| iOS 端 | 配置 legacy-collector daemon | iOS app 只读，不改 daemon 状态 |
| iOS 端 | 改 legacy-collector 密码 | 改完会破坏当前 iOS app 登录态，需谨慎 |

---

## 8. 下一步

### 8.1 立即可做（30 分钟）

1. 查 QuotaPal 商标 / GitHub / App Store 同名（避免后期重命名）
2. 从 `~/work/legacy-collector/internal/web/` 完整提取 API spec 到 `docs/architecture/api-spec.md`
3. 设计 Swift 数据模型（从 legacy-collector JSON 响应推导）

### 8.2 MVP 第 1 周（5 天）

1. **Day 1**：Xcode 项目创建（iOS app target）+ 目录结构
2. **Day 2**：`legacy-collectorClient.swift` HTTP client（async/await + Basic Auth）
3. **Day 3**：4 个 provider 的 Swift models（Anthropic / Codex / MiniMax / Cursor）
4. **Day 4**：`LoginView` + Keychain 存密码
5. **Day 5**：`DashboardView` + 4 张 provider 卡片

### 8.3 MVP 第 2 周（5 天）

6. **Day 6-7**：`ProviderDetailView` + Swift Charts 趋势图
7. **Day 8-9**：手动下拉刷新 + 前台 60s 自动轮询
8. **Day 10**：找 5 个朋友 TestFlight 内测

### 8.4 文档演进

| 文档 | 状态 | 备注 |
|---|---|---|
| `docs/legacy-collector-feature-list.md` | ✅ 本文档 | MVP 基础 |
| `docs/architecture/api-spec.md` | ⏳ 待写 | 从 legacy-collector 源码提取 endpoint 详细 spec |
| `docs/architecture.md` | ⏳ 待写 | iOS app 架构、目录结构、模块划分 |
| `docs/CHANGELOG.md` | ⏳ 待写 | 版本变更记录 |

---

## 附录：legacy-collector 完整 API 端点列表（从源码提取）

```
认证：       /login  /logout  /api/password
Provider：   /api/providers
            /api/providers/status
            /api/providers/toggle
            /api/providers/reload
通用 quota： /api/current         ← 所有 provider 一起返回（?provider= 过滤）
            /api/history         ← 历史
            /api/cycles          ← 周期信息
            /api/summary         ← 摘要
            /api/capabilities    ← 平台/版本/menubar 状态
            /api/insights        ← 趋势分析
            /api/cycle-overview
            /api/logging-history
            /api/sessions
菜单栏：     /api/menubar/summary
            /api/menubar/preferences
            /api/menubar/refresh
            /api/menubar/test
Codex：     /api/codex/profiles        ← 多账号列表
            /api/codex/usage           ← Codex quota
            /api/codex/accounts/usage  ← Codex 多账号
MiniMax：   /api/minimax/current
            /api/minimax/history
            /api/minimax/cycles
            /api/minimax/insights
            /api/minimax/accounts
            /api/minimax/accounts/usage
API 自埋点： /api/api-integrations/current
            /api/api-integrations/history
            /api/api-integrations/health
告警：      /api/alerts
            /api/alerts/dismiss
            /api/alerts/dismiss-all
            /api/alerts/simulate
设置：      /api/settings
            /api/settings/smtp/test
更新：      /api/update/check
            /api/update/apply
推送：      /api/push/vapid
            /api/push/subscribe
            /api/push/test
```

**MVP 实际只用 6 个**：
1. `/api/providers/status`
2. `/api/current`（Anthropic + Cursor 用 ?provider= 过滤）
3. `/api/codex/usage`
4. `/api/minimax/current`

---

**END OF DOCUMENT**
