# ⚠️ 已废弃：早期第三方架构调研

> ⚠️ 这是 2026-06-21 的调研快照。涉及 Pro、云端 agent 或发布顺序的旧提案已被 ADR-0012/0013 取代；当前版本范围以 [open-source-release-plan.md](../product/open-source-release-plan.md) 为准。

| 项 | 值 |
|---|---|
| 调研对象 | legacy-collector v2.12.5（Go 实现） |
| 文档用途 | **qp macOS 端开发优先级决策依据**，非 legacy-collector 使用手册 |
| 视角 | 框架 / 思路级，不涉及源码细节 |
| 与已有文档关系 | 与 `legacy-collector-features.md`（iOS 视角的功能盘点）互补：本文聚焦 macOS 端要继承哪些架构能力 |
| 最后更新 | 2026-06-21 |

> **使用方式**：每章末尾的"qp 决策"是判断的落点。开发到对应阶段时再回这里取结论；如果结论已经过时，先更新本文再动手。

---

## 目录

- [0. 一句话定位差异](#0-一句话定位差异)
- [1. 整体架构与数据流](#1-整体架构与数据流)
- [2. Provider 采集层](#2-provider-采集层)
- [3. 存储与历史数据](#3-存储与历史数据)
- [4. 后台运行 / 系统集成](#4-后台运行--系统集成)
- [5. 对外接口](#5-对外接口)
- [6. 通知体系](#6-通知体系)
- [7. 配额计算 / Insights](#7-配额计算--insights)
- [8. UI 与展示](#8-ui-与展示)
- [9. 跨能力清单（边界）](#9-跨能力清单边界)
- [10. 服务端配置下发](#10-服务端配置下发)
- [11. 错误展示规范](#11-错误展示规范)
- [12. qp 下一步建议（优先级表）](#12-qp-下一步建议优先级表)
- [13. 待澄清问题](#13-待澄清问题)

---

## 0. 一句话定位差异

| | legacy-collector | qp |
|---|---|---|
| 形态 | 跨平台后台 agent + 本地 web dashboard + macOS menubar 伴生 | macOS 原生 app（Swift）+ iOS app，Mac 端兼做本机数据源/HTTP server |
| 实现 | Go 单二进制 | Swift（Mac + iOS） |
| 主要面向 | 在本机看 dashboard 的开发者 | 在手机上看的开发者（Mac 是"采集+中转"角色） |
| 多设备 | 没有，单机使用 | iOS ↔ Mac 是核心场景；未来 Pro 引入云端 |

**关键含义**：legacy-collector 的功能里，越靠近"采集 / 配额计算 / 存储"的越值得抄，越靠近"web UI / PWA / 邮件推送"的越要重新评估——qp 的展示在 iOS。

---

## 1. 整体架构与数据流

```
[Provider API / 本地凭证文件 / 本地日志]
        ↓
   [Per-Provider Agent]（独立轮询循环，可启停）
        ↓
   [SQLite Store]（按 provider 分表 + migration）
        ↓
   ┌──────────────┬──────────────┬─────────────┐
   [Mac SwiftUI UI] [Menubar 伴生]  [HTTP API → iOS]
```

要点：

- **每个 provider 一个 Agent**，独立轮询、独立失败、独立配置；通过统一的 manager 注册/启停
- **Agent ↔ Store ↔ UI 三层解耦**：Agent 只管"拿数+写入"，UI/HTTP API 只读 SQLite，互不依赖
- **会话（Session）是横切概念**：每次 agent 跑一段时间形成一个 session，用来切分"这段时间内 peak 用量"
- **轮询区间是 provider 级配置**，不是全局 tick

### 1.1 Pro 形态预埋（重要）

Pro 形态是**云端独立 agent + 同步到 iOS**，**Mac agent 不参与**。两者算法/schema 必须一致，否则用户升 Pro 看到不同数据。

**v1 必须预埋的 5 个边界点**（不预埋未来重写代价大）：

| 预埋点 | v1 做什么 | 未来云端做什么 | 不预埋的代价 |
|---|---|---|---|
| Provider 抽象 | Swift protocol + 每 provider 一个实现 | 同一份 spec 在云端用别的语言重写 | 行为不一致 |
| API response schema | Mac HTTP server 返这套 schema | 云端返一样的 schema | iOS 要写两套客户端 |
| 凭证存储抽象 | `CredentialStore` 接口（Mac 走 Keychain） | 云端走 KMS | 升 Pro 要重输 |
| iOS base URL 可切 | 配对成功后从 Mac IP 解析 | 配对成功后改成云端域名 | iOS 要发新版才能转 Pro |
| iOS 端不区分数据源 | UI/缓存只认 server response | 同上 | UI 要重写 |

**v1 明确不做（防止 over-engineering）**：

- ❌ 写云端 stub 代码
- ❌ 协议里塞 `isCloud` 标志位
- ❌ 双写（Mac + 云）
- ❌ provider 凭证导入导出

**判断标准**：让免费版长出来的代码，未来加云端就是"多写一份 provider 实现 + 多搭一台服务器"，不动 iOS 也不动 Mac，就算预埋成功。

---

## 2. Provider 采集层

### 2.1 通用 contract

legacy-collector 抽象的 provider 模式，qp 应当一并继承：

1. **凭证发现**：env → 本地凭证文件 → keychain 的回退链
2. **凭证刷新**：OAuth provider 在运行时再读 auth 文件，token 轮换无需重启
3. **轮询循环**：固定 interval，失败重试，可被"polling check"短路
4. **动态配额建模**：不预设字段，provider API 回什么存什么
5. **写入 store**：每次 poll 一条历史记录，非覆盖

### 2.2 Claude Code 凭证冲突避免

legacy-collector 遇到过且专门处理了的硬约束：**qp agent 在 Mac 上和 Claude Code 共存，刷新 token 会用废 CC 的 refresh token**（refresh token 一次性消耗）。

legacy-collector 的做法：刷新 token 前先检查 `IsClaudeCodeRunning()`，CC 正在跑就不刷。

**qp 决策**：**必抄**。这是和 legacy-collector 共存或继承时绕不开的底线，写进 §2 共用代码。

### 2.3 轮询失败 / 退避策略

**legacy-collector 策略（分两层、不统一）**：

- **通用层**：标准 ticker，**不退避**——失败下个 tick 重试
- **Anthropic 专门处理**：
  - Provider /usage 端点 429 → **token-refresh-bypass**（每个新 access token 都有独立限流窗口）
  - OAuth /refresh 端点 429 → 指数退避（5min 起、翻倍、6h 封顶、5 次进长期 backoff）

**qp 策略**：

- 通用轮询失败：**不退避**，下个 tick 重试（抄 legacy-collector）
- 被限流（429）：**指数退避**（60s → 120 → 300 → 600 封顶）
- 凭证失效（401）：**完全停止轮询 + 通知 iOS 重新登录**，不重试
- **不抄 refresh-bypass 黑魔法**——工程负债大于收益，v1 默认 60s 轮询不会撞限流；遇到投诉再做

### 2.4 首批 provider 适配

**先说清"借鉴 legacy-collector"到底借什么**——不是把 Go 代码搬成 Swift（语言不同、无法直接复用），而是借 legacy-collector 逆向出来的领域知识，按价值分四档：

| 借鉴维度 | 价值 | 不借鉴的代价 |
|---|---|---|
| **Endpoint URL + 鉴权流程** | ★★★★★ | 重新逆向 Anthropic `/usage` / Codex 端点是好几天工程 |
| **Response 字段名 + 含义** | ★★★★ | 重新反推每个字段含义又是一遍调研 |
| **凭证发现回退顺序** | ★★★ | legacy-collector 总结的经验（env → 文件 → Keychain），照用 |
| **OAuth 刷新时序/状态机** | ★★ | 自行设计也行，有现成参照更稳 |
| 通用 agent / polling 模式 | ★ | 换谁设计都差不多，**自行设计**，不算借鉴 |

**一句话**：采用 legacy-collector 已验证的端点 + 字段含义（前两档是真正不可替代的价值），OAuth 状态机参照其设计，通用 agent 模式自行设计。

| Provider | v1 状态 | 采用 legacy-collector 已验证的部分 | qp 特别处理 |
|---|---|---|---|
| **Anthropic** | P0 | 端点 + 字段含义、凭证发现链、OAuth 刷新时序、动态配额建模 | OAuth 退避照做，**不抄 refresh-bypass**；和 CC 共存检查必做 |
| **Codex** | P0 | 端点 + 字段含义、OAuth 凭证刷新、cycle 识别 | 做基础 OAuth 退避；**不抄** auto quota-starter（hack） |

其余 provider 按 §2.5 清单按需推进。

### 2.5 legacy-collector 已适配 provider 参考菜单

这张表是 **v1 之后挑 P1/P2 时的参考菜单**，列出 legacy-collector 已做的 provider、关键技术点、qp 借鉴建议：

| Provider | legacy-collector 数据源 | 凭证模型 | legacy-collector 特殊机制 | qp 优先级 | 借鉴注意点 |
|---|---|---|---|---|---|
| **Anthropic** | `/api/oauth/usage` | OAuth（Keychain / `~/.claude/.credentials.json`） | 动态配额、refresh-bypass、auto-refresh | 🔴 P0 | 见 §2.4 |
| **Codex** | `chatgpt.com/backend-api/wham/usage` | OAuth（`~/.codex/auth.json`） | 多账号、auto quota-starter | 🔴 P0 | 多账号 v2.0；不做 starter |
| **GitHub Copilot** | Copilot 内部 API | GitHub PAT (`copilot` scope) | 月度重置识别 | 🟡 P1 | API 未公开，注意脆弱性 |
| **Synthetic** | `/v2/quotas` | API key | subscription/search/tool-call 三档 | 🟡 P1 | 直接照抄 |
| **Z.ai** | `/monitor/usage/quota/limit` | API key | token/time/tool-call 三档 | 🟡 P1 | 直接照抄 |
| **MiniMax** | MiniMax API | API key | 多模型共享池、5h 滚动、多账号 | 🟡 P1 | 共享池模型有参考价值 |
| **OpenRouter** | auth key endpoint | API key | 日/周/月花费 | 🟡 P1 | 支出维度新增 |
| **Gemini CLI** | Gemini CLI API | OAuth | 24h 重置、按模型分桶 | 🟢 P2 | OAuth 流程复杂 |
| **Cursor** | Cursor API | Cursor Desktop SQLite + Keychain | OAuth 刷新、个人/团队/企业 | 🟢 P2 | 凭证发现复杂 |
| **Grok** | `~/.grok/auth.json` + RPC + gRPC-web probe | 本地 auth 文件 | 三种采集源 | 🟢 P2 | 三源协调成本高 |
| **Antigravity** | IDE 探针 + `agy` CLI（双源） | 本地探针 | 多模型分组、双源融合 | ⚪ 不做 | 太定制 |
| **API Integrations** | 用户塞 JSONL | 无 | 自定义 telemetry | ⚪ 不做 | qp scope 外 |

**读法**：P0 是 v1 必做；P1 是 v1.0 内陆续加；P2 是 v2.0 看用户呼声；⚪不做的不要被 legacy-collector README 带偏。

### qp 决策汇总

- P0：Provider contract 抽象 + Anthropic + Codex（含 CC 凭证冲突避免）
- P0：动态配额建模（JSON column 或 key-value 行）
- P1：按 §2.5 表推进
- P2：长尾 provider 按用户呼声排

---

## 3. 存储与历史数据

### 3.1 三层数据模型

legacy-collector 单个本地 SQLite（WAL），按 provider 分表 + migration。

- **原始 sample**：每次 poll 的快照，最细粒度
- **Cycle**：自动识别的重置周期（5h / 7d / monthly）
- **Session**：进程级会话，跨 cycle 但只在本次运行内有效
- **聚合视图**：burn rate / projection / 跨配额相关性，从前三者算出来

**qp 决策**：
- P0：原始 sample + cycle 两层
- 暂不做：Session 概念意义不如 legacy-collector（qp 是后台常驻）
- 聚合视图**算在 Mac 端**，iOS 拿现成结果

### 3.2 iOS 缓存策略

**架构原则**：Mac/云端是真相之源，iOS 只缓存当前 cycle 快照 + 最近 24h 趋势点（几 KB 量级）。

**超时降级**（永不主动删，下次拉到新数据自动覆盖）：

| 数据 age | 展示状态 |
|---|---|
| < 30 分钟 | 正常 |
| 30 分钟 – 6 小时 | 卡片变灰 + "X 小时前更新" |
| > 6 小时 | 卡片仍展示，但 **隐藏 burn rate 和 reset countdown**（基于过时数据反而误导） |

iOS 端永远存最近一次成功拉到的 snapshot，离线进入 app 也能看到上次状态。

### 3.3 历史数据保留

- legacy-collector 主流数据**永不删除**（小行 + 频率低，单 provider 一年约 50–80 MB SQLite，本地 hold 得住）
- **qp 决策**：照搬 legacy-collector，v1 不做 retention；错误日志 / 失败 sample 保留 30 天

---

## 4. 后台运行 / 系统集成

### 4.1 后台 agent 独立于 UI

后台 agent 用 `SMAppService` 注册 Login Item（macOS 13+ 标准），**不依赖菜单栏存在**。菜单栏只是 UI 表现之一。

### 4.2 用户可见入口（两档）

| 模式 | 菜单栏 | Dock | 重新打开方式 |
|---|---|---|---|
| **默认** | 显示 | 隐藏 | 点菜单栏图标 |
| **极简（设置里勾）** | 隐藏 | 显示 | 点 Dock 图标 / Spotlight 启动 |

永远至少留一个入口（菜单栏 OR Dock），**不存在两个都没**的状态。"全无头"留到 v2。

### 4.3 Mac 睡眠 / 唤醒

legacy-collector 用标准 ticker，**不处理**——睡眠期间 sample 缺失，唤醒后下次 tick 才拉。

**qp 决策**：和 legacy-collector 一致不专门处理。**唯一例外**：用户睡眠 12h 后唤醒打开 app，应该立即触发一次 poll，不要等下个 tick——让用户第一眼看到的就是新数据。

### qp 决策汇总

- P0：开机自启 + 菜单栏 + Dock 两档模式
- P1：CLI 子命令（status/stop/restart，排障用）
- 不抄：legacy-collector 的 launch agent plist 复杂细节（Swift 用 `SMAppService` 更简单）

---

## 5. 对外接口

### 5.1 鉴权（独立子节）

**配对码 + bearer token + 设备表**，**不抄 legacy-collector 的用户名/密码方案**（场景错配：legacy-collector 是浏览器多人共享，qp 是私人设备配对）。

**配对流程**（约 50–80 行代码）：

```
Mac:  生成 6 位随机码 + 二维码 → 显示 → 等 5 分钟
iOS:  扫码 / 输码 → POST /pair {code, deviceName, deviceId}
Mac:  比对 code → 生成 token → 写设备表 → 返回 token
iOS:  存 Keychain → 后续请求带 Authorization: Bearer
```

**设备表（Mac 端 SQLite）**：

```
device_id | device_name        | token_hash | paired_at  | last_seen
----------+--------------------+------------+------------+------------
abc...    | turbo's iPhone 15  | sha256(..) | 2026-06-21 | 2026-06-21
```

只存 token 的 hash。Mac 设置 UI 提供"踢出"按钮 = 删表中那行。

**Keychain 注意**：iOS 存 token 时 `kSecAttrSynchronizable=false` 禁用 iCloud 同步，避免新 iPhone 自动恢复出"未授权配对"。

**失效场景处理**：

| 场景 | 处理 |
|---|---|
| Mac 重装 | 表没了 → iOS 收 401 → 引导重新配对 |
| 用户在 Mac 设置里踢出 | 同上 |
| iOS "忘记此 Mac" | iOS Keychain 删 token |
| token 想轮换（v2） | Mac"重置所有 token" → 全设备失效 |

### 5.2 网络发现（三层兜底）

| 阶段 | 用什么 | 说明 |
|---|---|---|
| **首次配对** | 二维码携带 host+port+code+fingerprint | Mac 选当前活跃网卡的 IP（优先 Wi-Fi → 以太网；排除 link-local / utun）。无可用 LAN IP 时填 `<device-name>.local`，靠 Bonjour 解析 |
| **日常使用** | Bonjour 解析 `<device-name>.local` | 适应 IP 漂移（换 Wi-Fi、重启路由器） |
| **Bonjour 失败** | 退回到二维码记录的 IP | 缓存兜底 |

三层都失败说明网络环境太特殊，提示用户重新扫码。**v1 不做手输 IP**。

### 5.3 绑定地址与暴露面

- Mac HTTP server 绑 `0.0.0.0`（必须，否则 iOS 访问不到）
- **强制 token 鉴权**——这是底线，任何未带 token 的请求一律 401
- 默认拒绝同 LAN 未配对设备（设备表里没记录就 401）
- 暴露的接口都是只读（GET）+ 配对（POST /pair）；**没有写入或控制接口**

### 5.4 API 形态

- 走纯 JSON，schema 单独 review（参见 `api-spec.md`）
- API response 带 `serverVersion` 字段，便于版本兼容判断
- response 每条配额数据带 `lastUpdatedAt` + `ageSeconds` + `isStale`——参考 legacy-collector 的最朴素做法，不区分错误原因
- **不暴露**：legacy-collector 的 Prometheus `/metrics` 不做（开发者用户少）

### qp 决策汇总

- P0：§5.1–§5.3 + 纯 JSON API
- P1：API 兼容性版本号机制
- 不做：Prometheus、密码登录、用户管理

---

## 6. 通知体系

legacy-collector 做了：邮件（SMTP，密码 AES-GCM 加密）+ Web Push（VAPID） + 阈值（warning/critical） + 每配额阈值覆盖。这套对 qp 不直接复用——qp 走原生通知通道。

**本节覆盖 ADR-0005 的"v1 不做通知"**：v1 做通知，但**全部走纯本地，不引入服务端**。

### 6.1 核心区分：先预测后预埋 vs 先反应后通知

iOS 硬约束：**App 无法在后台可靠地实时检测"额度到 100%"**（后台执行预算极低，系统决定）。所以两种思路：

| 思路 | 机制 | 能否不靠服务端 |
|---|---|---|
| **先反应后通知**（事件驱动） | 等额度真到阈值 → 再发通知 | ❌ 需设备那一刻醒着 = 需 push |
| **先预测后预埋**（时间驱动） | Mac 算出"预计 X 点到阈值" → iOS 用 `UNCalendarNotificationTrigger` 把通知**定时**在 X 点 | ✅ App 关着到点也会响 |

qp v1 走**先预测后预埋**。

### 6.2 哪些通知能纯本地做

| 通知类型 | 时间确定性 | 纯本地可行性 |
|---|---|---|
| Cycle 重置了 / 即将重置 | ✅ reset 时间 API 直接给 | ✅✅ 完美，零服务端，精确 |
| 按当前速率预计到阈值 | ⚠️ 预测值会变 | ✅ best-effort（可能误报/漏报） |
| 真实时刻精确到阈值 | ❌ 需实时检测 | ❌ 需服务端 |

**重置类通知**纯本地是精确的；**阈值类通知**纯本地是尽力而为。

### 6.3 压低误报/漏报的三个补丁（都不需服务端）

1. **每次同步重排**：App 进前台 / 下拉刷新时，取消旧预测通知，用最新 burn rate 重新预埋
2. **BGAppRefresh 兜底**：系统偶发唤醒 App 时，若能连到 Mac 就重新同步+重排（**仅在 iOS 能连到 Mac 时有效** = 同一局域网）
3. **保守预测**：宁可早报不可晚报——预测撞墙 14:30 就把通知排 14:00，宁可虚惊不要迟到

### 6.4 分阶段

| 阶段 | 方案 | 覆盖 | 局限 |
|---|---|---|---|
| **v1（纯本地）** | Mac 本地通知（UNUserNotificationCenter）+ iOS 定时本地通知（预测+预埋+三补丁） | 重置通知精确；阈值通知在"常开 app + 在家"够用 | 出门在外 + 长期不开 app 时阈值预警可能不准 |
| **P2（服务端）** | qp push proxy → APNs | 任何网络、实时精确 | 需服务端（见 §1.1 Pro 形态一并出现） |

**关键认知**：P2 服务端不是"补做通知"，而是把已有本地通知**升级成精确 + 随地可达**。

### 6.5 触发逻辑（Mac agent 是事件源）

- 阈值默认 warning 80% / critical 95%，每配额可覆盖
- Cycle 重置时可选触发"已重置"通知
- 用户可勾选每个事件类型推到 iOS / Mac / 两者
- **结构预留**：store 里加 threshold 字段、Agent 产 cycle 事件——P2 接服务端时无需改数据层

**诚实标注的局限**：阈值类通知 v1 是预测式 best-effort，不保证精确；重置类通知 v1 即精确。

**不抄**：SMTP / Web Push / AES-GCM 密码加密。

---

## 7. 配额计算 / Insights

### 7.1 Cycle 识别

**问题背景**：Claude Code 的配额是"滚动窗口"——5h / 7d / monthly 三种。每个窗口有"起点 / 终点 / 当前用了多少"三要素，这三要素叫一个 **cycle**。

**数据来源分两种**：

- **provider 直接给 reset 时间**（Anthropic、Codex 等大多数）→ 直接用
- **provider 不给** → 算法看历史 sample 推断"用量从 80% 跳到 5% 那一刻就是开窗时刻"——**推断式 cycle 识别**

**qp 决策**：
- P0：直接拿 reset 时间这部分（覆盖 Anthropic、Codex）
- **推断式 cycle 识别作为 backlog 记录**，不上主优先级表——等遇到不给 reset 时间的 provider 真需求再做

### 7.2 Reset countdown（重置倒计时）

**最简单的功能，但用户感知最强**——legacy-collector 用户最常截图分享的就是这个。

```
5-Hour Window
██████████░░░░░░░░  56%
↻ Resets in 1h 47m
```

实现：`resetsAt - now` 格式化，几行代码。数据可以 stale（即使 6h 没更新，已知 reset 时间还是可以算）。

**qp 决策**：P0，越早做越好。

### 7.3 Burn rate（消耗速率 / 撞墙预测）

回答"按你现在的速度，会不会在 cycle 结束前用完"——这是用户**留下来**的核心理由。

```
5-Hour Window
██████████████░░░  78%
↻ Resets in 1h 47m
🔥 Burn rate: 12%/h → 撞墙：~30 分钟后  ⚠️
```

**算法（最简版）**：

```
current_rate = (now_util - util_30min_ago) / 0.5h    # %/小时
time_to_100 = (100 - now_util) / current_rate
projected_at_reset = now_util + current_rate * time_until_reset

if projected_at_reset > 100:
    show "撞墙：X 分钟后"  危险
elif projected_at_reset > 90:
    show "本 cycle 接近用完"  警告
else:
    show "正常"
```

**与 reset countdown 的区别**：countdown 是事实，burn rate 是预测；数据 stale 时 countdown 还能算，**burn rate 必须隐藏**（误导）。

**qp 决策**：P0，紧跟 reset countdown。

### 7.4 其他 insights

P0/P1 的 insights 收敛到 **reset countdown + burn rate** 两个核心，其余全部 P2（锦上添花，v1 应保持克制）：

- billing-period avg（账期平均）— P2
- variance / trend（方差/趋势）— P2
- 跨配额相关性（"1% weekly ≈ 24% of 5h"）— P2，实现复杂收益小

---

## 8. UI 与展示

legacy-collector 的 web dashboard / Chart.js / PWA 几乎不直接复用——qp 展示主战场在 iOS（SwiftUI）。

Mac 端 UI 限于：

- **菜单栏面板**（概览，~300px 宽）：当前最关键 3-4 张卡片 + reset 倒计时；瞄一眼就关
- **主窗口（dashboard）**：完整 provider 列表 + 历史图 + 设置；低频但详细
- 点菜单栏图标默认弹概览，概览底部"打开完整 dashboard"跳主窗口

**唯一值得参考**：legacy-collector 配额卡片的信息密度（用了多少 / 限额 / 倒计时 / burn rate 四要素同卡）——iOS 卡片可对齐这套布局。

---

## 9. 跨能力清单（边界）

**legacy-collector 现有但 qp 明确不做**：

- API Integrations（用户塞 JSONL）
- Prometheus metrics + Grafana
- 多账号（Codex/MiniMax）—— v1 单账号
- Codex auto quota-starter —— 太 hack
- 邮件 / Web Push
- 长尾 provider（按 §2.5 表挑）
- 多人/团队共享 dashboard
- 密码登录 / 用户管理
- Docker / 服务器部署

**qp 想做但 legacy-collector 没有**：

- iOS ↔ Mac 联动（设备发现、配对、增量同步）
- iOS 端展示密度优化（小屏、widget、灵动岛）
- **Pro 云端 agent**（数据采集脱离 Mac）

---

## 10. 服务端配置下发

legacy-collector **不做**——provider 编译进二进制。

**qp 期望**：服务端可下发 provider 配置（远程开关 / 改间隔 / 加文案），改动小的不用发版；改动大才发版。

**做哪一档**：

| 档位 | 能下发 | 难度 | qp 决策 |
|---|---|---|---|
| 配置下发 | provider 列表、endpoint URL、间隔、显示名、启用开关 | 简单 | P1 必做 |
| 解析规则下发 | response JSON path / 字段映射 | 中等 | v2 评估 |
| 代码下发 | provider 适配器代码 | 困难 + iOS/macOS 政策风险 | **永远不做** |

**实现细节**：

- Mac app 启动时拉 `providers.json`，缓存本地，下次启动用缓存（先用旧的再拉新的）
- 配置变更带**版本号 + 校验签名**（HTTPS 不够，防中间人篡改）
- 远程能力：关掉问题 provider / 调间隔 / 加文案 — **不**能远程定义新 provider 的采集逻辑

---

## 11. 错误展示规范

> **落地说明**：iOS 端**已有单 provider 的错误处理 UI 代码**。本节是**产品决策记录**（哪些错误归哪档），不是新发明一套 UI——展示形态**对齐 iOS 已有错误 UI 模式**，具体到开发时看现有代码再定。

按"用户能不能处理"分类，状态收敛成 3 档：

| 错误源 | 用户能否处理 | 状态档 |
|---|---|---|
| Mac 端没运行 / 不可达 | ✅ 启动 Mac app | `needs_action` (mac_disconnected) |
| Mac 端配对失效（401） | ✅ 重新配对 | `needs_action` (pairing_invalid) |
| Provider 凭证失效（401） | ✅ Claude Code 重新登录 | `needs_action` (provider_auth_failed) |
| Provider 限流（429） | ❌ 等 | `stale` |
| Provider 5xx | ❌ 等 | `stale` |
| 网络断开 / 超时 | 🤷 | `stale` |
| 解析失败 | ❌ 等发版 | `stale` + 后台上报 |

**三档语义**（展示形态对齐 iOS 现有实现）：
- `ok` — 正常
- `stale` — 数据过时，不区分原因（用户也帮不上忙）
- `needs_action` — 用户需要做事，sub_type 决定引导去向

设计意图：不要让用户陷入"5xx 是啥意思"的认知负担。

---

## 12. qp 下一步建议（优先级表）

按对 qp 价值排序，不是按 legacy-collector 实现顺序：

| 优先级 | 事项 | 关联章节 |
|---|---|---|
| **P0** | Provider contract 抽象（Swift protocol） + Anthropic、Codex 跑通 | §2.1–§2.4 |
| ✅ **P0** | Claude Code 凭证冲突避免（增量 2：statusline 桥接替代 API 竞争，见 [ADR-0009](../decisions/0009-claude-statusline-bridge.md)） | §2.2 |
| ✅ **P0** | 失败退避（增量 2：QuotaAgent 指数退避；429 refresh-bypass 推迟） | §2.3 |
| ✅ **P0** | SQLite store + migration，动态配额字段（GRDB；统一 `quota_sample` 表替代分表，见增量 1） | §3.1, §3.3 |
| ✅ **P0** | Mac 端从"HTTP server"升级为"采集 agent + HTTP server"两层（增量 1） | §1 |
| ✅ **P0** | Reset countdown（CountdownText 组件 + resetsAt，已贯通） | §7.2 |
| **P2** | Burn rate（消耗速率 + 撞墙预测；需历史样本，优先级下调） | §7.3 |
| **P0** | 开机自启 + 菜单栏 + Dock 两档入口 | §4 |
| **P0** | 鉴权（配对码 + token + 设备表 + Keychain 禁同步） | §5.1 |
| **P0** | 网络发现三层兜底（二维码 + Bonjour + 缓存 IP） | §5.2 |
| **P0** | API 形态：纯 JSON + `lastUpdatedAt`/`ageSeconds`/`isStale` | §5.4, §11 |
| **P0** | Pro 形态 5 个预埋点 | §1.1 |
| **P0** | Mac 本地通知（UNUserNotificationCenter） | §6.4 |
| **P1** | 凭证自动发现回退链（env → 文件 → keychain） | §2.1 |
| **P1** | Cycle 自动识别（直接拿 reset 时间这部分） | §7.1 |
| **P1** | iOS 定时本地通知（预测+预埋+三补丁，纯本地） | §6.1–§6.4 |
| **P1** | API 兼容性版本号机制 | §5.4 |
| **P1** | 服务端配置下发（providers.json） | §10 |
| **P1** | §2.5 表中 P1 provider | §2.5 |
| **P2** | 服务端 APNs push proxy（精确+随地，引入服务端） | §6.4 |
| **P2** | 长尾 provider、其他 insights（账期均值/方差/趋势/跨配额相关性）、CLI 子命令 | §2.5, §7.4, §4 |

---

## 13. 待澄清问题

**Backlog 记录**（v1 不上主优先级表，但要记着）：

- 推断式 cycle 识别（等遇到不给 reset 时间的 provider）
- 多账号支持（Codex / MiniMax 都有需求，v2 上）
- 服务端 APNs push proxy（P2，给阈值通知补"精确+随地可达"，引入服务端见 §1.1）
- token 轮换功能（v2 安全特性）

> **ADR 状态**：v1 通知方案（Mac 本地 + iOS 定时本地，§6）已正式立项为 [ADR-0008](../decisions/0008-local-first-notifications.md)，取代原 [ADR-0005](../decisions/0005-no-notifications.md)「不做通知」。

**真问题**（开发到对应阶段时回这里答）：

1. **新 provider 上线节奏**：发版 vs 服务端动态注册——已倾向"v1 配置下发为主，加 provider 还是发版"（§10），仍需确认实际发版节奏能否跟上 provider 变化
2. **iOS 端实时同步机制**：v1 用 30s 轮询；v1.5 上 SSE（Mac server push）；服务端 APNs 留 P2——是否接受这个分阶段
3. **数据落盘加密**：倾向"token 进 Keychain，usage 数据明文"（无敏感性）——和 legacy-collector 一致
4. **Mac wall clock 不准对 cycle 影响**：倾向不处理（系统 NTP 同步），仅作 backlog 记录
5. **Mac/iOS 版本兼容**：API 带 serverVersion；iOS 检测低版本提示升级；Mac 太新的字段 iOS 忽略——是否接受这个策略
6. **单账号 vs 多账号何时上**：v1 单账号确认能 cover 多少比例的目标用户？若 30%+ 是多账号用户，多账号要前提到 v1.5
