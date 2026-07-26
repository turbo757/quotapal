# QuotaPal 产品规划

> 当前产品规划以单仓库开源和三阶段发布为主线。商业模式不属于当前版本范围。

## 产品定位

QuotaPal 是 local-first AI 额度管家。macOS 端读取用户已经登录的本地 AI 工具凭据，向对应 Provider 查询用量，保存本地快照并在菜单栏统一展示。

两类 Provider 决定产品形态：

| 类型 | 示例 | 采集位置 |
|---|---|---|
| 本地工具型 | Claude Code、Codex、Cursor、Kimi | 必须由 Mac 读取本地登录态 |
| API Key 型 | MiniMax Token Plan | 当前由 Mac 读取用户本地配置 |

## 版本规划

### 0.10.0：开源准备

- Apache-2.0 与第三方许可。
- 无个人 Apple Team、Bundle ID 或 CloudKit 配置。
- README、贡献、安全、隐私与行为准则。
- GitHub Issue/PR 模板和 CI。
- 当前文件与 Git 历史敏感信息检查。

### 1.0.0：macOS 本地版

- 菜单栏和可选 Dock 入口。
- 本地 Provider 采集。
- SQLite 最新快照、历史和健康状态。
- Mac 本地额度通知。
- 无云端依赖。

### 2.0.0：iOS 局域网双端版

- QR / 六位码配对。
- Bearer Token 与 iOS Keychain。
- Bonjour 发现和地址漂移恢复。
- QuotaPal Local API 最小 HTTP 契约。
- iOS Dashboard 和本地 reset 提醒。

### 3.0.0：跨网版

- CloudKit private database 同步最新展示快照。
- iOS `LAN → CloudKit → Cache` 降级。
- APNs Relay 投递最小事实事件。
- CloudKit/Relay 故障不影响本地链路。

## Provider 发布标准

Provider 状态分为：

- **Stable**：真实凭据运行验证、解析测试、失败降级和公开说明齐全。
- **Preview**：采集器与解析器已实现，但真实账号、区域或上游形状验证不完整。
- **Unavailable**：未实现或已知上游契约不可用。

当前 Claude Code、Codex 为 Stable；Kimi、Cursor、MiniMax、Gemini 为 Preview。

## 不做

- 厂商 OAuth/API key 上传 CloudKit。
- 局域网 Bearer Token 上传 CloudKit。
- APNs `.p8` 打包进 App。
- 直接公网暴露 QuotaPalMac `/pair` 和本地 API。
- SMTP、Web Push、iPad、Mac Catalyst、多 Mac 聚合。

## References

- [开源与分版本调整方案](./open-source-release-plan.md)
- [跨平台技术方案](../architecture/cross-platform-plan.md)
- [ADR-0013](../decisions/0013-open-source-release-train.md)
