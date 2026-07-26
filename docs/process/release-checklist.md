# 发布检查清单

## 所有版本共同门槛

- [x] `README.md` 与稳定能力一致。
- [x] CHANGELOG、版本号、roadmap、task-state 同步。
- [x] `bash scripts/ci/check-public-repo.sh` 通过。
- [x] `swift test --package-path QuotaPalKit` 通过。
- [x] `swift test --package-path QuotaPalStore` 通过。
- [x] macOS unsigned workspace build 通过。
- [x] 1.0 workspace 不包含 iOS target、LAN server 或跨网依赖。
- [x] 无完整 token、cookie、账号标识或个人签名配置。
- [x] Provider 变更包含 synthetic fixture/parser test。

## 0.10.0 开源准备

- [x] LICENSE、NOTICE、第三方许可齐全。
- [x] CONTRIBUTING、SECURITY、PRIVACY、CODE_OF_CONDUCT 齐全。
- [x] GitHub Issue/PR 模板和 CI 齐全。
- [x] 当前文件敏感信息扫描通过。
- [x] 完整 Git 历史敏感信息扫描通过。
- [x] GitHub 仓库创建前仍保持本地，无远程推送。

## 1.0.0 macOS 本地版

- [x] 版本号更新为 `1.0.0 (11)`。
- [x] iOS/LAN 源码隔离到 `codex/v2-ios-lan-preview`。
- [x] Claude Code、Codex 真实运行验证。
- [ ] Preview Provider 不阻断启动并有明确错误。
- [x] SQLite 创建、迁移、缓存和通知账本包测试验证。
- [ ] 菜单栏、Dock 开关、关窗常驻、退出行为验证。
- [ ] 本地通知授权、95%、100%、reset 去重验证。
- [ ] Developer ID 签名和 notarization 验证。
- [ ] 安装、升级、卸载和数据路径文档完成。

## 2.0.0 iOS 局域网版

- [ ] 从 `codex/v2-ios-lan-preview` 提取 `QuotaPalLAN`，避免污染本地核心。
- [ ] QR 与六位码配对。
- [ ] LocalServer 只接受 Bearer。
- [ ] iOS Token 为 Keychain ThisDeviceOnly。
- [ ] Bonjour 地址漂移恢复。
- [ ] 同 Wi-Fi 数字 IP 与 `.local` 真机验证。
- [ ] iOS reset 提醒授权和重排验证。
- [ ] 不包含 CloudKit/APNs entitlement。
- [ ] TestFlight 隐私政策和审核说明完成。

## 3.0.0 跨网版

- [ ] 有效 Apple Developer Program Team。
- [ ] 双端 CloudKit Container 与 schema 验证。
- [ ] 不同网络读取最新快照。
- [ ] revision 防回滚、source/stale/capturedAt 验证。
- [ ] APNs Relay 注册、撤销、幂等、限流和日志脱敏。
- [ ] `.p8` 仅存在 Relay secret store。
- [ ] CloudKit/Relay 故障不影响本地链路。
- [ ] 不使用“实时”“必达”“exactly-once”等超出系统能力的承诺。
