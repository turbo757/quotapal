//
//  LocalCollectors.swift
//  QuotaPalKit
//
//  clean-room 本地采集器（仅 macOS）：读本机 OAuth token → 调 provider 官方 usage 接口
//  → 产出本地存储与展示共用的 `ProviderSnapshotResponse`。
//
//  产出 snapshot（而非直接产出卡片），让 Agent、SQLite、通知与菜单栏展示
//  复用同一份数据模型和 `CardMapping.items` 映射路径。
//
//  「事实」来源（响应字段已用本机真实响应坐实）：
//  - Claude：`api.anthropic.com/api/oauth/usage`（Bearer + anthropic-beta: oauth-2025-04-20）
//            → five_hour / seven_day .utilization(0–100) + .resets_at(ISO8601)
//  - Codex ：`chatgpt.com/backend-api/wham/usage`（Bearer + chatgpt-account-id）
//            → rate_limit.primary_window / secondary_window .used_percent + .reset_at(epoch)
//

#if os(macOS)
import Foundation

/// 单个 provider 的本地采集协议。
protocol LocalCollector: Sendable {
    /// 合成的身份信息，供 CardMapping 和 provider 健康状态展示使用。
    var providerStatus: ProviderStatus { get }
    /// 成功返回 QuotaPal snapshot；失败抛错（由调用方降级）。
    func collectSnapshot() async throws -> ProviderSnapshotResponse
    /// 本机是否配置过该 provider。未配置的不进面板，避免一堆「不可用」占位卡；
    /// 配置了但出故障的仍会展示，故障不能被静默隐藏。
    var isConfigured: Bool { get }
}

extension LocalCollector {
    var provider: Provider { providerStatus.provider ?? .anthropic }
    /// 默认已配置：新增 collector 不会因忘记实现而被静默隐藏。
    var isConfigured: Bool { true }
}

/// 采集层网络/解码错误。
enum LocalCollectError: LocalizedError {
    case http(Int)
    case decode(String)

    var errorDescription: String? {
        switch self {
        case .http(let code): return String(format: L("collect.httpError"), code)
        case .decode(let detail): return String(format: L("collect.decodeError"), detail)
        }
    }
}

/// 合成一个「已配置、可见、轮询中」的 ProviderStatus（本地采集恒为真）。
func makeLocalProviderStatus(provider: Provider, name: String) -> ProviderStatus {
    ProviderStatus(
        key: provider.rawValue, name: name, description: L("provider.localCollection"),
        configured: true, autoDetectable: true,
        pollingEnabled: true, dashboardVisible: true, isPolling: true
    )
}

// MARK: - 共享工具

private enum CollectorHTTP {
    static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 15
        cfg.waitsForConnectivity = false
        return URLSession(configuration: cfg)
    }()

    static func get(_ url: URL, headers: [String: String]) async throws -> Data {
        var req = URLRequest(url: url)
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw LocalCollectError.http(-1)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw LocalCollectError.http(http.statusCode)
        }
        return data
    }

    static func postJSON(_ url: URL, headers: [String: String], body: Data = Data("{}".utf8)) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw LocalCollectError.http(-1)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw LocalCollectError.http(http.statusCode)
        }
        return data
    }

    /// 解析带小数秒 + 时区偏移的 ISO8601（如 Claude 的 resets_at）。
    static let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static func parseDate(_ value: Any?) -> Date? {
        switch value {
        case let date as Date:
            return date
        case let string as String:
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            if let date = iso8601.date(from: trimmed) { return date }
            let fallback = ISO8601DateFormatter()
            fallback.formatOptions = [.withInternetDateTime]
            if let date = fallback.date(from: trimmed) { return date }
            if let millis = Double(trimmed) { return Date(timeIntervalSince1970: millis / 1000) }
            return nil
        case let number as NSNumber:
            return Date(timeIntervalSince1970: number.doubleValue / 1000)
        default:
            return nil
        }
    }
}

private func quotaStatus(percent: Double) -> QuotaStatus {
    switch percent {
    case 95...: return .critical
    case 80...: return .danger
    case 50...: return .warning
    default: return .healthy
    }
}

private func timeUntilResetText(_ date: Date?) -> String? {
    guard let date else { return nil }
    let seconds = max(0, Int(date.timeIntervalSinceNow))
    let hours = seconds / 3600
    let minutes = (seconds % 3600) / 60
    if hours >= 24 { return "\(hours / 24)d \(hours % 24)h" }
    if hours > 0 { return "\(hours)h \(minutes)m" }
    return "\(minutes)m"
}

// MARK: - Claude Code

struct ClaudeUsageCollector: LocalCollector {
    let providerStatus = makeLocalProviderStatus(provider: .anthropic, name: "Claude")
    var isConfigured: Bool { ClaudeCredentials.isConfigured }

    private struct Usage: Decodable {
        struct Window: Decodable {
            let utilization: Double
            let resets_at: String?
        }
        let five_hour: Window?
        let seven_day: Window?
    }

