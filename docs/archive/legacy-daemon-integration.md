# ⚠️ 已废弃：早期第三方 daemon 集成

> ⚠️ 历史兼容文档。QuotaPalMac 已通过 clean-room 本地采集取代 legacy-collector 作为正式数据源；新用户不需要安装 legacy-collector。本文只用于旧版迁移和协议对照，不是当前安装指南。

## 什么是 legacy-collector

[legacy-collector](https://legacy-collector.onllm.dev) 是 macOS / Linux / Windows 上的开源 AI API 配额监控工具（GPL-3.0）。

- **后端**：Go 单 binary（~18 MB）
- **存储**：SQLite（WAL 模式）
- **Web dashboard**：`http://localhost:9211`
- **macOS 菜单栏**（Beta）：菜单栏 companion app

**QuotaPal iOS app 不链接 legacy-collector 代码**，只通过 HTTP API 调 legacy-collector 暴露的数据。

## 安装 legacy-collector

### macOS 一键安装

```bash
curl -fsSL https://raw.githubusercontent.com/onllm-dev/legacy-collector/main/install.sh | bash
```

默认安装到 `~/.legacy-collector/bin/legacy-collector`，配置在 `~/.legacy-collector/.env`。

### Homebrew

```bash
brew install onllm-dev/tap/legacy-collector
legacy-collector setup    # 交互式配置向导
```

### 手动安装

```bash
# 从 GitHub releases 下载 binary
# https://github.com/onllm-dev/legacy-collector/releases

# 解压并移动
mv legacy-collector ~/.legacy-collector/bin/legacy-collector
chmod +x ~/.legacy-collector/bin/legacy-collector
```

## 配置 legacy-collector

编辑 `~/.legacy-collector/.env`：

```bash
# 必填：至少一个 provider 的 token
ANTHROPIC_TOKEN=  # Claude Code 自动检测，留空即可
CODEX_TOKEN=      # 必需
MINIMAX_API_KEY=  # 必需
CURSOR_TOKEN=     # Cursor 自动检测，留空

# 可选：其他 provider
SYNTHETIC_API_KEY=
ZAI_API_KEY=
COPILOT_TOKEN=
GEMINI_REFRESH_TOKEN=
GROK_TOKEN=

# 必填：dashboard 登录凭据
legacy-collector_ADMIN_USER=admin
legacy-collector_ADMIN_PASS=your_secure_password

# 可选：轮询间隔（秒），默认 120
legacy-collector_POLL_INTERVAL=60
```

⚠️ **密码要改成自己的**，不要用默认 `changeme`（legacy-collector 会拒绝默认密码登录）。

## 启动 legacy-collector

```bash
~/.legacy-collector/bin/legacy-collector          # 后台 daemon 模式
~/.legacy-collector/bin/legacy-collector --debug  # 前台模式，日志输出到 stdout
```

启动后访问 `http://localhost:9211`，用 `.env` 里的用户名 / 密码登录。

### 检查状态

```bash
~/.legacy-collector/bin/legacy-collector status   # 检查 daemon 是否在跑
ps aux | grep legacy-collector           # 看 PID
lsof -iTCP:9211 -sTCP:LISTEN    # 看 9211 端口监听
```

### 停止 / 重启

```bash
~/.legacy-collector/bin/legacy-collector stop
~/.legacy-collector/bin/legacy-collector           # 重新启动
```

## 网络配置（让 iPhone 能访问）

### 方案 A：同一 WiFi（默认）

legacy-collector 默认监听 `0.0.0.0:9211`，同一 WiFi 下的设备都能访问。

iPhone 上输入 Mac 的 IP 或 hostname：
- `http://<Mac的IP>:9211`（如 `http://192.168.1.100:9211`）
- 或 `http://<Mac的hostname>.local:9211`（如 `http://turbodeMac.local:9211`）

**查找 Mac 的 hostname**：
```bash
scutil --get LocalHostName    # 例：turbodeMac
```

**查找 Mac 的 IP**：
```bash
ifconfig | grep "inet " | grep -v 127.0.0.1
# 输出类似：inet 192.168.1.100 netmask 0xffffff00 broadcast 192.168.1.255
```

### 方案 B：Bonjour 自动发现（v1.0+）

legacy-collector 当前**不注册 Bonjour service**。iOS app 要自动发现需要：

1. legacy-collector 端加 Bonjour 注册（v2.0+ 待评估）
2. 或 iOS app 用其他发现机制

**MVP 阶段**：手动输入 Mac 地址。

### 方案 C：外网访问（v2.0+）

> ❌ 已否决为正式产品方案。不要通过 Tunnel 暴露 QuotaPalMac `/pair` 或本地 API。以下只保留为旧 legacy-collector 个人调试记录。

旧调试方式曾通过 Cloudflare Tunnel 暴露 legacy-collector：

```bash
# 在 Mac 上装 cloudflared
brew install cloudflared

# 启动临时 tunnel
cloudflared tunnel --url http://localhost:9211
# 输出：https://xxx.trycloudflare.com
```

iPhone 输入 `https://xxx.trycloudflare.com` 即可。

⚠️ **注意**：临时 tunnel URL 每次重启变化，长期用要配置 named tunnel（需 Cloudflare 账号 + 域名）。

## 验证 legacy-collector 是否工作

### 1. 浏览器验证

打开 `http://localhost:9211`，登录后看到 dashboard → legacy-collector 工作正常。

### 2. 命令行验证

```bash
# 健康检查
curl -u admin:your_password http://localhost:9211/api/capabilities

# Provider 列表
curl -u admin:your_password http://localhost:9211/api/providers/status

# Codex 当前配额
curl -u admin:your_password http://localhost:9211/api/codex/usage
```

### 3. iOS app 验证（开发时）

在 Xcode 模拟器中打开 iOS app，输 Mac 地址 + 凭据，能看到 4 个 provider 卡片。

## legacy-collector 数据流

```
厂商 quota API
    ↑ HTTPS（legacy-collector polling agents）
    │
legacy-collector daemon (Mac)
    ↓ HTTP :9211
iOS app (iPhone, 同一 WiFi)
```

**轮询周期**：默认 60s（`legacy-collector_POLL_INTERVAL`）。iOS app 拉到的数据是 legacy-collector 最近一次轮询的快照。

## legacy-collector 升级 / 重启影响

| 操作 | iOS app 影响 |
|---|---|
| legacy-collector 重启 | iOS app 拉数据失败，提示"无法连接"，恢复后自动正常 |
| legacy-collector 升级 | 大版本可能改 API，iOS app 解码失败，提示"版本不兼容" |
| legacy-collector 改密码 | iOS app Keychain 里的密码失效，需要重新登录 |

## 不在 iOS app 范围内

iOS app **不能**做以下事（只能用户在 Mac 上做）：

- ❌ 启停 legacy-collector daemon
- ❌ 修改 legacy-collector .env 配置
- ❌ 添加 / 删除 provider
- ❌ 改 legacy-collector 密码

如需做以上操作，请 SSH 到 Mac 或直接操作。

## 故障排查

详见 [troubleshooting.md](../operations/troubleshooting.md)。

## References

- [local-dev.md](../operations/local-dev.md) — iOS app 开发环境
- [troubleshooting.md](../operations/troubleshooting.md) — 常见问题
- legacy-collector 官方：https://legacy-collector.onllm.dev
- legacy-collector GitHub：https://github.com/onllm-dev/legacy-collector
- [legacy-provider-feature-research.md](./legacy-provider-feature-research.md) — 早期第三方功能完整盘点
