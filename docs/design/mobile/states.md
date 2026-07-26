# 状态设计（iOS 端）

> Loading / Empty / Error / Success 状态的 UI 规范。

## 1. Loading（加载中）

### 整屏 Loading

用于首次加载 / 主动刷新。

```swift
struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("加载中...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}
```

**规格**：
- 大 ProgressView（`.controlSize(.large)`）居中
- 下方文字"加载中..."
- 占满整屏

### 按钮内 Loading

按钮文字替换为 ProgressView：

```swift
Button(action: action) {
    if isLoading {
        ProgressView().tint(.white)
    } else {
        Text("登录").foregroundStyle(.white)
    }
}
```

### 卡片内 Loading

骨架屏 / 闪烁占位：

```swift
struct SkeletonCard: View {
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(.tertiarySystemFill))
                .frame(height: 20)
            RoundedRectangle(cornerRadius: 3)
                .fill(Color(.tertiarySystemFill))
                .frame(height: 6)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 12))
        .opacity(pulse ? 0.5 : 1.0)
        .animation(.easeInOut(duration: 1.0).repeatForever(), value: pulse)
        .onAppear { pulse = true }
    }
}
```

## 2. Empty（空状态）

### 列表为空

```swift
struct EmptyView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
```

**用法**：
```swift
EmptyView(
    icon: "tray",
    title: "暂无数据",
    message: "该 provider 尚未在 QuotaPalMac 中配置"
)
```

## 3. Error（错误状态）

### 整屏 Error（含重试）

```swift
struct ErrorView: View {
    let error: QuotaPalAPIError
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.red)
            Text("出错了")
                .font(.headline)
            Text(error.errorDescription ?? "未知错误")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("重试", action: retry)
                .buttonStyle(.borderedProminent)
                .padding(.top, 8)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
```

**用法**：
```swift
if let error = viewModel.error {
    ErrorView(error: error, retry: { Task { await viewModel.refresh() } })
}
```

### 顶部 Banner Error

轻量错误（如刷新失败），用顶部 banner：

```swift
struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.subheadline)
            Spacer()
        }
        .padding(12)
        .background(Color.red.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 16)
    }
}
```

**用法**：放在屏幕顶部，主内容下方，自动 3 秒消失。

### 行内 Error

单个卡片加载失败，不影响其他卡片：

```swift
struct QuotaCardError: View {
    let message: String

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(12)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 12))
    }
}
```

## 4. Success（成功状态）

iOS app 极少主动展示 success（不像 web 频繁 toast）。仅在以下场景：

- 登录成功 → 直接跳页（不算 toast）
- 手动刷新成功 → 不展示（默认就显示新数据）

可选的轻量 toast（用 SwiftUI `.toast()` modifier，第三方库或自实现）：

```swift
struct SuccessToast: View {
    let message: String

    var body: some View {
        HStack {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text(message)
                .font(.subheadline)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial,
                    in: Capsule())
        .shadow(radius: 8)
    }
}
```

## 5. Stale（数据过期）

QuotaPal 数据超过 5 分钟未刷新时显示：

```swift
struct StaleBanner: View {
    let lastUpdatedAt: Date

    var body: some View {
        HStack {
            Image(systemName: "clock.badge.exclamationmark")
                .foregroundStyle(.orange)
            Text("数据可能已过期（最后更新：\(relativeTime(lastUpdatedAt))）")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(8)
        .background(Color.orange.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: 8))
    }
}
```

## 状态映射总结

| 场景 | 状态 |
|---|---|
| 进 app 首次加载 | 整屏 Loading |
| Provider tab 切换 | 卡片内 Loading（骨架屏） |
| 数据加载成功 | 正常显示 |
| 单卡片加载失败 | 行内 Error |
| 整屏加载失败 | 整屏 Error + 重试 |
| 刷新失败但有旧数据 | 顶部 Banner |
| 该 provider 没配置 | Empty |
| QuotaPal 数据过期 | Stale Banner |

## References

- [screens.md](./screens.md) — 屏幕规格
- [components.md](./components.md) — 组件库
- [../../architecture/networking.md](../../architecture/networking.md) — 错误处理