    func collectSnapshot() async throws -> ProviderSnapshotResponse {
        // statusline 优先：CC 桥接文件新鲜则零 API 读取（zero-429）。陈旧/缺失则回退 OAuth usage API。
        if let fromStatusline = AnthropicStatusline.read() {
            return fromStatusline
        }
        // 代理托管场景下 ClaudeCredentials.loadFresh 会抛 .proxyManaged，UI 透出明确提示。
        // token 过期时先用 refresh_token 换新并写回来源，Claude Code 未运行也能同步。
        let creds = try await ClaudeCredentials.loadFresh()
        // baseURL 默认 api.anthropic.com，可被 ~/.claude/settings.json 的 env.ANTHROPIC_BASE_URL 覆盖（代理工具场景）。
        let url = creds.baseURL.appendingPathComponent("api/oauth/usage")
        let data = try await CollectorHTTP.get(url, headers: [
            "Authorization": "Bearer \(creds.accessToken)",
            "anthropic-beta": "oauth-2025-04-20",
            "Content-Type": "application/json",
        ])
        let usage: Usage
        do { usage = try JSONDecoder().decode(Usage.self, from: data) }
        catch { throw LocalCollectError.decode("\(error)") }

        var quotas: [GenericQuota] = []
        if let w = usage.five_hour {
            quotas.append(makeQuota(name: "five_hour", displayName: L("quota.fiveHour"),
                                    percent: w.utilization,
                                    resetsAt: w.resets_at.flatMap(CollectorHTTP.iso8601.date(from:)),
                                    windowSeconds: 5 * 3600))
        }
        if let w = usage.seven_day {
            quotas.append(makeQuota(name: "seven_day", displayName: L("quota.weekly"),
                                    percent: w.utilization,
                                    resetsAt: w.resets_at.flatMap(CollectorHTTP.iso8601.date(from:)),
                                    windowSeconds: 7 * 86400))
        }
        let response = CurrentResponse(capturedAt: Date(), quotas: quotas, promo: nil)
        return .current(provider: .anthropic, response: response)
    }

    private func makeQuota(name: String, displayName: String,
                           percent: Double, resetsAt: Date?,
                           windowSeconds: Double? = nil) -> GenericQuota {
        GenericQuota(name: name, displayName: displayName, status: .healthy,
                     value: .utilization(percent), resetsAt: resetsAt,
                     windowSeconds: windowSeconds)
    }
}

// MARK: - Codex

struct CodexUsageCollector: LocalCollector {
    let providerStatus = makeLocalProviderStatus(provider: .codex, name: "Codex")
    var isConfigured: Bool { CodexCredentials.isConfigured }

    private struct Usage: Decodable {
        struct RateLimit: Decodable {
            struct Window: Decodable {
                let used_percent: Double
                let reset_at: Double?
                /// 窗口长度。同一个 primary_window 在不同套餐下含义不同
                /// （实测 Plus 账号 primary 为 604800=7 天，secondary 为 null），
                /// 所以展示名必须按该字段判定，不能按位置硬编码。
                let limit_window_seconds: Double?
            }
            let primary_window: Window?
            let secondary_window: Window?
        }
        let plan_type: String?
        let rate_limit: RateLimit?
    }

    func collectSnapshot() async throws -> ProviderSnapshotResponse {
        // token 过期时先用 refresh_token 换新并写回 auth.json，Codex CLI 长期未运行也能同步。
        let creds = try await CodexCredentials.loadFresh()
        let url = URL(string: "https://chatgpt.com/backend-api/wham/usage")!
        var headers = [
            "Authorization": "Bearer \(creds.accessToken)",
            "Content-Type": "application/json",
        ]
        if let acc = creds.accountID { headers["chatgpt-account-id"] = acc }
        let data = try await CollectorHTTP.get(url, headers: headers)
        let usage: Usage
        do { usage = try JSONDecoder().decode(Usage.self, from: data) }
        catch { throw LocalCollectError.decode("\(error)") }

        // name 是 SQLite 历史与通知账本的键，保持 primary/secondary 不变。
        // 窗口长度随快照落库，展示名在渲染时按当前语言推导（见 QuotaLabel）。
        var quotas: [GenericQuota] = []
        if let w = usage.rate_limit?.primary_window {
            quotas.append(makeQuota(name: "primary",
                                    displayName: Self.windowName(w.limit_window_seconds,
                                                                 fallback: L("quota.fiveHour")),
                                    percent: w.used_percent,
                                    resetsAt: w.reset_at.map { Date(timeIntervalSince1970: $0) },
                                    windowSeconds: w.limit_window_seconds))
        }
        if let w = usage.rate_limit?.secondary_window {
            quotas.append(makeQuota(name: "secondary",
                                    displayName: Self.windowName(w.limit_window_seconds,
                                                                 fallback: L("quota.weekly")),
                                    percent: w.used_percent,
                                    resetsAt: w.reset_at.map { Date(timeIntervalSince1970: $0) },
                                    windowSeconds: w.limit_window_seconds))
        }
        // accountId 模型为 Int，但 Codex 用字符串 user-id；映射不使用该字段，置 0。
        let response = CodexSnapshot(accountId: 0, capturedAt: Date(), creditsBalance: 0,
                                     planType: usage.plan_type ?? "", quotas: quotas)
        return .codex(response: response)
    }

    /// 由窗口长度生成展示名；后端未给该字段时回退到位置默认值。
    /// 推导逻辑收敛在 QuotaLabel，避免与渲染时那份漂移。
    static func windowName(_ seconds: Double?, fallback: String) -> String {
        guard let seconds, seconds > 0 else { return fallback }
        return QuotaLabel.window(seconds)
    }

