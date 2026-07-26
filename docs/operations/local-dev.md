# 本地开发

## 环境

- macOS 14+
- Xcode 26.5+
- Swift Package Manager

## 唯一构建入口

始终从根目录打开 `QuotaPal.xcworkspace`，只构建 `QuotaPalMac` scheme。
不要单独打开 `macos/QuotaPalMac.xcodeproj`，避免产生另一套 DerivedData
并让 Spotlight 或 Dock 命中旧 App。

## 首次配置

公开仓库不包含维护者签名信息。需要签名构建时：

1. 复制 `Config/Local.xcconfig.example` 为 `Config/Local.xcconfig`。
2. 填写自己的 Development Team 和 macOS Bundle ID。
3. 不提交 `Config/Local.xcconfig`。

unsigned CI 构建不需要个人 Team。

## 常用验证

```sh
swift test --package-path QuotaPalKit
swift test --package-path QuotaPalStore

xcodebuild \
  -workspace QuotaPal.xcworkspace \
  -scheme QuotaPalMac \
  -configuration Debug \
  -derivedDataPath /tmp/quotapal-macos \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## 运行链路

QuotaPalMac 启动后：

1. 从本机 Keychain 或 Provider 配置文件读取凭据。
2. 后台 Agent 按 Provider 独立采集。
3. 写入 SQLite/WAL。
4. 菜单栏 Dashboard 与本地通知读取同一份快照。

1.0 不启动 HTTP server，也不监听局域网端口。

## 代码归属

| 内容 | 位置 |
|---|---|
| 本地模型、采集、映射、规则和 UI | `QuotaPalKit/` |
| macOS SQLite/GRDB | `QuotaPalStore/` |
| macOS UI 与装配 | `macos/QuotaPalMac/` |

新增 Provider 前先更新
[provider-features.md](../architecture/provider-features.md)。架构、平台、依赖或安全模型变化必须先写 ADR。

## 开源检查

```sh
bash scripts/ci/check-public-repo.sh
bash scripts/ci/check-git-history-secrets.sh
git diff --check
```

检查通过后按文件边界精确暂存，不使用 `git add .`。

## 常见问题

- 构建命中旧 App：确认只使用根 workspace，并清理旧入口产生的 DerivedData。
- Mac 数据为空：检查 Provider 本机凭据和 `provider_state`。
- 单 Provider 失败：查看其健康状态；不应影响其他采集器。

更多排障见 [troubleshooting.md](./troubleshooting.md)。
