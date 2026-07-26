# 安全模型

> 公开漏洞报告流程见根目录 [SECURITY.md](../../SECURITY.md)，本文件描述工程安全边界。
>
> 1.0 只适用 Mac 本机凭据与 SQLite 行；表内 iOS、LAN 和 APNs 项是 2.0/3.0 规划，不代表当前源码已实现。

## 资产与存储

| 资产 | 位置 | 允许离开设备 |
|---|---|---|
| Provider OAuth/API key | Mac Keychain 或 Provider 本地配置 | 仅发往对应 Provider |
| 最新快照与历史 | Mac SQLite | 3.0 可复制最新展示快照到用户 CloudKit private DB |
| iOS 配对 Bearer | iOS Keychain `ThisDeviceOnly` | 仅发往配对 Mac 的 LAN API |
| Bearer 校验值 | Mac SQLite hash | 否 |
| APNs device token | 3.0 Relay | 仅 Relay |
| APNs `.p8` | 3.0 Relay secret store | 禁止进入 App/仓库 |

## macOS 本地凭据

QuotaPalMac 为非沙盒 App，因为需要读取其他本地 AI 工具创建的 Keychain 条目和 dotfile。读取范围见 [PRIVACY.md](../../PRIVACY.md)。

约束：

- 不把 Provider 凭据写入 QuotaPal SQLite。
- 不打印完整 token、cookie、账号 ID 或凭据 payload。
- 只向对应 Provider 或用户明确配置的代理地址发送该 Provider 凭据。
- Collector fixture 必须使用 synthetic 数据。
- 上游失败保留最后有效快照，不把鉴权错误吞成空白 UI。

## 局域网鉴权（2.0）

首次配对：

1. Mac 生成一次性六位码和 QR payload。
2. iOS 在局域网调用 `/pair`。
3. Mac 校验码后签发随机 Bearer。
4. iOS 使用 `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` 保存 Bearer。
5. Mac 只保存 Token hash。

后续请求：

```http
Authorization: Bearer <pairing-token>
```

稳定 2.0 中，数据端点不得保留无 Token 或 Basic Auth 回退。

## ATS 与明文 LAN HTTP

iOS 通过 `NSAllowsLocalNetworking` 访问 `.local` 和私网地址。该豁免用于受信任家庭/办公局域网，不授权公网明文访问。

风险与缓解：

- LAN 流量仍可能被同网攻击者观察；Bearer 降低未授权读取风险，但不提供 TLS 机密性。
- 配对码短时有效且一次性使用。
- 用户应避免在不受信任公共 Wi-Fi 上配对。
- 不通过公网 Tunnel 暴露 LocalServer。

## CloudKit/APNs（3.0）

- SQLite 是唯一事实源，CloudKit 是最新展示快照副本。
- CloudKit 不保存 Provider 凭据或 LAN Bearer。
- Relay 不保存 Provider 快照。
- `.p8` 只存在 Relay secret store。
- 事件请求和日志使用最小字段并脱敏。
- CloudKit/Relay 故障不能阻断本地链路。

## 日志和问题报告

允许记录：

- Provider 名称；
- HTTP 状态类别；
- 错误类型；
- 采集时间、revision、staleness；
- 截断或不可逆标识。

禁止记录：

- 完整 OAuth/API key；
- Cookie；
- 完整账号 ID；
- 完整 Bearer/APNs token；
- 原始凭据文件；
- APNs `.p8`。