    private func makeQuota(name: String, displayName: String,
                           percent: Double, resetsAt: Date?,
                           windowSeconds: Double? = nil) -> GenericQuota {
        GenericQuota(name: name, displayName: displayName, status: .healthy,
                     value: .utilization(percent), resetsAt: resetsAt,
                     windowSeconds: windowSeconds)
    }
}

// MARK: - Kimi Code

struct KimiUsageCollector: LocalCollector {
    let providerStatus = makeLocalProviderStatus(provider: .kimi, name: "Kimi")
    var isConfigured: Bool { KimiCredentials.isConfigured }

    func collectSnapshot() async throws -> ProviderSnapshotResponse {
        let creds = try await KimiCredentials.loadFresh()
        let url = URL(string: "https://api.kimi.com/coding/v1/usages")!
        let data = try await CollectorHTTP.get(url, headers: [
            "Authorization": "Bearer \(creds.accessToken)",
            "Accept": "application/json",
        ])
        guard let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LocalCollectError.decode("Kimi payload is not an object")
        }

        var quotas: [GenericQuota] = []
        if let usage = payload["usage"] as? [String: Any],
           let quota = quota(fromKimi: usage, name: "weekly", defaultLabel: "Weekly limit") {
            quotas.append(quota)
        }

        if let limits = payload["limits"] as? [[String: Any]] {
            for (idx, item) in limits.enumerated() {
                let detail = (item["detail"] as? [String: Any]) ?? item
                let label = limitLabel(item: item, detail: detail, index: idx)
                if let quota = quota(fromKimi: detail, name: stableName(label, fallback: "limit_\(idx + 1)"), defaultLabel: label) {
                    quotas.append(quota)
                }
            }
        }

        guard !quotas.isEmpty else {
            throw LocalCollectError.decode("Kimi usage response has no quotas")
        }
        return .current(provider: .kimi, response: CurrentResponse(capturedAt: Date(), quotas: quotas, promo: nil))
    }

    private func quota(fromKimi data: [String: Any], name: String, defaultLabel: String) -> GenericQuota? {
        let limit = numeric(data["limit"])
        var used = numeric(data["used"])
        if used == nil, let remaining = numeric(data["remaining"]), let limit {
            used = limit - remaining
        }
        guard used != nil || limit != nil else { return nil }
        let usedValue = max(0, used ?? 0)
        let limitValue = max(0, limit ?? 0)
        let percent = limitValue > 0 ? min(100, max(0, usedValue / limitValue * 100)) : 0
        let resetAt = resetDate(data)
        return GenericQuota(
            name: name,
            displayName: String(describing: data["name"] ?? data["title"] ?? defaultLabel),
            status: quotaStatus(percent: percent),
            value: .utilization(percent),
            resetsAt: resetAt,
            timeUntilReset: timeUntilResetText(resetAt),
            timeUntilResetSeconds: resetAt.map { max(0, $0.timeIntervalSinceNow) },
            source: "kimi"
        )
    }

    private func limitLabel(item: [String: Any], detail: [String: Any], index: Int) -> String {
        for key in ["name", "title", "scope"] {
            if let value = item[key] ?? detail[key] {
                return String(describing: value)
            }
        }
        let window = item["window"] as? [String: Any]
        if let duration = numeric(window?["duration"] ?? item["duration"] ?? detail["duration"]) {
            let unit = String(describing: window?["timeUnit"] ?? item["timeUnit"] ?? detail["timeUnit"] ?? "")
            if unit.contains("MINUTE"), Int(duration) % 60 == 0 { return "\(Int(duration) / 60)h limit" }
            if unit.contains("HOUR") { return "\(Int(duration))h limit" }
            if unit.contains("DAY") { return "\(Int(duration))d limit" }
        }
        return "Limit #\(index + 1)"
    }
}

// MARK: - Cursor

struct CursorUsageCollector: LocalCollector {
    let providerStatus = makeLocalProviderStatus(provider: .cursor, name: "Cursor")
    var isConfigured: Bool { CursorCredentials.isConfigured }

    private struct Usage: Decodable {
        struct PlanUsage: Decodable {
            let totalSpend: Double?
            let remaining: Double?
            let limit: Double?
            let autoPercentUsed: Double?
            let apiPercentUsed: Double?
            let totalPercentUsed: Double?
        }
        struct SpendLimitUsage: Decodable {
            let pooledLimit: Double?
            let pooledRemaining: Double?
            let individualLimit: Double?
            let individualRemaining: Double?
            let limitType: String?
        }
        let billingCycleEnd: String?
        let planUsage: PlanUsage?
        let spendLimitUsage: SpendLimitUsage?
        let enabled: Bool?
    }

    private struct PlanInfoResponse: Decodable {
        struct PlanInfo: Decodable { let planName: String? }
        let planInfo: PlanInfo?
    }

    private struct CreditGrants: Decodable {
        let hasCreditGrants: Bool?
        let totalCents: String?
        let usedCents: String?
    }

    private struct Stripe: Decodable {
        let customerBalance: Double?
    }

