# task-state.md

> 当前任务接力状态。Agent 接续工作前必读。

## 当前任务

**2026-07-25 · v1.0.0 macOS 本地版收尾**

- 当前分支：`codex/release-1.0.0-macos`
- 1.0 拆分前备份：`codex/v2-ios-lan-preview` / `e5614c3`
- CloudKit 实验备份：`codex/v3-anywhere-checkpoint` / `72e35ff`

### 已完成

- 0.10.0 开源基础：Apache-2.0、公开构建配置、协作文档、CI 与仓库卫生检查。
- ADR-0015 确认 1.0 代码树与运行时只包含 macOS 本地能力。
- macOS 版本更新为 `1.0.0 (11)`。
- 从 workspace 和 1.0 源码移除 iOS target。
- 移除 LocalServer、配对、Bearer、Bonjour、QR、远程数据源和 FlyingFox。
- SQLite Store 回归 macOS 本地快照、历史、健康和通知账本职责。
- 图标生成工具改为只输出 macOS AppIcon。
- GitHub CI 和模板改为 1.0 macOS 验证口径。
- README、架构、开发、路线图、发布清单和 CHANGELOG 已同步。
- SwiftPM 实际依赖只剩 GRDB 6.29.3。
- 仓库卫生检查通过。
- 1.0 基线测试口径：QuotaPalKit 15 项、QuotaPalStore 7 项全部通过（最新数量见本节末尾）。
- `QuotaPalMac` arm64 unsigned workspace build 通过；产物版本确认为 `1.0.0 (11)`。
- 已清除旧第三方品牌字样与对应文件名。
- 运行验收修复：Dock 图标开关可双向切换，隐藏后重新打开 App 可恢复面板。
- 运行验收修复：Claude 等陈旧快照统一显示“暂无获取到”，不再展示旧百分比与 reset 时间。
- Claude 额度同步修复：`ClaudeCredentials` 增加 `loadFresh()`，access token 过期（或距到期 <5min）
  时用 refresh_token 换新并原子写回来源（Keychain `Claude Code-credentials` / `.credentials.json`），
  写回只改 accessToken / refreshToken / expiresAt，保留其余键。OAuth 参数取自 Claude Code 2.1.218
  内置配置：`https://platform.claude.com/v1/oauth/token`、client_id `9d1c250a-…`、
  header `anthropic-beta: oauth-2025-04-20`。已实测：刷新后 usage API 由 401 恢复 200。
  代理托管（`PROXY_MANAGED`）语义不变，仍只走 statusline。
- Codex 额度同步同源隐患修复：`CodexCredentials` 增加 `loadFresh()`，逻辑同上，写回
  `auth.json` 时保留 `OPENAI_API_KEY` / `auth_mode` / `account_id` 并更新 `last_refresh`。
  到期时间从 access token 的 JWT `exp` 判断（`auth.json` 不存该字段）。OAuth 参数取自
  Codex CLI 0.139.0 内置配置：`https://auth.openai.com/oauth/token`、
  client_id `app_EMoamEEZ73f0CkXaXp7hrann`、scope `openid profile email offline_access`。
  已实测：强制刷新后 wham/usage 返回 200，auth.json 键结构完整。
- Codex 额度展示名改按 `limit_window_seconds` 判定；此前按 `rate_limit` 内位置硬编码，
  Plus 账号的 `primary_window` 实为 7 天窗口却被标成「5 小时额度」。
- 面板百分比改为「剩余」口径。仅在 `CardMapping` 映射时反转，数据层、SQLite 历史与
  通知账本仍存已用量，`DisplayStatus` 阈值与配色不变。
- 未配置的 provider 不再进面板（`LocalCollector.isConfigured`，按错误类型而非文案判定）；
  配置了但采集失败的仍展示。面板高度改为 180–640pt 随卡片数量自适应。
- 紧凑卡补独立卡面与描边，进度条改为带 0/50/90/100 刻度的通栏游标条。
- 采集失败原因分类落地：`CollectFailureKind`（11 种技术成因，落库
  `provider_state.last_error_kind`，迁移 `v4`）+ `CollectFailureDisplay`（按用户动作折叠
  为五组）。失败卡副行显示「原因 · 操作提示」，替代一律「暂不可用」；失败卡不再被错标
  为「接口」。
- 本机凭据现状核实：Gemini CLI 未安装，`~/.gemini/oauth_creds.json` 是残留桩文件
  （token 字面量 `refreshed-access-token-xyz`）；MiniMax 两处配置的 apiKey 均为占位符
  `sk-xxx`。二者现按未配置处理并隐藏。
- QuotaPalKit 52 项、QuotaPalStore 7 项测试通过；`QuotaPalMac` workspace 构建通过。

### 发布前仍需用户完成

1. MiniMax / Gemini 真实凭据验收（当前本机为占位符与桩文件，已按未配置隐藏）。
2. 菜单栏、Dock、关窗常驻、退出与本地通知运行验收。
3. Developer ID 签名、公证、安装、升级与卸载验收。
4. 合并发布分支并创建 `v1.0.0` Tag / GitHub Release。

## 当前产品状态

| 范围 | 状态 |
|---|---|
| Claude Code / Codex 本地采集 | 已运行验证，含 token 自动续期 |
| Kimi / Cursor | 本机有真实凭据且能取数 |
| MiniMax / Gemini | 本机为占位符 / 桩文件，按未配置隐藏；仍待真实凭据验证 |
| SQLite/WAL 与断网缓存 | 已运行验证 |
| Mac 菜单栏、Dock 开关、后台常驻 | 代码完成 |
| Mac 本地通知 | 代码完成，待运行验收 |
| iOS / LAN / 配对 / Bonjour | 不在 1.0 源码；保存在 2.0 开发分支 |
| CloudKit / APNs Relay | 不在 1.0 源码；3.0 规划 |

## 用户后续验收

1. 从根 `QuotaPal.xcworkspace` 运行 `QuotaPalMac`。
2. 确认 Claude Code / Codex 数据持续更新并写入 SQLite。
3. 核对刻度进度条观感与面板自适应高度（视觉改动，需实跑判断）。
4. 验证关面板不退出、Dock 开关、明确退出和本地通知。
5. 为 MiniMax / Gemini 提供有效本机凭据，确认卡片由隐藏转为正常展示。
6. 完成 Developer ID 签名、公证、安装、升级和卸载验证。

## 关键约束

- 1.0 仅含 macOS 本地能力，不含 iOS、LAN server 或跨网代码。
- Mac SQLite 是唯一事实源。
- Provider 凭据不离开 Mac。
- 只从根 `QuotaPal.xcworkspace` 构建。
- 未来恢复 iOS/LAN 时先建立 `QuotaPalLAN` 模块边界并更新 ADR。
