//
//  QuotaPalModels.swift
//  QuotaPal
//
//  QuotaPal macOS 本地采集、存储与展示使用的核心数据模型。
//
//  关键设计：
//  - 每个 provider 独立的 Snapshot + Quota struct（字段名差异极大）
//  - QuotaValue enum 抽象"百分比来源"差异
//  - QuotaDisplayable 协议让 UI 层只关心统一接口
//  - 内部统一用 Double 0-100 表达百分比
//

import Foundation

// MARK: - Provider

/// 支持的 AI 服务 provider
public enum Provider: String, CaseIterable, Codable, Identifiable, Sendable {
    // 🔴 P0 MVP
    case anthropic
    case codex
    case minimax
    case cursor
    case kimi

    // 🟡 P1 v1.0
    case synthetic
    case zai

    // 🟢 P2 v2.0+
    case copilot
    case gemini
    case grok
    case openrouter
    case antigravity

    public var id: String { rawValue }

    /// 显示名
    public var displayName: String {
        switch self {
        case .anthropic:    return "Anthropic"
        case .codex:        return "Codex"
        case .minimax:      return "MiniMax"
        case .cursor:       return "Cursor"
        case .kimi:         return "Kimi"
        case .synthetic:    return "Synthetic"
        case .zai:          return "Z.ai"
        case .copilot:      return "GitHub Copilot"
        case .gemini:       return "Gemini CLI"
        case .grok:         return "Grok"
        case .openrouter:   return "OpenRouter"
        case .antigravity:  return "Antigravity"
        }
    }

    /// SF Symbol 图标
    public var sfSymbol: String {
        switch self {
        case .anthropic:   return "brain"
        case .codex:       return "terminal"
        case .minimax:     return "sparkles"
        case .cursor:      return "cursorarrow"
        case .kimi:        return "moon.stars"
        case .synthetic:   return "atom"
        case .zai:         return "globe"
        case .copilot:     return "chevron.left.forwardslash.chevron.right"
        case .gemini:      return "diamond"
        case .grok:        return "bolt"
        case .openrouter:  return "arrow.triangle.branch"
        case .antigravity: return "airplane"
        }
    }

}

// MARK: - QuotaStatus

/// quota 健康度
public enum QuotaStatus: String, Codable, Sendable {
    case healthy
    case warning
    case critical
    case danger
    case stale

    /// 排序权重（用于排序时 healthy 在前）
    public var severity: Int {
        switch self {
        case .healthy: return 0
        case .warning: return 1
        case .stale:   return 2
        case .critical:return 3
        case .danger:  return 4
        }
    }

    // MARK: Codable 容错
    //
    // QuotaPal 在 util ≥ 95% 时可能返回 "exhausted"，
    // Cursor / Kimi / 任何派生状态的 provider 都可能带这个值。
    // Swift 自动合成的 init(from:) 遇到未知 rawValue 会抛 DecodingError，
    // 整个 GenericQuota 解码失败 → snapshot throw → 卡片显示 unavailable。
    //
    // 解法：未知 status fallback 到 .critical。UI 实际用 DisplayStatus
    // （由 percent 派生）；fallback 不改变展示，仅保证本地快照解码不崩溃。

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self = QuotaStatus(rawValue: raw) ?? .critical
    }
}

// MARK: - QuotaValue

/// 不同 provider 的 quota "百分比" 字段名差异极大：
/// - Anthropic / Codex：`utilization: Double`
/// - Cursor：`used: Double` + `limit: Double` + `format: String`
/// - MiniMax：`usagePercent: Double`（拼写也不同！）
public enum QuotaValue: Codable, Equatable, Sendable {
    /// Anthropic / Codex：直接给 0-100 的 utilization
    case utilization(Double)

    /// Cursor：used / limit，format 如 "percent" / "currency"
    case usage(used: Double, limit: Double, format: String)