    func collectSnapshot() async throws -> ProviderSnapshotResponse {
        let creds = try await CursorCredentials.loadFresh()
        let token = creds.accessToken
        let usageData = try await connectPost(path: "/aiserver.v1.DashboardService/GetCurrentPeriodUsage", token: token)
        let usage = try JSONDecoder().decode(Usage.self, from: usageData)

        let planInfo: PlanInfoResponse?
        do {
            let planData = try await connectPost(path: "/aiserver.v1.DashboardService/GetPlanInfo", token: token)
            planInfo = try JSONDecoder().decode(PlanInfoResponse.self, from: planData)
        } catch {
            planInfo = nil
        }
        let planName = planInfo?.planInfo?.planName ?? ""
        let accountType = determineAccountType(planName: planName, usage: usage)

        var quotas: [GenericQuota]
        if accountType == "enterprise", let requestQuotas = try? await fetchRequestUsage(token: token), !requestQuotas.isEmpty {
            quotas = requestQuotas
        } else {
            quotas = standardQuotas(usage: usage, accountType: accountType)
        }
        if let creditData = try? await connectPost(path: "/aiserver.v1.DashboardService/GetCreditGrantsBalance", token: token),
           let stripeData = try? await fetchStripe(token: token),
           let credits = try? JSONDecoder().decode(CreditGrants.self, from: creditData),
           let stripe = try? JSONDecoder().decode(Stripe.self, from: stripeData) {
            quotas += creditQuotas(credits: credits, stripe: stripe)
        }

        guard !quotas.isEmpty else {
            throw LocalCollectError.decode("Cursor usage response has no quotas")
        }
        return .current(provider: .cursor, response: CurrentResponse(capturedAt: Date(), quotas: quotas, promo: nil))
    }

    private func connectPost(path: String, token: String) async throws -> Data {
        try await CollectorHTTP.postJSON(URL(string: "https://api2.cursor.sh\(path)")!, headers: [
            "Authorization": "Bearer \(token)",
            "Connect-Protocol-Version": "1",
        ])
    }

    private func fetchStripe(token: String) async throws -> Data {
        guard let userID = jwtSubject(token) else { throw LocalCollectError.decode("Cursor JWT has no subject") }
        let cookie = "WorkosCursorSessionToken=\(userID.urlQueryEscaped)%3A%3A\(token.urlQueryEscaped)"
        return try await CollectorHTTP.get(URL(string: "https://cursor.com/api/auth/stripe")!, headers: ["Cookie": cookie])
    }

    private func fetchRequestUsage(token: String) async throws -> [GenericQuota] {
        guard let userID = jwtSubject(token) else { throw LocalCollectError.decode("Cursor JWT has no subject") }
        let cookie = "WorkosCursorSessionToken=\(userID.urlQueryEscaped)%3A%3A\(token.urlQueryEscaped)"
        let url = URL(string: "https://cursor.com/api/usage?user=\(userID.urlQueryEscaped)")!
        let data = try await CollectorHTTP.get(url, headers: ["Cookie": cookie])
        guard let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LocalCollectError.decode("Cursor request usage payload is not an object")
        }
        return payload.compactMap { key, value in
            guard key != "startOfMonth",
                  let object = value as? [String: Any],
                  let used = numeric(object["numRequests"]),
                  let limit = numeric(object["maxRequestUsage"]) else { return nil }
            let percent = limit > 0 ? used / limit * 100 : 0
            return genericQuota(
                name: "requests_\(stableName(key, fallback: key))",
                displayName: "\(key) Requests",
                percent: percent,
                used: used,
                limit: limit,
                format: "count",
                resetAt: nil
            )
        }
    }

    private func standardQuotas(usage: Usage, accountType: String) -> [GenericQuota] {
        guard let plan = usage.planUsage else { return [] }
        let resetAt = usage.billingCycleEnd.flatMap { Double($0) }.map { Date(timeIntervalSince1970: $0 / 1000) }
        var quotas: [GenericQuota] = []

        let limit = plan.limit ?? 0
        let used = plan.totalSpend ?? max(0, limit - (plan.remaining ?? 0))
        let percent = plan.totalPercentUsed ?? (limit > 0 ? used / limit * 100 : 0)
        if percent > 0 || limit > 0 {
            quotas.append(genericQuota(name: "total_usage", displayName: "Total Usage",
                                       percent: percent, used: used / 100, limit: limit / 100,
                                       format: accountType == "team" ? "dollars" : "percent",
                                       resetAt: resetAt))
        }
        quotas.append(genericQuota(name: "auto_usage", displayName: "Auto Mode",
                                   percent: plan.autoPercentUsed ?? 0, resetAt: resetAt))
        quotas.append(genericQuota(name: "api_usage", displayName: "API Usage",
                                   percent: plan.apiPercentUsed ?? 0, resetAt: resetAt))

        if let spend = usage.spendLimitUsage {
            let spendLimit = spend.individualLimit ?? spend.pooledLimit ?? 0
            let remaining = spend.individualRemaining ?? spend.pooledRemaining ?? 0
            if spendLimit > 0 {
                let spendUsed = max(0, spendLimit - remaining)
                quotas.append(genericQuota(name: "on_demand", displayName: "On-Demand",
                                           percent: spendUsed / spendLimit * 100,
                                           used: spendUsed / 100, limit: spendLimit / 100,
                                           format: "dollars", resetAt: nil))
            }
        }
        return quotas
    }

    private func creditQuotas(credits: CreditGrants, stripe: Stripe) -> [GenericQuota] {
        let grantTotal = credits.hasCreditGrants == true ? Double(credits.totalCents ?? "") ?? 0 : 0
        let used = credits.hasCreditGrants == true ? Double(credits.usedCents ?? "") ?? 0 : 0
        let stripeBalance = max(0, -(stripe.customerBalance ?? 0))
        let total = grantTotal + stripeBalance
        guard total > 0 else { return [] }
        return [genericQuota(name: "credits", displayName: "Credits",
                             percent: used / total * 100, used: used / 100,
                             limit: total / 100, format: "dollars", resetAt: nil)]
    }

    private func determineAccountType(planName: String, usage: Usage) -> String {
        let plan = planName.lowercased()
        if plan == "team" || plan == "business" ||
            usage.spendLimitUsage?.limitType == "team" ||
            (usage.spendLimitUsage?.pooledLimit ?? 0) > 0 {
            return "team"
        }
        if plan == "enterprise" { return "enterprise" }
        return "individual"
    }
}

