# CHANGELOG

> QuotaPal 项目变更记录。**只记录已完成的实质变更**，规划见 [docs/product/roadmap.md](./docs/product/roadmap.md)。

格式参考：[Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)

---

## [Unreleased]

### Added
- **凭据自动续期**：Claude 与 Codex 的 access token 过期或距到期不足 5 分钟时，自动用 refresh_token 换新并原子写回来源（Keychain `Claude Code-credentials` / `~/.codex/auth.json`），写回只更新 token 相关字段并保留其余键。对应工具未运行时也能保持配额同步。
- **采集失败原因分类**：`CollectFailureKind` 把失败归为 11 种技术成因并随文本一起落库（`provider_state.last_error_kind`，迁移 `v4`）；`CollectFailureDisplay` 再按「用户能做什么」折叠成五组对外展示。
- **通栏刻度进度条**：菜单栏紧凑卡改用带 0/50/90/100 刻度的通栏条，游标指示剩余量，替代原先右侧 60×4 填充小条。
- **三语界面**：支持英文、简体中文与繁體中文，默认跟随系统语言；切换即时生效，无需重启。文案集中在 `QuotaPalKit/Resources/*.lproj`，App target 共用同一份表，避免两个 bundle 各存一份、切换时只生效一半。
- **首次启动欢迎页**：菜单栏应用平时无窗口，首启若不主动弹窗用户便无从选择语言。新增独立窗口介绍功能并选择界面语言，仅在从未选过时出现。

### Changed
- **百分比口径改为剩余量**：面板显示剩余而非已用。数据层、SQLite 历史与通知账本仍存已用量，仅在 `CardMapping` 映射时反转，`DisplayStatus` 阈值与配色口径不变。
- **未配置 provider 不再进面板**：本机没有凭据的 provider 直接隐藏，不占「不可用」占位卡；配置了但采集失败的仍然展示，避免故障被静默隐藏。
- **面板高度自适应**：popover 在 180–640pt 之间随卡片数量收缩，不再固定 560。
- **紧凑卡卡面**：补上独立圆角卡面与描边，与设计稿一致。
- **额度展示名改在渲染时推导**：此前展示名在采集时定型并写入快照 JSON，切换语言后旧快照仍显示落库时的语言，历史样本也会因语言不同被当成两条不同的额度线。`GenericQuota` 增加可选 `windowSeconds` 随快照落库（Codex 的 `primary`/`secondary` 含义随套餐变化，只能靠窗口长度判定），展示名改由 `QuotaLabel` 按 `(name, windowSeconds)` 在渲染时推导；老快照缺该字段时回退落库文案，无需数据迁移。
- **设置页语言选择器接通真实机制**：原为预埋空壳，写的是自己的键且带 TODO 说明「需重建 NSApp 才能换 Bundle」，还列了并无译文的「日本語」，选了只会显示简体。

### Fixed
- **Claude / Codex 额度停止同步**：根因是凭据读取只读不刷新，access token 过期后 usage 接口返回 401。修复后实测由 401 恢复 200。
- **Codex 额度展示名错误**：展示名按 `rate_limit` 内位置硬编码，Plus 账号的 `primary_window` 实为 7 天窗口却被标成「5 小时额度」。改为按 `limit_window_seconds` 判定实际窗口。
- **失败卡只显示「暂不可用」**：原因在数据层存在却于建卡时被丢弃。现按分类显示「原因 · 操作提示」，暂时性故障只显示原因、不给做不到的提示。
- **失败卡被错标为「接口」**：判断计费类型的条件是「有无百分比额度」，采集失败自然没有，导致订阅型 provider 全被标成接口型。
- **Gemini 残留桩凭据被判为「需重新登录」**：一份已过期且无 refresh_token 的凭据从未生效过，改判为未登录，该 provider 随之隐藏。
- **MiniMax 占位符 key 被判为「key 类型不对」**：`sk-xxx` 一类文档占位符按未配置处理；真实但类型不对的 key 仍会提示。
- **Codex `last_refresh` 时间格式**：写回 `auth.json` 时对齐 Codex 自身的 ISO8601 小数秒形状。
- **刻度条绘制**：游标深色光环原用居中 `stroke` 会把 2pt 宽本体几乎吃光；角标在 328pt 条宽下 `90%` 与 `100%` 重叠。已改为外扩底衬并将角标缩至 8pt。
- **主额度排序在繁體下失效**：`CardMapping.isShortPeriod` 靠 `name.contains("小时")` 判断短周期，而繁體是「小時」。现同时匹配简体、繁體与英文三种写法。
- **移除硬编码的 Gemini OAuth client secret**：`GOCSPX-` 形态的 secret 属 GitHub Secret Scanning 内置识别模式，公开仓库推送会被拦截并触发 Google 侧吊销。改为仅从 `GEMINI_CLIENT_ID` / `GEMINI_CLIENT_SECRET` 读取。仓库密钥扫描规则同步补入 Google 凭据模式——原规则不覆盖，该 secret 才得以在源码里存续一个多月而扫描始终为绿。

