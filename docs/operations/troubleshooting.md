# 排障

## Provider 卡片不可用

按以下证据链检查：

1. 对应 Provider 的本机凭据是否存在且未过期。
2. SQLite `provider_state` 是否记录最近错误。
3. 最新 snapshot 是否存在。
4. 卡片映射是否把单 Provider 错误升级成了整页错误。

Provider 失败必须独立降级，不应阻断其他卡片。

## Claude Code 数据不刷新

1. 检查 `~/.claude/settings.json` 中 QuotaPal statusline bridge 是否存在。
2. 检查 `~/.quotapal/data/anthropic-statusline.json` 的更新时间。
3. 确认 BridgeHealthAgent 正在运行。
4. 只有 statusline 陈旧时才回退官方 usage API；频繁回退可能触发限流。

修改 Claude 设置前必须保留 `settings.json.quotapal-backup`。

## 构建命中旧 App

症状包括旧图标、点击无反应或改动未生效。

1. 只从根 `QuotaPal.xcworkspace` 构建 `QuotaPalMac`。
2. 停止由单独 `.xcodeproj` 启动的调试实例。
3. 清理旧入口生成的 DerivedData。
4. 重新从 workspace 构建并运行。

## SwiftPM 包测试无法写缓存

若看到 ModuleCache 或 SwiftPM cache 权限错误，这是运行环境权限问题，
不是 Package manifest 错误。允许测试进程访问 Xcode/SwiftPM 用户缓存后重跑：

```sh
swift test --package-path QuotaPalKit
swift test --package-path QuotaPalStore
```

## 提交前

```sh
bash scripts/ci/check-public-repo.sh
bash scripts/ci/check-git-history-secrets.sh
git diff --check
```

仍无法定位时，提交 issue 并附 macOS/Xcode 版本、QuotaPal commit、
Provider 名称、已脱敏错误和最小复现步骤。不要附 Provider token、
Keychain 内容或完整用户目录。