// MARK: - MiniMax

struct MiniMaxUsageCollector: LocalCollector {
    let providerStatus = makeLocalProviderStatus(provider: .minimax, name: "MiniMax")
    var isConfigured: Bool { MiniMaxCredentials.isConfigured }

    func collectSnapshot() async throws -> ProviderSnapshotResponse {
        let creds = try MiniMaxCredentials.load()
        let data = try await CollectorHTTP.get(Self.endpoint(region: creds.region), headers: [
            "Authorization": "Bearer \(creds.apiKey)",
            "Accept": "application/json",
            "Content-Type": "application/json",
        ])
        return .minimax(response: try MiniMaxUsageParser.parse(data))
    }

    /// MiniMax 2026-06 将 Coding Plan 升级为 Token Plan；旧
    /// `/v1/api/openplatform/coding_plan/remains` 现在要求网页 Cookie，不能再用 Bearer key。
    static func endpoint(region: String) -> URL {
        let origin = region == "cn" ? "https://api.minimaxi.com" : "https://api.minimax.io"
        return URL(string: "\(origin)/v1/token_plan/remains")!
    }
}

/// MiniMax Token Plan 响应兼容解析。
///
/// 当前端点可能把旧 `model_remains` 包在 `data` 下，也可能直接返回共享池的
/// `used/total` 或百分比字段。保留旧模型数组支持，并把 provider 含义相反的
/// `usage_percent`（剩余百分比）统一转换为已用百分比。
enum MiniMaxUsageParser {
    static func parse(_ data: Data, capturedAt: Date = Date()) throws -> MiniMaxSnapshot {
        guard let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LocalCollectError.decode("MiniMax payload is not an object")
        }
        if let base = payload["base_resp"] as? [String: Any],
           let code = numeric(base["status_code"]), code != 0 {
            let message = (base["status_msg"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let suffix = message.flatMap { $0.isEmpty ? nil : ": \($0)" } ?? ""
            throw LocalCollectError.decode("MiniMax API error \(Int(code))\(suffix)")
        }

        let body = payload["data"] as? [String: Any] ?? payload
        let models = body["model_remains"] as? [[String: Any]]
            ?? payload["model_remains"] as? [[String: Any]]
            ?? []
        var quotas: [MiniMaxQuota] = []
        var weekly: [MiniMaxQuota] = []

        for model in models {
            guard let name = model["model_name"] as? String, !name.isEmpty else { continue }
            if let quota = minimaxQuota(model: model, name: name, capturedAt: capturedAt, weekly: false) {
                quotas.append(quota)
            }
            if let quota = minimaxQuota(model: model, name: "\(name)_weekly", capturedAt: capturedAt, weekly: true) {
                weekly.append(quota)
            }
        }

        // 当前 Token Plan 也会把与 model_remains 相同的 current_interval/current_weekly
        // 字段直接放在 data 根层；这种形状仍应保留 5h + weekly 两个窗口。
        if models.isEmpty {
            if let quota = minimaxQuota(model: body, name: "Token Plan", capturedAt: capturedAt, weekly: false) {
                quotas.append(quota)
            }
            if let quota = minimaxQuota(model: body, name: "Token Plan_weekly", capturedAt: capturedAt, weekly: true) {
                weekly.append(quota)
            }
        }

        // 新 Token Plan 共享池形状不一定带 model_remains。扫描有限层级，选择最像
        // usage window 的记录并合成为单张额度卡；不会无界遍历未知响应。
        if quotas.isEmpty, weekly.isEmpty,
           let candidate = bestUsageCandidate(in: body),
           let quota = genericQuota(candidate.record, path: candidate.path, capturedAt: capturedAt) {
            if quota.isWeekly == true {
                weekly.append(quota)
            } else {
                quotas.append(quota)
            }
        }

        guard !quotas.isEmpty || !weekly.isEmpty else {
            throw LocalCollectError.decode("MiniMax response has no quotas")
        }
        return MiniMaxSnapshot(
            capturedAt: capturedAt,
            quotas: quotas,
            weeklyQuotas: weekly.isEmpty ? nil : weekly,
            sharedQuota: hasSharedMiniMaxPool(quotas)
        )
    }

    private static func minimaxQuota(
        model: [String: Any], name: String, capturedAt: Date, weekly: Bool
    ) -> MiniMaxQuota? {
        let prefix = weekly ? "current_weekly" : "current_interval"
        let totalKey = "\(prefix)_total_count"
        let remainingKey = "\(prefix)_usage_count"
        let percentKey = "\(prefix)_remaining_percent"

        var total = numeric(model[totalKey]) ?? 0
        var remaining = numeric(model[remainingKey]) ?? 0
        var used = numeric(model["\(prefix)_used_count"]) ?? max(0, total - remaining)
        if total == 0, let remainingPercent = firstNumber(model, keys: [percentKey, "usage_percent", "usagePercent"]) {
            remaining = normalizedPercent(remainingPercent)
            total = 100
            used = 100 - remaining
        }
        guard total > 0 || used > 0 else { return nil }

        let resetAt: Date?
        if let remains = numeric(model[weekly ? "weekly_remains_time" : "remains_time"]), remains > 0 {
            resetAt = capturedAt.addingTimeInterval(remains / 1000)
        } else {
            resetAt = miniMaxDate(firstValue(model, keys: weekly
                ? ["weekly_end_time", "weeklyEndTime", "reset_at", "resetAt"]
                : ["end_time", "endTime", "reset_at", "resetAt"]))
        }
        let percent = total > 0 ? clampedPercent(used / total * 100) : 0
        return MiniMaxQuota(
            name: name,
            displayName: weekly ? "\(name.replacingOccurrences(of: "_weekly", with: "")) Weekly" : name,
            status: quotaStatus(percent: percent),
            isWeekly: weekly,
            used: used,
            remaining: remaining,
            total: total,
            usagePercent: percent,
            currentRate: nil,
            projectedUsage: nil,
            resetAt: resetAt,
            timeUntilReset: timeUntilResetText(resetAt),
            timeUntilResetSeconds: resetAt.map { max(0, $0.timeIntervalSinceNow) },
            windowStart: miniMaxDate(model[weekly ? "weekly_start_time" : "start_time"]),
            windowEnd: miniMaxDate(model[weekly ? "weekly_end_time" : "end_time"])
        )
    }

    private struct Candidate {
        let record: [String: Any]
        let path: [String]
        let score: Int
        let depth: Int
    }

    private static func bestUsageCandidate(in root: [String: Any]) -> Candidate? {
        var queue: [(value: Any, path: [String], depth: Int)] = [(root, [], 0)]
        var candidates: [Candidate] = []
        var scanned = 0

        while !queue.isEmpty, scanned < 60 {
            let next = queue.removeFirst()
            scanned += 1
            guard next.depth <= 4 else { continue }

            if let record = next.value as? [String: Any] {
                let score = usageScore(record)
                if score > 0 {
                    candidates.append(Candidate(record: record, path: next.path,
                                                score: score, depth: next.depth))
                }
                if next.depth < 4 {
                    for (key, value) in record {
                        if value is [String: Any] || value is [Any] {
                            queue.append((value, next.path + [key], next.depth + 1))
                        }
                    }
                }
            } else if let array = next.value as? [Any], next.depth < 4 {
                for value in array where value is [String: Any] || value is [Any] {
                    queue.append((value, next.path, next.depth + 1))
                }
            }
        }

        return candidates.sorted {
            $0.score == $1.score ? $0.depth < $1.depth : $0.score > $1.score
        }.first
    }

    private static func usageScore(_ record: [String: Any]) -> Int {
        var score = 0
        if firstNumber(record, keys: usedPercentKeys + remainingPercentKeys) != nil { score += 4 }
        if firstNumber(record, keys: totalKeys) != nil { score += 3 }
        if firstNumber(record, keys: usedKeys + remainingKeys) != nil { score += 2 }
        if firstValue(record, keys: resetKeys) != nil { score += 1 }
        return score
    }

    private static func genericQuota(
        _ record: [String: Any], path: [String], capturedAt: Date
    ) -> MiniMaxQuota? {
        let totalValue = firstNumber(record, keys: totalKeys)
        let explicitUsed = firstNumber(record, keys: usedKeys)
        let explicitRemaining = firstNumber(record, keys: remainingKeys)

        var total = totalValue ?? 0
        var used: Double?
        if let explicitUsed {
            used = explicitUsed
        } else if let totalValue, let explicitRemaining {
            used = totalValue - explicitRemaining
        }

        var percent: Double?
        if let totalValue, totalValue > 0, let used {
            percent = clampedPercent(used / totalValue * 100)
        } else if let raw = firstNumber(record, keys: usedPercentKeys) {
            percent = normalizedPercent(raw)
        } else if let raw = firstNumber(record, keys: remainingPercentKeys) {
            percent = clampedPercent(100 - normalizedPercent(raw))
        }
        guard let percent else { return nil }

        if total <= 0 {
            total = 100
            used = percent
        }
        let usedValue = min(total, max(0, used ?? total * percent / 100))
        let remaining = max(0, total - usedValue)
        let resetAt = miniMaxDate(firstValue(record, keys: resetKeys))
        let windowStart = miniMaxDate(firstValue(record, keys: ["start_time", "startTime", "window_start", "windowStart"]))
        let windowEnd = miniMaxDate(firstValue(record, keys: ["end_time", "endTime", "window_end", "windowEnd"]))
        let isWeekly = path.contains { $0.lowercased().contains("week") }
            || firstValue(record, keys: ["is_weekly", "isWeekly"]) as? Bool == true
        let windowHours = firstNumber(record, keys: ["window_hours", "windowHours", "duration_hours", "durationHours"])
        let displayName: String
        if isWeekly || (windowHours ?? 0) >= 24 * 6 {
            displayName = "Token Plan Weekly"
        } else if let windowHours, windowHours > 0 {
            displayName = "Token Plan \(formatHours(windowHours))h"
        } else {
            displayName = "Token Plan 5h"
        }

        return MiniMaxQuota(
            name: isWeekly ? "token_plan_weekly" : "token_plan",
            displayName: displayName,
            status: quotaStatus(percent: percent),
            isWeekly: isWeekly,
            used: usedValue,
            remaining: remaining,
            total: total,
            usagePercent: percent,
            currentRate: nil,
            projectedUsage: nil,
            resetAt: resetAt,
            timeUntilReset: timeUntilResetText(resetAt),
            timeUntilResetSeconds: resetAt.map { max(0, $0.timeIntervalSinceNow) },
            windowStart: windowStart,
            windowEnd: windowEnd
        )
    }

    private static let usedPercentKeys = [
        "used_percent", "usedPercent", "used_rate", "usedRate",
        "usage_rate", "usageRate", "used_ratio", "usedRatio", "usage_ratio", "usageRatio",
    ]
    private static let remainingPercentKeys = [
        "usage_percent", "usagePercent", "remaining_percent", "remainingPercent",
    ]
    private static let usedKeys = [
        "used", "usage", "used_amount", "usedAmount", "used_tokens", "usedTokens",
        "used_quota", "usedQuota", "used_times", "usedTimes", "consumed",
    ]
    private static let totalKeys = [
        "total", "total_amount", "totalAmount", "total_tokens", "totalTokens",
        "total_quota", "totalQuota", "total_times", "totalTimes",
        "current_interval_total_count", "currentIntervalTotalCount",
        "current_weekly_total_count", "currentWeeklyTotalCount",
        "limit", "quota", "max",
    ]
    private static let remainingKeys = [
        "remain", "remaining", "remain_amount", "remainingAmount", "remaining_amount",
        "remain_tokens", "remainingTokens", "remaining_tokens", "remain_quota",
        "remainingQuota", "remaining_quota", "remain_times", "remainingTimes", "remaining_times",
        "current_interval_usage_count", "currentIntervalUsageCount",
        "current_weekly_usage_count", "currentWeeklyUsageCount",
    ]
    private static let resetKeys = [
        "reset_at", "resetAt", "reset_time", "resetTime", "next_reset_at", "nextResetAt",
        "next_reset_time", "nextResetTime", "expires_at", "expiresAt", "end_time", "endTime",
        "window_end", "windowEnd",
    ]

    private static func firstNumber(_ record: [String: Any], keys: [String]) -> Double? {
        for key in keys {
            if let value = numeric(record[key]), value.isFinite { return value }
        }
        return nil
    }

    private static func firstValue(_ record: [String: Any], keys: [String]) -> Any? {
        for key in keys {
            if let value = record[key] { return value }
        }
        return nil
    }

    private static func normalizedPercent(_ raw: Double) -> Double {
        clampedPercent(raw <= 1 ? raw * 100 : raw)
    }

    private static func clampedPercent(_ value: Double) -> Double {
        min(100, max(0, value))
    }

    private static func miniMaxDate(_ value: Any?) -> Date? {
        if let raw = numeric(value), raw.isFinite {
            let seconds = raw < 1_000_000_000_000 ? raw : raw / 1000
            let date = Date(timeIntervalSince1970: seconds)
            return date.timeIntervalSince1970.isFinite ? date : nil
        }
        return CollectorHTTP.parseDate(value)
    }

    private static func formatHours(_ hours: Double) -> String {
        hours.rounded() == hours ? String(Int(hours)) : String(format: "%.1f", hours)
    }
}

// MARK: - Gemini CLI

struct GeminiUsageCollector: LocalCollector {
    let providerStatus = makeLocalProviderStatus(provider: .gemini, name: "Gemini")
    var isConfigured: Bool { GeminiCredentials.isConfigured }