    /// MiniMax：直接给 0-100 的 usagePercent
    case usagePercent(Double)

    /// 统一返回 0-100 的百分比
    public var percent: Double {
        switch self {
        case .utilization(let v), .usagePercent(let v):
            return v
        case .usage(let used, let limit, _):
            return limit > 0 ? (used / limit * 100) : 0
        }
    }

    // MARK: Codable

    /// Cursor 的 usage 是多个字段拼出来的，需要自定义解码
    /// 这里只识别 Anthropic/MiniMax 的单数字段
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let v = try? container.decode(Double.self) {
            // Anthropic / Codex / MiniMax：单数字段
            // （需要按 provider 区分 utilization vs usagePercent，但解码层无法知道 provider，
            //   所以统一按 utilization 解，MiniMax 单独处理）
            self = .utilization(v)
        } else if let dict = try? container.decode([String: QuotaValueCodable].self) {
            // Cursor：used + limit + format
            let used = dict["used"]?.value ?? 0
            let limit = dict["limit"]?.value ?? 0
            let format = dict["format"]?.str ?? "percent"
            self = .usage(used: used, limit: limit, format: format)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "QuotaValue: 无法解析"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .utilization(let v), .usagePercent(let v):
            try container.encode(v)
        case .usage(let used, let limit, let format):
            try container.encode(EncodedUsage(used: used, limit: limit, format: format))
        }
    }

    private struct EncodedUsage: Encodable {
        let used: Double
        let limit: Double
        let format: String
    }

    /// 内部辅助：Cursor 字段解码
    private struct QuotaValueCodable: Codable {
        let value: Double?
        let str: String?

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let v = try? container.decode(Double.self) {
                value = v
                str = nil
            } else if let s = try? container.decode(String.self) {
                value = nil
                str = s
            } else {
                value = nil
                str = nil
            }
        }

        func encode(to encoder: Encoder) throws {
            if let v = value {
                try v.encode(to: encoder)
            } else if let s = str {
                try s.encode(to: encoder)
            }
        }
    }
}

// MARK: - GenericQuota（Anthropic / Codex / Cursor 共用）

/// 通用 quota 结构，用于 Anthropic / Codex / Cursor
///
/// ⚠️ 不同 provider 的 quota 百分比字段差异：
/// - Anthropic / Codex：`utilization: Double`
/// - Cursor：`used: Double` + `limit: Double` + `format: String`
///
/// 解码时按 JSON 里实际存在的字段决定 `value` 用哪个 case。
public struct GenericQuota: Codable, Identifiable, Sendable {
    public let name: String                  // "five_hour" / "seven_day"
    public let displayName: String           // "5-Hour Limit"
    public let status: QuotaStatus
    public let value: QuotaValue
    public let isStale: Bool?
    public let lastUpdatedAt: Date?
    public let ageSeconds: Int?
    public let resetsAt: Date?
    public let timeUntilReset: String?
    public let timeUntilResetSeconds: Double?
    public let currentRate: Double?
    public let projectedUtil: Double?
    public let source: String?
    public let headroom: Double?             // Codex 独有
    /// 额度窗口长度（秒）。展示名在渲染时按它推导，故切换语言后旧快照也能跟着变。
    /// 可选：老快照没有该字段，此时回退到落库时的 displayName。
    public let windowSeconds: Double?

    public var id: String { name }

    public init(
        name: String,
        displayName: String,
        status: QuotaStatus,
        value: QuotaValue,
        isStale: Bool? = nil,
        lastUpdatedAt: Date? = nil,
        ageSeconds: Int? = nil,
        resetsAt: Date? = nil,
        timeUntilReset: String? = nil,
        timeUntilResetSeconds: Double? = nil,
        currentRate: Double? = nil,
        projectedUtil: Double? = nil,
        source: String? = nil,
        headroom: Double? = nil,
        windowSeconds: Double? = nil
    ) {
        self.name = name
        self.displayName = displayName
        self.status = status
        self.value = value
        self.isStale = isStale
        self.lastUpdatedAt = lastUpdatedAt
        self.ageSeconds = ageSeconds
        self.resetsAt = resetsAt
        self.timeUntilReset = timeUntilReset
        self.timeUntilResetSeconds = timeUntilResetSeconds
        self.currentRate = currentRate
        self.projectedUtil = projectedUtil
        self.source = source
        self.headroom = headroom
        self.windowSeconds = windowSeconds
    }