---

## [1.0.0] - 2026-07-25

### Added
- **macOS 本地正式版**：本地采集、SQLite/WAL、菜单栏、可选 Dock 入口与本地通知组成可独立运行的 1.0 产品。
- **ADR-0015**：明确 1.0 公开源码和运行时只包含 macOS 本地能力；拆分前 iOS/LAN 实现保存在 `codex/v2-ios-lan-preview`。

### Changed
- **版本同步**：QuotaPalMac 更新为 `1.0.0 (11)`；README、路线图、发布清单、开发文档与 CI 同步为 macOS-only。
- **核心边界收敛**：`QuotaPalKit` 只保留本地模型、采集、映射、规则和 UI；`QuotaPalStore` 只负责 macOS SQLite。
- **图标工具**：`scripts/icon-render` 只生成 macOS AppIcon。
- **运行验收修复**：Dock 图标支持在 accessory/regular 模式间稳定切换；隐藏 Dock 后从 Finder/Spotlight 再次打开仍会恢复菜单栏面板。
- **陈旧数据提示**：超过 30 分钟的旧快照统一显示“暂无获取到”，并隐藏旧百分比与 reset 时间，避免把历史额度误认为当前数据。

### Removed
- 从 1.0 workspace 和源码移除 iOS target、Dashboard、Keychain LAN token 与本地提醒调度。
- 移除 LocalServer、配对、QR/匹配码、Bearer 鉴权、Bonjour、远程数据源与 API client。
- 移除 FlyingFox/FlyingSocks 依赖和配对表迁移。

---

## [0.10.0] - 2026-07-24

### Added
- **开源准备基线**：新增 Apache-2.0、NOTICE、第三方许可、贡献指南、安全政策、隐私说明与行为准则。
- **GitHub 协作面**：新增 CI、Issue/PR 模板、当前文件仓库卫生检查和完整 Git 历史敏感信息扫描脚本。
- **三阶段发布列车**：新增 ADR-0013 与正式方案，统一为 1.0 Mac 本地、2.0 iOS 局域网、3.0 CloudKit/APNs。
- **QuotaPal 自有 API 命名**：新增 ADR-0014，公开协议统一称为 QuotaPal Local API；早期第三方调研移入归档。
- **公开构建配置示例**：新增 `Config/Local.xcconfig.example`，说明签名、Bundle ID 与未来 CloudKit 配置边界。
- **MiniMax 本地配置凭据发现**：MiniMax collector 在 `MINIMAX_API_KEY` 之外，会尝试读取 `~/.minimax/config.yaml` / `~/.mavis/config.yaml` 的 `provider.minimax.options.apiKey`；仅当该 key 看起来是 Coding Plan key（`sk-cp...`）时用于 quota endpoint，并根据 `baseURL` 推断 `global` / `cn` 区域。
- **macOS 本地额度通知（第一增量）**：设置页可主动开启 95% 接近上限、100% 达到上限与 reset 前 5/15/30/60 分钟提醒；通知由成功采集快照驱动，使用 SQLite 事件账本跨轮询/重启去重，默认关闭且不上传额度数据。
- **iOS 通知设置与刷新提醒**：Dashboard 新增通知设置入口，支持总开关、reset 前 5/15/30/60 分钟提醒与测试通知；每次成功同步额度后按最新 `resetAt` 重排本地通知，默认关闭，不承诺无 APNs 时的后台实时额度耗尽提醒。

