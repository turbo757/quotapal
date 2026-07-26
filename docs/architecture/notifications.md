# QuotaPal 通知架构

> 状态：1.0 仅包含 Mac 本地事实事件与 reset 提醒。iOS reset 预排和跨网事实事件分别是 2.0、3.0 设计，不在当前源码。

## 1. 产品承诺边界

| 事件 | Mac 本地通知 | iOS 本地通知 | 承诺 |
|---|---|---|---|
| 接近上限 / 达到上限 | 每次成功采集后判断 | P1 依赖 burn rate 预排 | Mac 通常受 120s poll 精度约束；iOS 仅 best-effort |
| 即将刷新 | 按 `resetAt` 预排 | 每次 Dashboard 成功同步后预排 | 时间事实较可靠，但系统通知不承诺绝对准时 |
| 跨网事实阈值 | Mac 产生事实事件 | 暂不支持 | 本地增量不承诺跨网投递 |

## 2. 第一增量：Mac 事实事件

数据流：`QuotaAgent collect → QuotaStore.recordSuccess → QuotaEventSink → QuotaNotificationEvaluator → UNUserNotificationCenter`。

- 总开关默认关闭；用户在设置页主动打开后才请求系统权限。
- 设置页提供“发送测试通知”，不需要伪造 provider 用量即可验收权限与横幅。
- 接近上限默认 95%，可选 80% / 90% / 95%。
- 达到上限按 `>= 99.5%` 处理，展示文案取整为 100%。
- 即将刷新默认提前 15 分钟，可选 5 / 15 / 30 / 60 分钟。
- provider 返回的 `resetAt` 是 cycle 主键；没有 reset 时间时使用 episode 去重，并在用量回落 5% 后重新武装。
- `notification_event.event_id` 唯一约束负责跨 poll、跨重启去重。
- 账本只表示系统通知中心接受了请求，不宣称通知已经展示或被用户阅读。
- provider 采集失败时不进入事件引擎，因此不会根据陈旧值产生新告警。

## 3. iOS 第一增量：刷新提醒

数据流：`Dashboard sync → ProviderCardModel.resetAt → QuotaNotificationEvaluator → UNUserNotificationCenter`。

- 总开关默认关闭；开启时才请求 iOS 系统通知权限，拒绝后开关回滚。
- 设置页支持 reset 提醒、提前 5 / 15 / 30 / 60 分钟和“发送测试通知”。
- App 启动加载、手动刷新和下拉刷新成功后，先取消旧的 QuotaPal reset pending requests，再按最新卡片 `resetAt` 全量 reconcile。
- iOS 与 macOS 共用 `QuotaNotificationEvaluator` 的 cycle ID、文案和提前窗口规则；iOS 只从卡片生成 `.resetSoon`，不把前台同步误包装成后台实时阈值监控。
- 关闭总开关会取消 QuotaPal pending requests；系统设置中的权限仍由用户控制。
- v1 不注册 `BGAppRefresh`，也没有 APNs；若用户长期不打开或不同步 App，计划可能不是最新值。

## 4. 后续增量

### P1：iOS 预测达到上限

仅在同一 cycle 至少 3 个样本、跨度至少 10 分钟、最新样本未过期且预测时间早于 `resetAt` 时生成。文案必须包含“按当前使用速度预计”。

### 3.0：APNs Relay

- Mac 只上报本地规则引擎已经产生的事实事件。
- Relay 以 `eventID` 幂等，只保存投递所需最小字段。
- APNs payload 不是快照真相源；iOS 打开后从 CloudKit 主动读取。
- `.p8` 只存在 Relay secret store。
- 不把 Relay 接受、APNs 接受、系统展示和用户阅读混为一个状态。

## 5. 验收

- 纯规则：关闭、95%、100%、提前窗口、无 reset 回差均有单测。
- 持久化：同一 `event_id` 重复写不产生重复记录，重启后仍去重。
- 系统：权限拒绝时开关回滚；关闭通知后取消 QuotaPal pending requests。
- 运行时：用测试快照验证 95% / 100% 各一次、reset 修改会替换旧计划、采集失败不误报。
- iOS：设置页授权与测试横幅可见；同步后可在通知中心 pending requests 中观察到最新 reset 计划；修改提前时间后旧计划被替换。