    /// CodingKeys：固定字段
    private enum FieldKeys: String, CodingKey {
        case name, displayName, status
        case isStale, lastUpdatedAt, ageSeconds
        case resetsAt, timeUntilReset, timeUntilResetSeconds
        case currentRate, projectedUtil, source, headroom
        case windowSeconds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: FieldKeys.self)
        name = try c.decode(String.self, forKey: .name)
        displayName = try c.decode(String.self, forKey: .displayName)
        status = try c.decode(QuotaStatus.self, forKey: .status)
        isStale = try c.decodeIfPresent(Bool.self, forKey: .isStale)
        lastUpdatedAt = try c.decodeIfPresent(Date.self, forKey: .lastUpdatedAt)
        ageSeconds = try c.decodeIfPresent(Int.self, forKey: .ageSeconds)
        resetsAt = try c.decodeIfPresent(Date.self, forKey: .resetsAt)
        timeUntilReset = try c.decodeIfPresent(String.self, forKey: .timeUntilReset)
        timeUntilResetSeconds = try c.decodeIfPresent(Double.self, forKey: .timeUntilResetSeconds)
        currentRate = try c.decodeIfPresent(Double.self, forKey: .currentRate)
        projectedUtil = try c.decodeIfPresent(Double.self, forKey: .projectedUtil)
        source = try c.decodeIfPresent(String.self, forKey: .source)
        headroom = try c.decodeIfPresent(Double.self, forKey: .headroom)
        windowSeconds = try c.decodeIfPresent(Double.self, forKey: .windowSeconds)

        // ⚠️ 解 value：用 dynamic keys 探测 JSON 里实际有哪些字段
        // 优先级：utilization (Anthropic/Codex) > used/limit/format (Cursor) > 默认 0
        let raw = try decoder.container(keyedBy: DynamicCodingKeys.self)
        let utilKey = DynamicCodingKeys(stringValue: "utilization")!
        let usedKey = DynamicCodingKeys(stringValue: "used")!
        let limitKey = DynamicCodingKeys(stringValue: "limit")!
        let formatKey = DynamicCodingKeys(stringValue: "format")!

        if let u = try raw.decodeIfPresent(Double.self, forKey: utilKey) {
            value = .utilization(u)
        } else if let used = try raw.decodeIfPresent(Double.self, forKey: usedKey),
                  let limit = try raw.decodeIfPresent(Double.self, forKey: limitKey) {
            let format = (try? raw.decode(String.self, forKey: formatKey)) ?? "percent"
            value = .usage(used: used, limit: limit, format: format)
        } else {
            value = .utilization(0)  // fallback
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: FieldKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(displayName, forKey: .displayName)
        try c.encode(status, forKey: .status)
        try c.encodeIfPresent(isStale, forKey: .isStale)
        try c.encodeIfPresent(lastUpdatedAt, forKey: .lastUpdatedAt)
        try c.encodeIfPresent(ageSeconds, forKey: .ageSeconds)
        try c.encodeIfPresent(resetsAt, forKey: .resetsAt)
        try c.encodeIfPresent(timeUntilReset, forKey: .timeUntilReset)
        try c.encodeIfPresent(timeUntilResetSeconds, forKey: .timeUntilResetSeconds)
        try c.encodeIfPresent(currentRate, forKey: .currentRate)
        try c.encodeIfPresent(projectedUtil, forKey: .projectedUtil)
        try c.encodeIfPresent(source, forKey: .source)
        try c.encodeIfPresent(headroom, forKey: .headroom)
        try c.encodeIfPresent(windowSeconds, forKey: .windowSeconds)

        // value 用 raw container 编码（与 decode 对称）
        var raw = encoder.container(keyedBy: DynamicCodingKeys.self)
        let utilKey = DynamicCodingKeys(stringValue: "utilization")!
        let usedKey = DynamicCodingKeys(stringValue: "used")!
        let limitKey = DynamicCodingKeys(stringValue: "limit")!
        let formatKey = DynamicCodingKeys(stringValue: "format")!

        switch value {
        case .utilization(let v), .usagePercent(let v):
            try raw.encode(v, forKey: utilKey)
        case .usage(let used, let limit, let format):
            try raw.encode(used, forKey: usedKey)
            try raw.encode(limit, forKey: limitKey)
            try raw.encode(format, forKey: formatKey)
        }
    }
}