### Fixed
- **Swift 6 并发兼容**：通知偏好读取标记为非主线程隔离，消除 iOS 公共构建中的 actor isolation 警告。
- **MiniMax Token Plan 额度采集**：额度请求从已要求网页 Cookie 的旧 `/v1/api/openplatform/coding_plan/remains` 迁移到 Bearer key 可用的 `/v1/token_plan/remains`；兼容 `data.model_remains`、旧裸 `model_remains` 与共享池 `used/total/usage_percent` 响应，统一把 MiniMax 的 `usage_percent`（剩余百分比）转换为已用百分比。
- **MiniMax 错误与凭据边界**：环境变量和本地配置均要求 Token Plan `sk-cp...` key；上游 `base_resp.status_msg` 会写入 provider 状态，区分无有效套餐、鉴权失败和响应格式变化。

### Changed
- **公开 Xcode 基线**：移除个人 Development Team 和 `turbo.*` App Bundle ID；默认改为可替换的 `dev.quotapal.ios` / `dev.quotapal.macos`。
- **Swift 公共 API 重命名**：网络层迁移为 `QuotaPalAPIClient`、`QuotaPalRemoteDataSource`、`QuotaPalAPIError` 与 `quotaPalEncoder/Decoder`；移除旧 Basic Auth 调试入口和旧运行时标识。
- **依赖可复现**：根 workspace 锁定 FlyingFox 0.26.2 与 GRDB 6.29.3。
- **版本同步**：iOS/macOS `MARKETING_VERSION` 升至 `0.10.0`，build number 升至 `10`，LocalServer 继续从 macOS Bundle 上报版本。
- **文档口径收敛**：README、产品、架构、版本、路线图与发布清单统一为开源三阶段范围，清除“暂不上 GitHub”“iOS 是 v1”“Cloud BFF 已定”等旧结论。

---

## [0.9.4] - 2026-06-23

### Changed
- **图标规范落地（claude_design《QuotaPal 图标规范》v0.4.0）**：iOS / macOS App Icon 与 macOS 菜单栏图标统一为「额度环 + 收口尾」标识的**挖空实底盘 Q**——实心圆盘 r46 镂空额度环（cx50 cy49 r30 描边11）与收口尾（50,49→76,75 线宽12 圆头），全端共用同一图形。
- **iOS App Icon 深色档**：新增深蓝渐变底（`#243150→#162041→#0C1124`）深色版本；浅色档维持蓝阶渐变（`#6C9BFF→#4F7AE6→#3A63C8`）。
- **macOS 菜单栏图标**：由代码实时渲染改为 Asset Catalog 模板 imageset（`MenubarIcon`，16/32/48 黑色 + Alpha），系统按菜单栏明暗自动反色。
- 图标资产由 `scripts/icon-render`（SwiftUI ImageRenderer）按规范几何统一重渲染：iOS 母版直角输出交系统遮罩超椭圆圆角，macOS 走 squircle。

---

## [0.9.3] - 2026-06-23

### Added
- **Provider collectors 扩展**：按现有 `LocalCollector -> ProviderSnapshotResponse -> Store -> LocalServer` 链路新增 Kimi、Cursor、MiniMax、Gemini 本地采集器，不新增公共数据模型形状。
- **本机凭据读取/刷新**：Kimi `~/.kimi-code/credentials/kimi-code.json`、Cursor state.vscdb/Keychain、Gemini `~/.gemini/oauth_creds.json`、MiniMax `MINIMAX_API_KEY`。
- **macOS Dock 双入口**：设置页「在 Dock 展示图标」实际切换 `.accessory` / `.regular`；Dock 点击展开菜单栏面板，面板为 `380 x 560` 紧凑布局。

### Changed
- 文档口径修正：Kimi 按 ADR-0006 归为 `kimi-code` OAuth 本机凭据 provider，不再归类为 Moonshot API key provider。

### Fixed
- **macOS Dock 点击行为**：Dock reopen 事件现在由 app 消费，并移除默认主窗口 scene，不再触发 SwiftUI 默认重开独立窗口，避免点击 Dock 图标时闪屏并弹主窗口。
- **版本源同步**：iOS/macOS `MARKETING_VERSION` 与 `/api/capabilities` 上报版本统一为 `0.9.3`；server version 改为从 macOS app Bundle 注入，不再沿用旧默认值。

---

## [0.9.2] - 2026-06-23

> Claude 数据新鲜度修复 P2：桥接自愈。参考 legacy-collector `bridgeCheckIntervalDefault`（30 分钟自检），解决用户重装 Claude Code 或手改 settings.json 误擦 qp snippet 后，statusline 数据长期停止更新、collector 被迫长期走 OAuth API 慢路径的问题。

> 方案 1.1（source 字段透出 + UI 时间戳）涉及 `CurrentResponse` 公共数据模型变动 + 双端 UI 改造，后续小版本单独处理。

