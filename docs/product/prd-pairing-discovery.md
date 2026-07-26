# PRD：设备配对 + 网络发现

> **2.0 产品草案，不适用于 1.0。** 1.0 不含配对或网络发现代码。早期设计背景见 [历史架构调研 §5.1–§5.3](../archive/legacy-architecture-research.md)。

## 背景与问题

iOS 现状：用户**手输 Mac 的 IP + 端口 + 密码**（Basic Auth）才能连上。痛点：
- 手机上敲 IP/密码反人类；Mac 换 Wi-Fi 后 IP 变了要重输
- Basic Auth 是"浏览器多人共享"模型，与"我的两台私人设备配对"场景错配

## 目标

iOS **扫一下码即连**，之后靠 Bonjour 自动跟踪 Mac 地址，零输入、零记忆。

## 已确定方案

**扫码为主 + 6 位码兜底 + Bonjour 日常发现**。理由：
- 二维码自带 Mac 地址 → 首次连接不依赖 Bonjour，最鲁棒（mDNS 被屏蔽也能连）
- 扫码一步到位，认知负担最低
- 6 位码兜底相机不可用；Bonjour 兜底地址漂移；三者各补短板

## 范围

**本增量做**：扫码配对 + 6 位码兜底 + bearer token + 设备表（仅存储，不做踢出 UI）+ Bonjour 发现 + 替换 Basic Auth + iOS token 禁 iCloud 同步

**本增量不做**（推迟）：**设备解除/踢出 UI**、token 轮换（P2）、手输 IP、多 Mac 并行切换、跨网（蜂窝）访问

> 设备表保留（token 校验本就需存储），仅推迟踢出/解除 UI，避免日后重构。

## 双端用户流程

### A. 首次配对

**Mac 端**
1. 入口：Dashboard / 设置点「配对新设备」
2. 生成一次性 **6 位码**（5min 过期）+ **二维码**（payload 见下），显示倒计时
3. 状态：「等待设备扫码…」
4. 收到 iOS 配对请求、码校验通过 → 显示「✅ 已配对：<设备名>」
5. 异常：码 5min 未用 → 显示「已过期」+「重新生成」按钮

**iOS 端（主路径：扫码）**
1. 首次启动无配对 → 引导页「添加 Mac」
2. 点「扫码」→ 请求相机权限 → 对准 Mac 二维码
3. 解析出 host/port/code/fingerprint → `POST /pair`
4. 成功 → token 存 Keychain（禁 iCloud 同步）+ 记 Mac fingerprint → 进 Dashboard
5. 异常：
   - 相机权限被拒 → 提示去设置开启，或转「手输 6 位码」
   - 扫到码但连不上 host:port → 「确认与 Mac 同一 Wi-Fi」+ 重试
   - 码已过期（Mac 返回 401/expired）→ 「请在 Mac 上重新生成配对码」

**iOS 端（兜底：手输 6 位码）** — Bonjour 静默补地址，单台无列表
1. 点「手动输入」→ 后台静默 Bonjour 浏览
2. 分支：
   - **发现 1 台**（绝大多数）→ 直接让用户输 6 位码 → `POST /pair`，**不显示列表**
   - 发现多台 → 才展示 Mac 名称列表供选择，选中后输码
   - 0 台 → 「未发现 Mac，请确认同一 Wi-Fi，或改用扫码」
3. 后续同主路径

> 6 位码本身不含地址，必须靠 Bonjour 定位 Mac；单台时体验即"输 6 位码"一个动作。

### B. 日常连接

**iOS 端**（无需用户操作）
1. 启动 → Bonjour 浏览 → 按 fingerprint 匹配已配对的那台 Mac → 拿当前 host:port
2. 带 bearer token 拉数据
3. 异常：
   - Bonjour 没找到 → 回退上次缓存的 host:port 尝试
   - 都失败 → 「Mac 未连接，确认 Mac 已开启且同一 Wi-Fi」+ 显示上次缓存数据（标 stale）
   - token 失效 401（Mac 重装/被踢出）→ 「需重新配对」+ 跳配对页

> 设备解除/踢出 UI 本增量不做，推迟（设备表已就绪，日后加 UI 即可）。

## 数据与协议

**设备表（Mac SQLite）**
```
device_id | device_name | token_hash | paired_at | last_seen
```
仅存 token 的 hash（明文 token 仅签发时返回一次）。

**Mac 实例标识（fingerprint）**
Mac 首次启动生成稳定 `instanceID`（持久化），用于：① 二维码 fp 字段；② Bonjour TXT 记录。iOS 据此在日常连接时认出"就是这台已配对的 Mac"，无视 IP 变化。

**二维码 / 配对 payload**
```
quotapal://pair?host=<ip>&port=<port>&code=<6位>&fp=<instanceID>&v=1
```
Mac 选当前活跃网卡 IP（优先 Wi-Fi → 以太网，排除 link-local/utun）。

**配对接口**
```
POST /pair { code, deviceName, deviceId }
  → 200 { token }              校验通过，写设备表，返回明文 token（仅此一次）
  → 401                        码错误 / 已过期 / 已用
```

**鉴权**：所有数据接口改校验 `Authorization: Bearer <token>`，无效一律 401。

## 安全要求

- 配对码一次性、5min 过期
- Mac 只存 token hash；明文仅签发时返回一次
- iOS token 存 Keychain，`kSecAttrSynchronizable=false`（防新机 iCloud 恢复出未授权配对）
- server 绑 0.0.0.0 但强制 token 鉴权，未配对设备一律 401
- 仅只读数据接口 + 配对接口，无写入/控制接口

## 验收标准

- iOS 扫码完成配对，不再手输 IP/密码
- 相机不可用时，经 Bonjour + 6 位码也能完成配对
- Mac 换 Wi-Fi（IP 变）后，iOS 经 Bonjour 自动重连，无需用户操作
- 未配对设备访问数据接口一律 401

## 影响的现有代码

- `macos/QuotaPalMac/LocalServer.swift`：Basic Auth → bearer token；新增 `POST /pair`
- `QuotaPalKit/.../QuotaPalAPIClient.swift`：凭证模型加 bearer token 路径
- iOS `AppSession` / `LoginView`：URL+密码登录 → 配对流程（扫码 + 兜底）
- 新增：6 位码/二维码生成、设备表 store、Mac instanceID、Bonjour（Mac 广播 + TXT / iOS 浏览 + 匹配）

## 实现拆分（建议）

- **Step A（Mac 端 + 协议）**：instanceID + 设备表 + 6 位码/二维码生成 + `POST /pair` + bearer 鉴权 + Bonjour 广播 + 配对/设备列表 UI。用 curl + 真机 Bonjour 验证。
- **Step B（iOS 端）**：扫码（相机）+ 手输兜底 + Bonjour 浏览匹配 + 配对请求 + token Keychain + 替换登录流程。真机验证。