// MARK: - MiniMaxQuota（独立 struct）

/// MiniMax 专用 quota 结构（字段名都不一样）
public struct MiniMaxQuota: Codable, Identifiable, Sendable {
    public let name: String
    public let displayName: String
    public let status: QuotaStatus
    public let isWeekly: Bool?
    public let used: Double
    public let remaining: Double
    public let total: Double
    public let usagePercent: Double          // ⚠️ 不是 utilization
    public let currentRate: Double?
    public let projectedUsage: Double?
    public let resetAt: Date?                // ⚠️ 不是 resetsAt
    public let timeUntilReset: String?
    public let timeUntilResetSeconds: Double?
    public let windowStart: Date?
    public let windowEnd: Date?

    public var id: String { name }
}

// MARK: - QuotaDisplayable 协议

/// UI 层只关心这个协议的方法，不直接看具体字段
public protocol QuotaDisplayable {
    var displayName: String { get }
    var status: QuotaStatus { get }
    var utilizationPercent: Double { get }   // 统一 0-100
    var resetsAt: Date? { get }
    var timeUntilResetText: String? { get }
    var isStaleFlag: Bool { get }
}

extension GenericQuota: QuotaDisplayable {
    public var utilizationPercent: Double { value.percent }
    public var timeUntilResetText: String? { timeUntilReset }
    public var isStaleFlag: Bool { isStale ?? false }
}

extension MiniMaxQuota: QuotaDisplayable {
    public var utilizationPercent: Double { usagePercent }
    public var resetsAt: Date? { resetAt }
    public var timeUntilResetText: String? { timeUntilReset }
    public var isStaleFlag: Bool { false }
}

// MARK: - Snapshot（每个 provider 独立）

/// 本地采集、SQLite 和通知规则共用的 provider snapshot。
public enum ProviderSnapshotResponse: Sendable {
    case current(provider: Provider, response: CurrentResponse)
    case codex(response: CodexSnapshot)
    case minimax(response: MiniMaxSnapshot)

    public var provider: Provider {
        switch self {
        case .current(let provider, _):
            return provider
        case .codex:
            return .codex
        case .minimax:
            return .minimax
        }
    }
}

/// Codex 专用 endpoint 响应
public struct CodexSnapshot: Codable, Sendable {
    public let accountId: Int
    public let capturedAt: Date
    public let creditsBalance: Double
    public let planType: String
    public let quotas: [GenericQuota]

    public init(accountId: Int, capturedAt: Date, creditsBalance: Double,
                planType: String, quotas: [GenericQuota]) {
        self.accountId = accountId
        self.capturedAt = capturedAt
        self.creditsBalance = creditsBalance
        self.planType = planType
        self.quotas = quotas
    }
}

/// MiniMax 专用 endpoint 响应（含 weeklyQuotas）
public struct MiniMaxSnapshot: Codable, Sendable {
    public let capturedAt: Date
    public let quotas: [MiniMaxQuota]
    public let weeklyQuotas: [MiniMaxQuota]?
    public let sharedQuota: Bool