### Added
- **`BridgeHealthAgent`**：QuotaPalKit 新增 30 分钟周期自检 Task，调 `ClaudeBridgeManager.status()`；状态非 `.installed` 即重装。`QuotaPalMacApp` 启动时与 `AgentManager` 同生命周期持有。失败仅记日志，不弹 UI，不阻塞主采集循环。

---

## [0.9.1] - 2026-06-23

> Claude 数据新鲜度修复 P1：代理环境兼容。本机用 anyrouter / ccproxy 等三方代理工具（写入 `ANTHROPIC_BASE_URL` + 占位 `PROXY_MANAGED` token）的用户，此前 OAuth API 兜底走不通 → 卡片显示空。本版本两件事：让 collector 读 `~/.claude/settings.json` 的 `env` 字段；占位 token 显式抛 `.proxyManaged` 错误并在 UI 透出说明。

### Added
- **`ClaudeCredentials` 读 `~/.claude/settings.json`**：解析 `env.ANTHROPIC_BASE_URL` 与 `env.ANTHROPIC_AUTH_TOKEN`，优先级高于 Keychain。GUI App 读不到 shell 环境变量，必须从 settings 文件取代理覆盖。
- **`LocalCredentialError.proxyManaged`**：`ANTHROPIC_AUTH_TOKEN == "PROXY_MANAGED"` 时抛出，提示用户「请保持 Claude Code 运行以更新配额数据」。UI 通过 `LoadState.failed` 显式渲染。

### Changed
- **`ClaudeUsageCollector` OAuth API URL 改用 `creds.baseURL`**：不再硬编码 `api.anthropic.com`。默认值不变，但代理用户可透传 `ANTHROPIC_BASE_URL` 把请求转给本地代理端口（如 `http://127.0.0.1:15721`）。

---

## [0.9.0] - 2026-06-23

> Claude 数据新鲜度修复 P0（参考 legacy-collector 设计）。解决三类用户可感知问题：(1) macOS 后台采集已更新但 UI 不刷新；(2) 数据采集失败时只显示空骨架，用户不知原因；(3) App 启动时 Claude 桥接装在 Agent 启动之后，首屏走 OAuth API 慢路径。

### Added
- **`QuotaStore.changes` 变更事件流**：协议层新增 `AsyncStream<Void>`，`GRDBQuotaStore` 每次 `recordSuccess` / `recordFailure` 写完都广播；macOS `DashboardScreen` 订阅该流，后台 Agent 写入新数据后 UI 自动 reload，无需手动刷新或重启 App。多消费者支持（主窗口 + MenuBarExtra 面板各订阅一份），订阅者退出时自动清理（`onTermination`）。
- **macOS Dashboard 三态加载（LoadState）**：把 `cards: [ProviderCardModel] + isLoading: Bool` 替换为 `loading / loaded(cards) / failed(message)`。区分「初次加载」「加载完成」「全部 provider 不可用」三种语义，失败态显式渲染原因 + 重试按钮，不再用空骨架掩盖。

### Fixed
- **macOS 启动时序**：`ClaudeBridgeManager.default.install()` 现在早于 `AgentManager.start()` 执行。先前桥接安装晚于 Agent 启动，首次 poll 时 statusline 文件尚未生成，会直接走 OAuth API 兜底路径（慢、易触发 429）。修正后首屏数据从最快的 statusline 路径来。
- **后台数据更新 UI 不刷新**：先前 `DashboardScreen.task` 仅在视图出现时调用一次 `load()`，MenuBarExtra 面板复用同一 view 不重新触发；后台 Agent 每 120s 拿到新数据写入 store，但 UI 仍停在旧帧。订阅 `store.changes` 后实时随写更新。

---

## [0.8] - 2026-06-22

> 跨端设计稿（《QuotaPal 跨端设计》）逐项审计修复。补齐双端 Logo「同源」、macOS 缺失的 App 图标，菜单栏品牌化，iOS 顶栏 / 浮层细节对齐，macOS 配对/设置改面板内子页。其中设置页因菜单栏面板的 vibrancy 限制，由原生 Form 回退为显式配色行。

