# docs/design/ — 设计规范

> 回答"UI 长什么样、规则是什么"。**按端分目录**，端无关规则放 tokens.md。

## 内容

| 文档 | 内容 |
|---|---|
| [tokens.md](./tokens.md) | 端无关设计令牌（色板 / 字号 / 间距 / 圆角 / 状态色） |
| [mobile/](./mobile/) | iOS 端设计规范 |

## 设计原则

1. **简洁优先**：自用工具，不堆装饰
2. **iOS 风格**：SF Symbols、系统色、自动深浅模式
3. **QuotaPal 统一语言**：双端使用一致的卡片、颜色和状态语义
4. **一眼看懂**：颜色 + 进度条 + 百分比 + 倒计时 = 4 维信息

## 端边界

- **mobile/**：iOS 端（v1.0 唯一端）
- **desktop/**：暂不存在（不做 Mac 菜单栏 app，见 [ADR-0004](../decisions/0004-no-mac-menubar-app.md)）
- **web/**：暂不存在（iOS app 是 native，不用 web）

## 与实现的关系

- 设计规范是**规则**，不是实现
- 实现见 [architecture/](../architecture/) 和 `ios/QuotaPal/` 代码
- 规则变更 → 先改规范 → 再改代码（保持单一权威）

## References

- [tokens.md](./tokens.md) — 端无关设计令牌
- [mobile/](./mobile/) — iOS 端规范
- [ADR-0003](../decisions/0003-ios17-min-target.md) — iOS 17 决定