    public init(capturedAt: Date, quotas: [MiniMaxQuota],
                weeklyQuotas: [MiniMaxQuota]?, sharedQuota: Bool) {
        self.capturedAt = capturedAt
        self.quotas = quotas
        self.weeklyQuotas = weeklyQuotas
        self.sharedQuota = sharedQuota
    }
}

/// Anthropic、Cursor、Kimi、Gemini 等通用额度快照。
public struct CurrentResponse: Codable, Sendable {
    public let capturedAt: Date
    public let quotas: [GenericQuota]
    public let promo: Promo?

    public init(capturedAt: Date, quotas: [GenericQuota], promo: Promo?) {
        self.capturedAt = capturedAt
        self.quotas = quotas
        self.promo = promo
    }
}

public struct Promo: Codable, Sendable {
    public let id: String
    public let title: String
    public let description: String
}

// MARK: - Provider runtime status

public struct ProviderStatus: Codable, Identifiable, Sendable {
    public let key: String
    public let name: String
    public let description: String
    public let configured: Bool
    public let autoDetectable: Bool
    public let pollingEnabled: Bool
    public let dashboardVisible: Bool
    public let isPolling: Bool

    public var id: String { key }

    /// 对应 Provider enum（如果匹配失败返回 nil）
    public var provider: Provider? {
        Provider(rawValue: key)
    }
}

// MARK: - History（v1.0 趋势图用）

/// 本地历史记录：每项是 { capturedAt, quota_name: percent }。
public struct HistoryItem: Codable, Identifiable, Sendable {
    public let capturedAt: Date
    public let values: [String: Double]   // key: quota name, value: utilization percent

    public var id: Date { capturedAt }

    public init(capturedAt: Date, values: [String: Double]) {
        self.capturedAt = capturedAt
        self.values = values
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKeys.self)

        // 1. 解 capturedAt
        guard let capturedAtKey = DynamicCodingKeys(stringValue: "capturedAt") else {
            throw DecodingError.keyNotFound(
                DynamicCodingKeys(stringValue: "capturedAt")!,
                .init(codingPath: decoder.codingPath, debugDescription: "missing capturedAt")
            )
        }
        capturedAt = try container.decode(Date.self, forKey: capturedAtKey)

        // 2. 把其他字段全部塞进 values
        var vals: [String: Double] = [:]
        for key in container.allKeys where key.stringValue != "capturedAt" {
            if let v = try? container.decode(Double.self, forKey: key) {
                vals[key.stringValue] = v
            }
        }
        values = vals
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicCodingKeys.self)
        try container.encode(capturedAt, forKey: DynamicCodingKeys(stringValue: "capturedAt")!)
        for (k, v) in values {
            try container.encode(v, forKey: DynamicCodingKeys(stringValue: k)!)
        }
    }
}

/// 动态 CodingKey，用于解码任意 key
public struct DynamicCodingKeys: CodingKey {
    public var stringValue: String
    public var intValue: Int? { nil }

    public init?(stringValue: String) {
        self.stringValue = stringValue
    }

    public init?(intValue: Int) {
        return nil
    }
}

// MARK: - Date Coding

extension JSONDecoder {
    /// QuotaPal 本地快照使用 RFC 3339 / ISO 8601 格式。
    public static func quotaPalDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)

            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: dateString) {
                return date
            }
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: dateString) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid date format: \(dateString)"
            )
        }
        return decoder
    }
}

extension JSONEncoder {
    /// 与 `quotaPalDecoder()` 对称：日期编码为 RFC 3339 / ISO 8601（带小数秒）。
    /// SQLite 快照持久化使用同一格式，确保写入与读取对称。
    public static func quotaPalEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            var container = encoder.singleValueContainer()
            try container.encode(formatter.string(from: date))
        }
        return encoder
    }
}

