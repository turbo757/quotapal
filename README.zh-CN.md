# QuotaPal

[English](./README.md) | 简体中文

**本地优先的 macOS AI 额度监控。**

QuotaPal 读取你已在这台 Mac 上登录的 AI 工具的用量额度，把快照存在本地，
并通过原生菜单栏界面展示。Provider 凭据不离开这台 Mac。

<img src="./docs/images/menubar-panel-zh.png" alt="QuotaPal 菜单栏面板" width="380">

> 当前版本：**1.0.0 macOS 本地版**。1.0 源码树不含 iOS target、LAN server、
> 配对、Bonjour 或跨网运行时。

界面支持简体中文、繁體中文与英文，默认跟随系统语言。首次启动可选择，
之后也能在设置页更改，切换后立即生效，无需重启。

## 已实现

- 原生 macOS 菜单栏应用，Dock 图标可选显示。
- 后台轮询各 provider，单个 provider 失败不影响其他。
- SQLite/WAL 快照、历史、健康状态与通知账本。
- Claude Code statusline 桥接，并在桥接数据陈旧时回退 API。
- Codex 本地 OAuth 用量采集。
- 本地额度阈值与重置通知。
- 界面支持简体中文、繁體中文与英文。

### Provider 状态

| Provider | 状态 | 凭据来源 |
|---|---|---|
| Claude Code | 稳定 | Claude Code Keychain / `~/.claude` |
| Codex | 稳定 | `CODEX_HOME/auth.json` 或 `~/.codex/auth.json` |
| Kimi Code | 预览 | `~/.kimi-code` |
| Cursor | 预览 | Cursor 本地状态 / Keychain |
| MiniMax Token Plan | 预览 | `MINIMAX_API_KEY`、`~/.minimax` 或 `~/.mavis` |
| Gemini CLI | 预览 | `~/.gemini/oauth_creds.json` |

预览表示采集器与解析器已存在，但实际行为可能受所装工具版本、套餐类型、
区域以及上游响应结构影响。

QuotaPal 读取的是各工具在你**自己登录之后**存在本机的凭据。它不代你登录、
不代理你的流量、也不把凭据复制到别处。需要续期时，调用的是该工具自身使用的
官方端点。

Gemini 是唯一例外：Google 的 token 端点要求提供属于 Gemini CLI 的 OAuth
client secret，该凭据不随本仓库分发。未过期的 Gemini token 可直接使用；
需要续期时请自行提供 `GEMINI_CLIENT_ID` 与 `GEMINI_CLIENT_SECRET`，
或直接重新运行 `gemini auth`。

## 版本节奏

| 版本 | 范围 |
|---|---|
| 1.0.0 | macOS 本地采集、SQLite、菜单栏、本地通知 |
| 2.0.0 | 规划中的 iOS 端与局域网连接 |
| 3.0.0 | 规划中的 CloudKit 快照兜底与 APNs Relay 事实事件 |

iOS/LAN 的开发成果单独保存在 `codex/v2-ios-lan-preview` 分支，不在 1.0 的
源码与构建图内。详见
[发布计划](./docs/product/open-source-release-plan.md)与
[ADR-0015](./docs/decisions/0015-macos-only-1-0-release-boundary.md)。

## 隐私与安全

- Provider 的 OAuth token 与 API key 只留在这台 Mac。
- QuotaPal 的 SQLite 数据库中不存储 provider 凭据。
- QuotaPal 1.0 不提供云账号，也不提供远程访问服务。
- 切勿在日志、issue、测试数据或截图中包含完整凭据。

启用或贡献 provider 集成前，请先阅读 [PRIVACY.md](./PRIVACY.md) 与
[SECURITY.md](./SECURITY.md)。

## 运行要求

- macOS 14 及以上
- Xcode 26.5 及以上

QuotaPalMac 有意不开启沙盒：本机 AI 工具的凭据存放在其他应用的 Keychain
条目与 dotfile 中。预期分发路径是 Developer ID 签名与公证，而非 Mac App Store。

## 从源码构建

克隆仓库后打开根 workspace：

```sh
open QuotaPal.xcworkspace
```

只使用 `QuotaPal.xcworkspace`；单独打开子项目会生成另一份 DerivedData，
并可能留下能被 Spotlight 或 Dock 找到的过期 App 副本。

运行测试与未签名构建：

```sh
swift test --package-path QuotaPalKit
swift test --package-path QuotaPalStore
xcodebuild -workspace QuotaPal.xcworkspace -scheme QuotaPalMac \
  -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

仓库不包含 Development Team 与描述文件。仅在需要签名发布时填入你自己的
team 与 bundle identifier，参见
[`Config/Local.xcconfig.example`](./Config/Local.xcconfig.example)。

## 仓库结构

```text
QuotaPalKit/      核心模型、映射、采集器、规则与 UI
QuotaPalStore/    仅 macOS 的 GRDB/SQLite 持久化
macos/            QuotaPalMac 应用
docs/             产品、架构、运维、ADR 与后续设计
scripts/          可复现的项目工具
```

## 参与贡献

请阅读 [CONTRIBUTING.md](./CONTRIBUTING.md) 与
[行为准则](./CODE_OF_CONDUCT.md)。架构、平台、依赖与安全模型的变更需要先有
ADR 再实现。

## 许可

QuotaPal 源码采用 [Apache License 2.0](./LICENSE)。第三方归属见
[THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)。

QuotaPal 名称、logo 与应用图标用于标识上游项目；该软件许可并未授予超出合理
使用范围的商标权利。

Claude、OpenAI、ChatGPT、Codex、Cursor、Kimi、MiniMax、Gemini 及其他
provider 名称归各自所有者所有。QuotaPal 与这些 provider 无隶属关系，
亦未获得其背书。
