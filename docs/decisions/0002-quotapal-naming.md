# 0002. 项目命名：QuotaPal

**Status**: Accepted
**Date**: 2026-06-19
**Deciders**: 用户 + Mavis

## Context

需要一个**与 legacy-collector 无关**的项目名（避免品牌 / 商标联想）。用户提了"类似 token 钱包"的想法，希望有"伙伴"调性。

约束：
- 不与 legacy-collector / onllm 同名或近名
- 不暗示是 legacy-collector 官方产品
- 体现"AI 配额查看工具"含义
- 自用项目优先，商标 / 全球可用性次要

## Decision

**项目名：QuotaPal**

含义："配额伙伴"（Quota + Pal）。Pal 在英文中是 casual 的"朋友 / 伙伴"，比 buddy 更轻盈。

调性：友好、拟人、温暖，呼应用户"自用 + 跑通流程"的场景定位。

## Consequences

### 正面

- **含义准确**：Quota（AI 用量限额）+ Pal（伙伴），一听就懂
- **调性契合自用**：拟人化名字比"钱包"更友好
- **品牌迁移成本低**：未来公开发布 / 商业化，QuotaPal 也 hold 住
- **Logo 设计简单**：Q 字母 + 拟人图标都容易做
- **跟 legacy-collector 完全切断**：不沾 GPL 联想

### 负面

- **Pal 需要轻度 teach**：英文非母语用户可能先不知道 pal 是"朋友"
- **商标风险未查**：用户明确表示不需要查商标，自担风险
- **可能被占用**：GitHub / App Store 上可能有同名词条（未查）

### 风险

- **GitHub 同名 repo**（未查）：如果有同名项目，可能需要加前缀
- **App Store 同名 app**（未查）：上架时如果已有同名会被拒
- **商标纠纷**（极小概率）：Quota + Pal 是通用词汇，几乎不可能被注册保护

## Alternatives Considered

### 候选 1：QuotaWallet

- **含义**：配额钱包
- **优点**：自我解释最强（Quota + Wallet = 配额钱包）
- **缺点**：调性略"财务工具"，对自用场景 overkill
- **未选**：调性不够友好

### 候选 2：AIQuota

- **含义**：AI 配额
- **优点**：2 单词极简
- **缺点**：略 generic，无品牌感
- **未选**：缺乏个性

### 候选 3：FuelGauge

- **含义**：油表
- **优点**：隐喻最贴切（像汽车油表看 AI 余量），完美对应"无通知也能 work"
- **缺点**：单字 + 单词极短，但 Mavis 个人最爱，用户未选
- **未选**：用户更倾向拟人调性

### 候选 4：AIQ

- **含义**：AI Quota 缩写
- **优点**：超短，IQ 同音，"AI 智商"双关
- **缺点**：需要 teach（AIQ = AI Quota）
- **未选**：冷启动教学成本

### 候选 5：额度钱包 / AI 余额（中文）

- **优点**：中文用户一听就懂
- **缺点**：搜索 SEO 吃亏，国际化差
- **未选**：项目主要面向英文开发场景

## References

- 用户偏好：自用优先 + 拟人调性
- 命名 brainstorm 文档：未单独成文（在本 ADR + session 对话中）
- 商标 / GitHub / App Store 同名检查：**未做**（用户决定不做）