// MARK: - 预览 / 调试用 Sample Data

#if DEBUG
extension CodexSnapshot {
    public static let sample = CodexSnapshot(
        accountId: 1,
        capturedAt: Date(),
        creditsBalance: 0,
        planType: "plus",
        quotas: [
            GenericQuota(
                name: "five_hour",
                displayName: "5-Hour Limit",
                status: .warning,
                value: .utilization(70),
                isStale: false,
                lastUpdatedAt: Date(),
                ageSeconds: 60,
                resetsAt: Date().addingTimeInterval(9000),
                timeUntilReset: "2h 30m",
                timeUntilResetSeconds: 9000,
                currentRate: 19.3,
                projectedUtil: 100,
                source: "api",
                headroom: 30
            ),
            GenericQuota(
                name: "seven_day",
                displayName: "Weekly All-Model",
                status: .warning,
                value: .utilization(74),
                isStale: false,
                lastUpdatedAt: Date(),
                ageSeconds: 60,
                resetsAt: Date().addingTimeInterval(488000),
                timeUntilReset: "5d 15h",
                timeUntilResetSeconds: 488000,
                currentRate: 3.6,
                projectedUtil: 100,
                source: "api",
                headroom: 26
            ),
        ]
    )
}

extension MiniMaxSnapshot {
    public static let sample = MiniMaxSnapshot(
        capturedAt: Date(),
        quotas: [
            MiniMaxQuota(
                name: "general",
                displayName: "general",
                status: .danger,
                isWeekly: false,
                used: 83,
                remaining: 17,
                total: 100,
                usagePercent: 83,
                currentRate: 21.3,
                projectedUsage: 100,
                resetAt: Date().addingTimeInterval(4500),
                timeUntilReset: "1h 15m",
                timeUntilResetSeconds: 4500,
                windowStart: nil,
                windowEnd: nil
            ),
        ],
        weeklyQuotas: [
            MiniMaxQuota(
                name: "wkly_general",
                displayName: "Wkly general",
                status: .healthy,
                isWeekly: true,
                used: 23,
                remaining: 77,
                total: 100,
                usagePercent: 23,
                currentRate: nil,
                projectedUsage: nil,
                resetAt: Date().addingTimeInterval(190000),
                timeUntilReset: "2d 5h",
                timeUntilResetSeconds: 190000,
                windowStart: Date().addingTimeInterval(-604800),
                windowEnd: Date().addingTimeInterval(190000)
            ),
        ],
        sharedQuota: false
    )
}

extension CurrentResponse {
    /// Anthropic 风格 sample
    public static let sampleAnthropic = CurrentResponse(
        capturedAt: Date(),
        quotas: [
            GenericQuota(
                name: "five_hour",
                displayName: "5-Hour Limit",
                status: .healthy,
                value: .utilization(12),
                isStale: false,
                lastUpdatedAt: Date(),
                ageSeconds: 30,
                resetsAt: Date().addingTimeInterval(12000),
                timeUntilReset: "3h 20m",
                timeUntilResetSeconds: 12000,
                currentRate: 5.2,
                projectedUtil: 25,
                source: "api",
                headroom: nil
            ),
        ],
        promo: nil
    )

    /// Cursor 风格 sample
    public static let sampleCursor = CurrentResponse(
        capturedAt: Date(),
        quotas: [
            GenericQuota(
                name: "total_usage",
                displayName: "Total Usage",
                status: .healthy,
                value: .usage(used: 1.05, limit: 2.0, format: "percent"),
                isStale: false,
                lastUpdatedAt: Date(),
                ageSeconds: 5,
                resetsAt: Date().addingTimeInterval(710000),
                timeUntilReset: "8d 5h",
                timeUntilResetSeconds: 710000,
                currentRate: 0,
                projectedUtil: 0,
                source: "api",
                headroom: nil
            ),
        ],
        promo: nil
    )
}
#endif