### Added
- **QuotaPalKit `QuotaPalMark`**：品牌标（圆环+尾）从 iOS LoginView 私有定义提升为 Kit public 组件，双端共享（设计稿一致性「App / 菜单栏同源」）
- **macOS App 图标**：此前 macOS target 无 Assets.xcassets / 出厂空白图标。新建 `macos/QuotaPalMac/Assets.xcassets/AppIcon.appiconset`（mac idiom 10 档）+ `ASSETCATALOG_COMPILER_APPICON_NAME`
- **iOS Dashboard 顶栏「添加(+)」按钮**（设计稿 ⑤，蓝色调）：视觉补齐，本产品 provider 由 Mac 采集，点击留空待后续
- **macOS 子页返回按钮** `BackChevronButton`（设计稿 ③/④ ‹ 返回头）

### Changed
- **macOS 菜单栏图标**：通用 `gauge.with.dots.needle.50percent` → QuotaPalMark 模板图（`isTemplate`，随菜单栏明暗反色）（设计稿 macOS ①）
- **macOS 配对 / 设置**：独立 `.sheet` → 面板内 `route` 子页、从右滑入（设计稿「从右滑入子页」）。`PairingView` / `SettingsView` 改 `onBack` 注入
- **macOS SettingsView 回退原生 Form**：原生 `Form` 在菜单栏 `.window` 面板里依赖系统 vibrancy/激活态，非激活时整页对比度坍塌成黑（实测复现）。改用设计稿 ④ 显式配色行（白字 + `rgba(255,255,255,0.04)` 行底 + 40% 白分组标题），退出收进「关于」卡内。**有意回退 0.7(5g.3) 的 Form 化**——彼时是 sheet 语境，现为面板内嵌
- **iOS 匹配码浮层背景**：纯色底 → 透出淡化(0.32)+模糊连接页 hero + 0.4 黑遮罩（设计稿 ④）
- **App 图标 mac 档**：方形 → 圆角 squircle（macOS 不自动裁切，图需自带形状）

---

## [0.7] - 2026-06-22

> macOS 端控件原生化。把自定义视觉的开关 / 按钮 / 列表 / 分隔线换为 macOS 系统组件，对齐用户对 System Settings / Notes 等系统应用的肌肉记忆。iOS / Kit 零回归。

### Changed
- **macOS 字号语义化**（仅 `macos/QuotaPalMac/` 三个文件）：`.system(size: X[, weight:])` → `.body` / `.caption` / `.subheadline` / `.title3.bold()`。等宽数字保留 `.monospaced()`（设计要求）。**Kit 内 DS.Font 不动**（iOS 共享 token、品牌字号锁定）
- **macOS popover 顶栏圆点** `Circle().fill().frame(6)` → SF Symbol `Image(systemName: "circle.fill")`
- **macOS SettingsView 分隔线** `Divider().background(white 0.06)` → 纯 `Divider()`（暗模式适配）
- **macOS popover iconButton**（扫码 / 设置图标）：移除手画 Circle background + `.buttonStyle(.plain)` → `.buttonStyle(.borderless)`。hover 时系统自带浅色高亮
- **macOS SettingsView 退出按钮**：手画红色 RoundedRectangle → `Button(role: .destructive) + .buttonStyle(.bordered) + .controlSize(.large)`。系统按 role 渲染红色文字
- **macOS SettingsView 整体重写**：自定义 section helper → `Form { Section("...") { ... } }` + `.formStyle(.grouped)` + `.scrollContentBackground(.hidden)` 透出 `DS.Color.bgBase`。Picker / Toggle 用自带 label（去掉外层手画 HStack）。`LabeledContent("版本")` 替代手画 HStack + Spacer。Form 自动加分隔线、暗模式适配
- **设备解除绑定**按钮加 `role: .destructive`，系统自动渲染红色

### 保留（设计锚点）
- ProviderCard / ProviderCardCompact / QuotaBar / StatusBadge / SkeletonCard / UnavailableBar（Kit 内全部不动）
- 卡片底色 `#15161B` / 圆角 18-20 / 状态色阶梯（充足→已耗尽）/ 进度条品牌色渐变 + 发光
- 等宽字体（版本号 / 配对 6 位码）

### 未做（留下一轮）
- 语言切换实际生效（重建 NSApp / Bundle preferredLocalizations）
- Dock 图标 Toggle 实际生效（运行时 `NSApp.setActivationPolicy`）

---

## [0.6] - 2026-06-22

> macOS 视觉对齐 claude_design《QuotaPal 跨端设计》深化稿（macOS 4 模块）+ 文档同步。承接 0.5 iOS 5 屏对齐工作。

