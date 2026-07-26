# docs/design/mobile/ — iOS 端设计规范

> **2.0 设计资料。** 1.0 不含 iOS target 或移动端运行代码。端无关规则见 [../tokens.md](../tokens.md)。

## 内容

| 文档 | 内容 |
|---|---|
| [README.md](./README.md) | 本文档（移动端索引） |
| [screens.md](./screens.md) | 屏幕规格（Login / Dashboard / Detail） |
| [components.md](./components.md) | 组件库（卡片 / 按钮 / tab / 进度条） |
| [states.md](./states.md) | 状态设计（loading / empty / error / success） |
| [api-mapping.md](./api-mapping.md) | 视图 ↔ QuotaPal Local API 映射 |

## 设计原则（iOS 端特有）

1. **遵循 HIG**（Apple Human Interface Guidelines）
2. **NavigationStack 优先**（不用 deprecated NavigationView）
3. **SF Symbols 系统图标**
4. **Dynamic Type 自动适配**

## 与端无关规范的关系

- 颜色 / 字号 / 间距 / 圆角：从 [../tokens.md](../tokens.md) 引用
- iOS 特有：导航 / 手势 / 系统集成（这个目录）

## References

- [../tokens.md](../tokens.md) — 端无关令牌
- [../../architecture/overview.md](../../architecture/overview.md) — 整体架构
- [../../architecture/data-model.md](../../architecture/data-model.md) — 数据模型
