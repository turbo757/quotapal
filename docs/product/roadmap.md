# 路线图

> 状态图例：✅ 完成 · 🚧 进行中/待验收 · ⬜ 未开始 · 🧪 Preview

## 0.10.0 开源准备

| 项目 | 状态 |
|---|---|
| CloudKit 实验增量独立保存 | ✅ |
| 开源版本 ADR 与方案 | ✅ |
| Apache-2.0 与第三方许可 | ✅ |
| 移除个人签名配置 | ✅ |
| README、贡献、安全、隐私、行为准则 | ✅ |
| GitHub Issue/PR 模板与 CI | ✅ |
| 当前文件和 Git 历史敏感信息扫描 | ✅ |
| QuotaPal 自有 API 命名 | ✅ |
| 包测试与 macOS unsigned build | ✅ |

## 1.0.0 macOS 本地版

| 能力 | 状态 |
|---|---|
| Claude Code / Codex 本地采集 | ✅ |
| Kimi / Cursor / MiniMax / Gemini | 🧪 |
| SQLite/WAL 与断网缓存 | ✅ |
| 菜单栏、Dock 开关、后台常驻 | ✅ |
| Mac 本地通知 | ✅ 代码完成，待运行验收 |
| iOS/LAN 从 1.0 源码和构建图移除 | ✅ |
| Developer ID 签名与公证 | ⬜ |
| 安装/升级/卸载说明 | ⬜ |

## 2.0.0 iOS 局域网双端版

| 能力 | 状态 |
|---|---|
| 拆分前双端实现备份 | ✅ `codex/v2-ios-lan-preview` |
| QR / 六位码配对 | 🧪 待从备份分支提取 |
| Bearer / Keychain / Mac hash | 🧪 待从备份分支提取 |
| Bonjour 地址恢复 | 🧪 待从备份分支提取 |
| iOS Dashboard / reset 提醒 | 🧪 待从备份分支提取 |
| LAN 独立模块边界 | ⬜ |
| 完整真机回归与发布材料 | ⬜ |

## 3.0.0 跨网版

| 能力 | 状态 |
|---|---|
| CloudKit 最新快照实验增量 | 🧪 已保存在独立分支 |
| LAN → CloudKit → Cache | 🧪 已有实验实现 |
| Cloud 模块边界 | ⬜ |
| APNs Relay | ⬜ |
| Apple Developer 签名与不同网络验收 | ⬜ |
| 数据清理、撤销、限流与可观测性 | ⬜ |

## 远期

- Burn rate 和趋势分析。
- Provider 多账号。
- iOS Widget / 灵动岛。
- 多 Mac 聚合。
- iPad / Mac Catalyst。

## 不做

- SMTP / Web Push。
- 公网 Tunnel 暴露 LocalServer。
- Provider 凭据上传 CloudKit。
- APNs `.p8` 进入 App。