### Added
- **macOS 设置页关于 section + 退出入口迁入**（设计稿 ④）：显示版本号 `v{CFBundleShortVersionString} ({CFBundleVersion})`；底部红色「退出 QuotaPal」按钮（从 DashboardScreen 右下角迁入）
- **macOS 设置页语言切换 UI 预埋**：4 选项 `Picker`（简中 / 繁中 / 英语 / 日语），绑定 `@AppStorage("app.preferredLanguage")`。**仅 UI，实际语言切换待 0.7 实装**（需重建 NSApp）
- **macOS 设置页 Dock 图标 Toggle 预埋**：绑定 `@AppStorage("app.showDockIcon")`。**仅 UI，实际 `.accessory`↔`.regular` 切换待 0.7 实装**
- **macOS popover 顶部首设备名**（设计稿 ②）：「已连接 · iPhone 16 Pro 等 N 台」；0 / 1 / N 三种语义。`pairing.pairedDevices()` 同步读
- **Kit `ProviderCardCompact`**：紧凑行式 provider 卡（50pt 高，8px 圆点 + 名/类型 + 副行 + 右侧百分比 + 60×4 进度条）；接口卡右侧改为「✓ 可用」13pt heavy。私有 `CompactBar` 子组件（不带发光）
- **Kit `EnvironmentValues.dsCompactRows`**：MenuBar popover 注入 `true`，Window 默认 `false`。DashboardScreen 按环境值切换 `ProviderCardCompact` / `ProviderCard`
- **macOS PairingView 三态互斥**（设计稿 ③）：扫码中 / 配对成功（绿勾 #34D399 + #6EE7B7）/ 已过期（灰边 + 3 个方块占位 + 重新生成按钮）
- **ADR-0011**：macOS QuotaPalMac 自托管 legacy-collector 兼容 API（记录 0.4 Step 4a-4b 决策，ADR-0001 改 Superseded）

### Changed
- **MenuBarExtra frame** 360 → 380（对齐设计稿②）
- **macOS 设备信息 section**：38×38 蓝底圆角 `iphone` icon + 设备名 + 配对时间，对齐设计稿 ④（原为单行 HStack）
- **macOS 设置页关于版本**：从 `Bundle.main.infoDictionary` 读 `CFBundleShortVersionString` + `CFBundleVersion`，单一真相源；自启状态从 `SMAppService` 真实读（不存 UserDefaults，避免双真相）
- **macOS DashboardScreen 顶栏**：从 Kit `ConnectionHeader` 改用本地子组件画，支持副标自定义（拼真实设备名）
- **文档同步 5a**：清掉 docs/ 内"iOS = legacy-collector 客户端 + Basic Auth + URL/密码登录"残留：
  - `docs/architecture/overview.md` 整体改写（架构图重画 + 新增 macOS 分层 + 数据流）
  - `docs/architecture/api-spec.md` 头部加 banner（服务端身份反转，以 LocalServer.swift 为准）
  - `docs/design/mobile/screens.md` Login section 重写为「连接 Mac」（hero + 双按钮）
  - `docs/decisions/0001-ios-as-legacy-client.md` 状态改 Superseded by 0011（加 banner 不删原文）
  - `docs/product/decisions-summary.md` 鉴权行：Basic Auth → Bearer token + 扫码配对
  - `docs/operations/troubleshooting.md` Q1-Q3 改 QuotaPalMac 入口 + 端口冲突 / 配对失效

### Removed
- **macOS DashboardScreen 右下角退出按钮**：迁至 SettingsView 底部

### 未做（留 0.7+）
- 语言切换实际生效（重建 NSApp / Bundle preferredLocalizations）
- Dock 图标 Toggle 实际生效（运行时 `NSApp.setActivationPolicy`）
- menu bar icon 多态（产品决策：**不做**，自托管 macOS 无"断开"语义）
- 双端一致性 footer token 文档化

---

## [0.5] - 2026-06-22

> iOS 视觉对齐 claude_design《QuotaPal 跨端设计》深化稿（iOS 5 屏部分）。无功能变更，纯 UI / 资产层。