    fileprivate struct QuotaResponse: Decodable {
        fileprivate struct Bucket: Decodable {
            let remainingFraction: Double
            let resetTime: String?
            let modelId: String
        }
        let buckets: [Bucket]
    }

    private struct TierResponse: Decodable {
        let cloudaicompanionProject: String?
    }

    func collectSnapshot() async throws -> ProviderSnapshotResponse {
        let creds = try await GeminiCredentials.loadFresh()
        let project = try? await fetchProject(token: creds.accessToken)
        var body = Data("{}".utf8)
        if let project, !project.isEmpty {
            body = try JSONSerialization.data(withJSONObject: ["project": project])
        }
        let data = try await CollectorHTTP.postJSON(
            URL(string: "https://cloudcode-pa.googleapis.com/v1internal:retrieveUserQuota")!,
            headers: [
                "Authorization": "Bearer \(creds.accessToken)",
                "User-Agent": "QuotaPal/0.10",
            ],
            body: body
        )
        let response = try JSONDecoder().decode(QuotaResponse.self, from: data)
        let quotas = aggregateGemini(response.buckets).map { bucket in
            let percent = min(100, max(0, (1 - bucket.remaining) * 100))
            return GenericQuota(
                name: bucket.id,
                displayName: bucket.displayName,
                status: quotaStatus(percent: percent),
                value: .utilization(percent),
                resetsAt: bucket.resetAt,
                timeUntilReset: timeUntilResetText(bucket.resetAt),
                timeUntilResetSeconds: bucket.resetAt.map { max(0, $0.timeIntervalSinceNow) },
                source: "gemini"
            )
        }
        guard !quotas.isEmpty else {
            throw LocalCollectError.decode("Gemini response has no quotas")
        }
        return .current(provider: .gemini, response: CurrentResponse(capturedAt: Date(), quotas: quotas, promo: nil))
    }

