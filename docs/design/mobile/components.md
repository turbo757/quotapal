# 组件库（iOS 端）

> MVP 用到的核心组件样式。

## 1. 按钮

### 主按钮（PrimaryButton）

```swift
struct PrimaryButton: View {
    let title: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(.tint, in: RoundedRectangle(cornerRadius: 10))
        }
        .disabled(isLoading)
    }
}
```

**规格**：
- 高度：44pt
- 圆角：10pt
- 背景：`Color.accentColor`（系统蓝）
- 文字：`.headline` + `.white`
- 加载中：替换为 `ProgressView`
- 禁用：透明度 0.5

### 次按钮（SecondaryButton）

- 透明背景 + 蓝色文字
- 用于"忘记密码"等次要操作

## 2. 配额卡片（QuotaCard）

```swift
struct QuotaCard: View {
    let quota: Quota

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 标题行
            HStack {
                Text(quota.displayName)
                    .font(.headline)
                Spacer()
                StatusBadge(status: quota.status)
            }

            // 进度条 + 百分比
            HStack {
                ProgressView(value: quota.utilization, total: 100)
                    .tint(color(for: quota.status))
                    .frame(height: 6)
                Text("\(Int(quota.utilization))%")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            // 倒计时
            if let reset = quota.timeUntilReset {
                Text("重置：\(formatCountdown(reset))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 12))
    }
}
```

**规格**：
- 圆角：12pt
- 内边距：16pt
- 背景：`secondarySystemBackground`
- 阴影：浅（`opacity 0.08`）
- 标题：`.headline`
- 进度条：高度 6pt，圆角 3pt，颜色跟 status
- 百分比：`.subheadline` + `.monospacedDigit()`
- 倒计时：`.caption` + `.secondary`

## 3. Provider Tab Bar

```swift
struct ProviderTabBar: View {
    @Binding var selected: Provider
    let providers: [Provider]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(providers) { provider in
                    Button {
                        selected = provider
                    } label: {
                        Text(provider.displayName)
                            .font(.subheadline)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                selected == provider
                                    ? Color.accentColor.opacity(0.2)
                                    : Color.clear,
                                in: Capsule()
                            )
                            .foregroundStyle(
                                selected == provider
                                    ? .tint
                                    : .secondary
                            )
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }
}
```

**规格**：
- 横向滚动
- 选中态：圆角胶囊 + tint 色背景（20% 透明）
- 未选中：透明 + 次要文字色

## 4. 进度条（ProgressBar）

```swift
struct QuotaProgressBar: View {
    let utilization: Double  // 0-100
    let status: QuotaStatus

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(.tertiarySystemFill))
                    .frame(height: 6)

                RoundedRectangle(cornerRadius: 3)
                    .fill(color(for: status))
                    .frame(width: geo.size.width * CGFloat(utilization / 100),
                           height: 6)
            }
        }
        .frame(height: 6)
    }
}
```

**规格**：
- 高度：6pt
- 圆角：3pt
- 底色：`tertiarySystemFill`
- 进度色：跟 `status` 映射

## 5. Status Badge

```swift
struct StatusBadge: View {
    let status: QuotaStatus

    var body: some View {
        Text(status.rawValue)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color(for: status).opacity(0.15),
                        in: Capsule())
            .foregroundStyle(color(for: status))
    }
}
```

**规格**：
- 文字：`.caption2`
- 背景：status 色 15% 透明
- 文字色：status 色
- 形状：圆角胶囊（`Capsule`）

## 6. 倒计时文本（CountdownText）

```swift
func formatCountdown(_ seconds: TimeInterval) -> String {
    let h = Int(seconds) / 3600
    let m = (Int(seconds) % 3600) / 60
    if h > 0 {
        return "\(h)h \(m)m"
    } else if m > 0 {
        return "\(m)m"
    } else {
        return "\(Int(seconds))s"
    }
}
```

**格式**：
- `>1h`：`3h 24m`
- `1h-1m`：`45m`
- `<1m`：`42s`

## 7. 输入框（TextField / SecureField）

iOS 标准控件，加圆角背景即可：

```swift
HStack {
    Image(systemName: "person")
    TextField("用户名", text: $username)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
}
.padding(12)
.background(Color(.tertiarySystemFill),
            in: RoundedRectangle(cornerRadius: 10))
```

**规格**：
- 内边距：12pt
- 圆角：10pt
- 背景：`tertiarySystemFill`

## 8. Loading / Error / Empty

详见 [states.md](./states.md)。

## References

- [screens.md](./screens.md) — 屏幕规格
- [../tokens.md](../tokens.md) — 设计令牌