### Added
- **AppIcon 程序化生成**：新增 `scripts/icon-render/` SwiftPM executable（macOS-only），用 SwiftUI `ImageRenderer` 渲染设计稿的 `qpMark`（蓝渐变底 + 白色圆环 + 右下针线 + 顶部高光），输出 iOS universal/dark/tinted 各 1024 + macOS 模板 10 档 PNG，写入 `ios/QuotaPal/Assets.xcassets/AppIcon.appiconset/` 并更新 `Contents.json`。可重复 `swift run icon-render` 调参重出
- **`DSLighting.muted` 第三档**：在 `.full`（完整光影）/ `.flat`（最扁平）之间补一档。`isRich=false`、卡片渐变 tint 弱化到 0.04、水印透明度从 0.11 降到 0.06，保留信息结构但去喧宾夺主。iOS Dashboard 切到 `.muted` 默认
- **iOS Dashboard 顶部「扫一扫」按钮**：通过 Kit 新加的 `ConnectionHeader<TrailingExtras>` 泛型注入口接入，重新打开 `PairingFlowView`，覆盖 Mac 地址漂移 / 换 Mac 场景

### Changed
- **iOS LoginView 重做**（设计稿 ②「连接你的 Mac」）：单按钮 → hero 居中 + 底部双按钮（蓝渐变「连接 Mac」+ 灰底「传输匹配码」），分别直达扫码 / 手输码态
- **iOS 扫码页视觉层**（设计稿 ③）：原裸 `AVCapture` 全屏 → 加蓝色 4 角标 + 扫描线动画（2.6s 上下往复）+ 顶部关闭/标题 + 底部「扫一扫立即连接」/「手动输入匹配码」回退入口
- **iOS 匹配码 sheet 重写**（设计稿 ④）：单 `TextField` → 6 个 48×60 单元格 + 当前位蓝色边 + 外发光；底部 sheet 风格容器 + 拖拽指示 + 内联红色错误（`PairingClient.invalidCode` → 「匹配码错误，请重新输入」）+ 常驻「取消」；Bonjour 多 Mac 改为自动选第一台（简化）
- **Dashboard 卡片背景 token**：`DS.Color.surfaceCard` `#141519` → `#15161B`，对齐设计稿 ⑤；进度条发光由 `lighting.isRich` 门控，`.muted` 下消除
- **`ConnectionHeader` 泛型化**：加 `TrailingExtras: View` 泛型参数；旧三参数 init 经 `where TrailingExtras == EmptyView` extension 保持 macOS 调用零回归。`ConnectionHeader.Connection` 提层为 `ConnectionStatus`，旧名经 typealias 兼容

### Fixed
- macOS / Kit / iOS 三端构建全绿；`QuotaPalStore` 6 个单测全过；Kit 改动对 macOS popover / 主窗口零回归（仍走 `.flat`）

### 未做（留下一轮）
- macOS popover 紧凑行式重排（设计稿 ②）
- macOS 设置页关于版本 / 退出入口迁入（设计稿 ④）
- macOS menu bar template 三态 icon（设计稿 ①）
- 双端一致性 footer token 文档化（设计稿底部）

---

## [0.4] - 2026-06-22

> 首个打 tag 的版本（自用 0.x 阶段）。涵盖从项目初始化到 macOS 自研采集 + 设备配对 + 后台常驻的全部工作。

### Added（本版新增的增量 1–4）
- **增量 1 · 基础数据层**：架构从 collect-on-demand 翻为 后台 Agent → SQLite Store（GRDB）→ UI/HTTP 读 store；断网吐缓存、staleness 字段填充、历史样本累积。拆出 macOS 专属包 `QuotaPalStore` 隔离 GRDB；建 `QuotaPal.xcworkspace` 统一解析上下文
- **增量 2 · Claude statusline 桥接**（[ADR-0009](docs/decisions/0009-claude-statusline-bridge.md)）：注入 CC settings.json 捕获 statusline，Anthropic 改 statusline 优先采集，消除 429；QuotaAgent 失败指数退避
- **增量 3 · 设备配对 + 网络发现**：扫码为主 + 6 位码兜底 + Bonjour 发现；bearer token + 设备表；iOS token 存 Keychain（不同步 iCloud）。真机验证通过
- **增量 4 · 系统集成 + 设置**：`.accessory` 后台常驻 + 关窗不退出 + 开机自启（SMAppService）+ 桥接静默注入 + 设置页（自启/已配对设备/解除）+ 面板退出入口