    private func fetchProject(token: String) async throws -> String? {
        let body = try JSONSerialization.data(withJSONObject: [
            "metadata": [
                "ideType": "IDE_UNSPECIFIED",
                "platform": "PLATFORM_UNSPECIFIED",
                "pluginType": "GEMINI",
            ],
        ])
        let data = try await CollectorHTTP.postJSON(
            URL(string: "https://cloudcode-pa.googleapis.com/v1internal:loadCodeAssist")!,
            headers: [
                "Authorization": "Bearer \(token)",
                "User-Agent": "QuotaPal/0.10",
            ],
            body: body
        )
        return try JSONDecoder().decode(TierResponse.self, from: data).cloudaicompanionProject
    }
}

// MARK: - Shared mapping helpers

private func genericQuota(
    name: String,
    displayName: String,
    percent: Double,
    used: Double? = nil,
    limit: Double? = nil,
    format: String = "percent",
    resetAt: Date?
) -> GenericQuota {
    let value: QuotaValue
    if let used, let limit, limit > 0, format != "percent" {
        value = .usage(used: used, limit: limit, format: format)
    } else {
        value = .utilization(min(100, max(0, percent)))
    }
    return GenericQuota(
        name: name,
        displayName: displayName,
        status: quotaStatus(percent: min(100, max(0, percent))),
        value: value,
        resetsAt: resetAt,
        timeUntilReset: timeUntilResetText(resetAt),
        timeUntilResetSeconds: resetAt.map { max(0, $0.timeIntervalSinceNow) }
    )
}

private func numeric(_ value: Any?) -> Double? {
    switch value {
    case let number as NSNumber: return number.doubleValue
    case let string as String: return Double(string.trimmingCharacters(in: .whitespacesAndNewlines))
    default: return nil
    }
}

private func resetDate(_ data: [String: Any]) -> Date? {
    for key in ["reset_at", "resetAt", "reset_time", "resetTime"] {
        if let date = CollectorHTTP.parseDate(data[key]) { return date }
    }
    for key in ["reset_in", "resetIn", "ttl"] {
        if let seconds = numeric(data[key]) { return Date().addingTimeInterval(seconds) }
    }
    return nil
}

private func stableName(_ label: String, fallback: String) -> String {
    let cleaned = label.lowercased().map { ch -> Character in
        ch.isLetter || ch.isNumber ? ch : "_"
    }
    let text = String(cleaned).split(separator: "_").joined(separator: "_")
    return text.isEmpty ? fallback : text
}

private func hasSharedMiniMaxPool(_ quotas: [MiniMaxQuota]) -> Bool {
    guard let first = quotas.first, quotas.count > 1 else { return false }
    return quotas.dropFirst().allSatisfy {
        $0.total == first.total &&
        $0.used == first.used &&
        abs(($0.resetAt?.timeIntervalSince1970 ?? 0) - (first.resetAt?.timeIntervalSince1970 ?? 0)) < 1
    }
}

private func jwtSubject(_ token: String) -> String? {
    let parts = token.split(separator: ".")
    guard parts.count > 1 else { return nil }
    var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+")
        .replacingOccurrences(of: "_", with: "/")
    while payload.count % 4 != 0 { payload.append("=") }
    guard let data = Data(base64Encoded: payload),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let sub = json["sub"] as? String else { return nil }
    if let pipe = sub.lastIndex(of: "|") {
        return String(sub[sub.index(after: pipe)...])
    }
    return sub
}

private struct GeminiFamilyBucket {
    let id: String
    let displayName: String
    let remaining: Double
    let resetAt: Date?
}

private func aggregateGemini(_ buckets: [GeminiUsageCollector.QuotaResponse.Bucket]) -> [GeminiFamilyBucket] {
    var grouped: [String: GeminiFamilyBucket] = [:]
    for bucket in buckets {
        let family = geminiFamily(bucket.modelId)
        let reset = bucket.resetTime.flatMap { CollectorHTTP.iso8601.date(from: $0) }
        if let existing = grouped[family] {
            let resetAt: Date?
            if let existingReset = existing.resetAt, let reset {
                resetAt = min(existingReset, reset)
            } else {
                resetAt = existing.resetAt ?? reset
            }
            grouped[family] = GeminiFamilyBucket(
                id: family,
                displayName: geminiFamilyDisplayName(family),
                remaining: existing.remaining,
                resetAt: resetAt
            )
        } else {
            grouped[family] = GeminiFamilyBucket(
                id: family,
                displayName: geminiFamilyDisplayName(family),
                remaining: bucket.remainingFraction,
                resetAt: reset
            )
        }
    }
    let order = ["pro": 0, "flash": 1, "flash_lite": 2]
    return grouped.values.sorted {
        (order[$0.id] ?? 100, $0.id) < (order[$1.id] ?? 100, $1.id)
    }
}

private func geminiFamily(_ modelID: String) -> String {
    let lower = modelID.lowercased()
    if lower.contains("flash"), lower.contains("lite") { return "flash_lite" }
    if lower.contains("pro") { return "pro" }
    if lower.contains("flash") { return "flash" }
    return modelID
}

private func geminiFamilyDisplayName(_ family: String) -> String {
    switch family {
    case "pro": return "Gemini Pro"
    case "flash": return "Gemini Flash"
    case "flash_lite": return "Gemini Flash Lite"
    default: return family
    }
}

private extension String {
    var urlQueryEscaped: String {
        addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? self
    }
}
#endif