### Added（早期：项目初始化 → Step 4b）
- 项目目录 + 文档框架（按 resume-ai-v4 模式组织）
- 5 个 ADR（关键决策）
- 顶层入口文件（README / AGENTS / CHANGELOG / task-state）
- legacy-collector 功能盘点 + iOS 优先级映射（`docs/architecture/provider-features.md`）
- iOS MVP 开发规划（`docs/operations/local-dev.md`）
- iOS MVP 首页闭环：登录（Keychain/UserDefaults 持久态）→ Dashboard 接 legacy-collector 真实数据（capabilities / providers/status / provider snapshot），含主 quota 卡、Codex 卡、双列紧凑卡、刷新防守逻辑、错误态、Debug 入口、Logout
- **QuotaPalKit** 本地 SPM 包（iOS17 + macOS14）：iOS/macOS 双端复用地基
  - Step 1：数据层下沉（QuotaPalModels / QuotaPalAPIClient / Endpoints / KeychainStore）并 public 化，iOS 零回归
  - Step 2：UI 组件下沉（DashboardDesign / 原子组件 / ProviderCard）+ DSLighting 明暗门控 + QuotaDataSource 协议 + MockDataSource
  - Step 3：映射管线下沉（CardMapping 响应→分组卡片 + QuotaPalRemoteDataSource 编排），iOS/macOS 共享
- **macOS QuotaPalMac**（`macos/QuotaPalMac.xcodeproj`，非沙盒）：MenuBarExtra + 主窗口，已接 legacy-collector 真实数据（经 `QP_LOGIN_*` 环境变量，扁平渲染）
- **Step 4a · macOS 本地 clean-room 采集**：mac 端从「legacy-collector 客户端」翻转为「自身即数据源」
  - `LocalCredentials`：读本机 Claude Code（Keychain `Claude Code-credentials`）/ Codex（`~/.codex/auth.json`）OAuth 凭据
  - `LocalCollectors`：Claude `oauth/usage` + Codex `wham/usage` 官方接口采集（响应形状以本机真实响应坐实）
  - `LocalCollectorDataSource`：并发采集、单 provider 失败降级、复用 CardMapping 管线，UI 与 QuotaPalRemoteDataSource 一致
  - macOS 默认数据源切到本地采集；`QP_LOGIN_*` 降级为排障覆盖项
  - 均为 `#if os(macOS)`（iOS 沙盒读不到别家凭据，不参与编译）
- **Step 4b · macOS 对外本地 HTTP server**：iOS 改地址即零改动接入
  - 采集器重构为产出 legacy-collector 兼容 `ProviderSnapshotResponse`；`LocalCollectorDataSource` 改走与 `QuotaPalRemoteDataSource` 相同的 `CardMapping` 路径（消除重复逻辑）
  - `JSONEncoder.quotaPalEncoder()`（与 decoder 对称）+ `LocalSnapshotService`：把采集结果序列化成 legacy-collector 兼容 JSON
  - `LocalServer`（FlyingFox，`#if canImport`）：暴露 capabilities / providers/status / 各 provider snapshot / menubar refresh，可选 Basic Auth
  - 契约经 iOS `quotaPalDecoder` 回环解码验证；FlyingFox API 经独立 SPM 包编译验证

### Changed
- 通知方案反转：v1 本地优先（[ADR-0008](docs/decisions/0008-local-first-notifications.md)，取代「不做通知」）
- iOS 登录改为扫码配对（唯一连接方式）；版本号统一为 0.4（iOS/macOS/server）
- 登录页默认服务地址改为真实 LAN 地址；刷新交互修复 + Kimi 集成

### Removed（过渡清理）
- iOS 旧 URL+密码登录（LoginView 重写为扫码欢迎页 / AppSession 精简为配对模式）
- macOS server 的 Basic Auth / 无 token 开放回退 → 仅 bearer token，未配对一律 401
- 死代码 MinimalDataDebugView、AuthenticatedHomeView；KeychainStore 旧 password 方法
- 根目录残留 `shared/`（模型已统一到 QuotaPalKit）

### Not Done Yet（见 roadmap）
- Mac 本地通知 · iOS 缓存超时降级 · Pro 预埋补全
- burn rate（P2）· 更多 provider（Cursor/Kimi/MiniMax）· iOS ProviderDetailView

---

## 版本历史

| 版本 | 日期 | 说明 |
|---|---|---|
| 0.4 | 2026-06-22 | 增量 1–4：基础数据层 / Claude statusline 桥接 / 设备配对 + 网络发现 / 系统集成 + 设置；首个 tag |
| —（并入 0.4） | 2026-06-21 | Step 1–4b：QuotaPalKit 共享包 + macOS 本地采集 + 对外 HTTP server |
| —（并入 0.4） | 2026-06-19 | 项目初始化，文档框架搭建 |
