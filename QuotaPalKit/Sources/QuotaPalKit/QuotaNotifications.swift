//
//  QuotaNotifications.swift
//  QuotaPalKit
//
//  通知领域模型与纯规则引擎。平台通知框架（UNUserNotificationCenter）留在 App 层，
//  这里仅把 provider snapshot 归一化为可测试、可持久化去重的通知意图。
//

import Foundation

/// QuotaAgent 成功落库后的可选事件出口。通知、未来遥测等副作用不进入 collector/store。
#if os(macOS)
public protocol QuotaEventSink: Sendable {
    func didRecordSuccess(provider: Provider,
                          snapshot: ProviderSnapshotResponse,
                          capturedAt: Date) async
}
#endif

public enum QuotaNotificationKind: String, Sendable, Codable, CaseIterable {
    case warning
    case exhausted
    case resetSoon = "reset_soon"
}

public struct QuotaNotificationPolicy: Sendable, Equatable {
    public var isEnabled: Bool
    public var warningEnabled: Bool
    public var exhaustedEnabled: Bool
    public var resetSoonEnabled: Bool
    public var warningThreshold: Double
    public var exhaustedThreshold: Double
    public var resetLeadTime: TimeInterval

    public init(isEnabled: Bool,
                warningEnabled: Bool = true,
                exhaustedEnabled: Bool = true,
                resetSoonEnabled: Bool = true,
                warningThreshold: Double = 95,
                exhaustedThreshold: Double = 99.5,
                resetLeadTime: TimeInterval = 15 * 60) {
        self.isEnabled = isEnabled
        self.warningEnabled = warningEnabled
        self.exhaustedEnabled = exhaustedEnabled
        self.resetSoonEnabled = resetSoonEnabled
        self.warningThreshold = min(99, max(1, warningThreshold))
        self.exhaustedThreshold = min(100, max(self.warningThreshold, exhaustedThreshold))
        self.resetLeadTime = max(60, resetLeadTime)
    }
}

public struct QuotaNotificationObservation: Sendable, Equatable {
    public let provider: Provider
    public let quotaName: String
    public let displayName: String
    public let percent: Double
    public let resetAt: Date?

    public init(provider: Provider, quotaName: String, displayName: String,
                percent: Double, resetAt: Date?) {
        self.provider = provider
        self.quotaName = quotaName
        self.displayName = displayName
        self.percent = min(100, max(0, percent))
        self.resetAt = resetAt
    }
}

public enum QuotaNotificationDelivery: Sendable, Equatable {
    case immediate
    case scheduled(Date)
}

public struct QuotaNotificationIntent: Sendable, Equatable {
    public let id: String
    /// 相同 provider/quota/kind 的计划共享前缀；上游 reset 修正时用于替换旧计划。
    public let replacementPrefix: String
    public let kind: QuotaNotificationKind
    public let provider: Provider
    public let quotaName: String
    public let title: String
    public let body: String
    public let delivery: QuotaNotificationDelivery
    public let triggerAt: Date?

    public init(id: String, replacementPrefix: String, kind: QuotaNotificationKind,
                provider: Provider, quotaName: String, title: String, body: String,
                delivery: QuotaNotificationDelivery, triggerAt: Date?) {
        self.id = id
        self.replacementPrefix = replacementPrefix
        self.kind = kind
        self.provider = provider
        self.quotaName = quotaName
        self.title = title
        self.body = body
        self.delivery = delivery
        self.triggerAt = triggerAt
    }
}

public struct QuotaNotificationEvaluation: Sendable, Equatable {
    public let intents: [QuotaNotificationIntent]
    /// 没有 resetAt 的额度以“episode”去重；明显回落后删除旧事件，允许下一次重新提醒。
    public let eventIDsToRearm: [String]

    public init(intents: [QuotaNotificationIntent], eventIDsToRearm: [String]) {
        self.intents = intents
        self.eventIDsToRearm = eventIDsToRearm
    }
}

public enum QuotaNotificationEvaluator {
    /// 将各 provider 的不同 snapshot 形状统一为通知观察值。
    public static func observations(provider: Provider,
                                    snapshot: ProviderSnapshotResponse) -> [QuotaNotificationObservation] {
        switch snapshot {
        case .current(_, let response):
            return response.quotas.map {
                QuotaNotificationObservation(provider: provider, quotaName: $0.name,
                                             displayName: $0.displayName,
                                             percent: $0.value.percent, resetAt: $0.resetsAt)
            }
        case .codex(let response):
            return response.quotas.map {
                QuotaNotificationObservation(provider: provider, quotaName: $0.name,
                                             displayName: $0.displayName,
                                             percent: $0.value.percent, resetAt: $0.resetsAt)
            }
        case .minimax(let response):
            return (response.quotas + (response.weeklyQuotas ?? [])).map {
                QuotaNotificationObservation(provider: provider, quotaName: $0.name,
                                             displayName: $0.displayName,
                                             percent: $0.usagePercent, resetAt: $0.resetAt)
            }
        }
    }

    public static func evaluate(_ observation: QuotaNotificationObservation,
                                policy: QuotaNotificationPolicy,
                                now: Date = Date()) -> QuotaNotificationEvaluation {
        guard policy.isEnabled else {
            return QuotaNotificationEvaluation(intents: [], eventIDsToRearm: [])
        }

        let providerName = displayName(observation.provider)
        let quotaToken = stableToken(observation.quotaName)
        let basePrefix = "qp.alert.\(observation.provider.rawValue).\(quotaToken)"
        let cycleToken = observation.resetAt
            .map { "reset-\(Int($0.timeIntervalSince1970.rounded()))" }
            ?? "open-episode"

        let warningID = "\(basePrefix).warning.\(cycleToken)"
        let exhaustedID = "\(basePrefix).exhausted.\(cycleToken)"
        var intents: [QuotaNotificationIntent] = []
        var rearm: [String] = []

        if observation.percent >= policy.exhaustedThreshold, policy.exhaustedEnabled {
            intents.append(QuotaNotificationIntent(
                id: exhaustedID,
                replacementPrefix: "\(basePrefix).exhausted.",
                kind: .exhausted,
                provider: observation.provider,
                quotaName: observation.quotaName,
                title: String(format: L("notify.exhausted.title"), providerName),
                body: String(format: L("notify.exhausted.body"), observation.displayName, roundedPercent(observation.percent)),
                delivery: .immediate,
                triggerAt: now
            ))
        } else if observation.percent >= policy.warningThreshold, policy.warningEnabled {
            intents.append(QuotaNotificationIntent(
                id: warningID,
                replacementPrefix: "\(basePrefix).warning.",
                kind: .warning,
                provider: observation.provider,
                quotaName: observation.quotaName,
                title: String(format: L("notify.warning.title"), providerName),
                body: String(format: L("notify.warning.body"), observation.displayName, roundedPercent(observation.percent)),
                delivery: .immediate,
                triggerAt: now
            ))
        }

        // 没有 resetAt 时无法用 cycle 自动换 ID；使用 5% 回差，避免阈值附近抖动重复提醒。
        if observation.resetAt == nil {
            if observation.percent < policy.warningThreshold - 5 { rearm.append(warningID) }
            if observation.percent < policy.exhaustedThreshold - 5 { rearm.append(exhaustedID) }
        }

        if policy.resetSoonEnabled, let resetAt = observation.resetAt, resetAt > now {
            let requestedAt = resetAt.addingTimeInterval(-policy.resetLeadTime)
            // 如果开启提醒时已经进入提前窗口，下一秒提醒一次；不把已过期 cycle 排回队列。
            let fireAt = max(requestedAt, now.addingTimeInterval(1))
            let leadMinutes = max(1, Int((policy.resetLeadTime / 60).rounded()))
            let displayedMinutes = max(1, Int(ceil(resetAt.timeIntervalSince(fireAt) / 60)))
            let resetPrefix = "\(basePrefix).reset_soon."
            let resetID = "\(resetPrefix)\(cycleToken).lead-\(leadMinutes)"
            intents.append(QuotaNotificationIntent(
                id: resetID,
                replacementPrefix: resetPrefix,
                kind: .resetSoon,
                provider: observation.provider,
                quotaName: observation.quotaName,
                title: String(format: L("notify.reset.title"), providerName),
                body: String(format: L("notify.reset.body"), observation.displayName, displayedMinutes),
                delivery: .scheduled(fireAt),
                triggerAt: fireAt
            ))
        }

        return QuotaNotificationEvaluation(intents: intents, eventIDsToRearm: rearm)
    }

    private static func stableToken(_ value: String) -> String {
        Data(value.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func roundedPercent(_ value: Double) -> String {
        String(Int(value.rounded()))
    }

    private static func displayName(_ provider: Provider) -> String {
        provider == .anthropic ? "Claude" : provider.displayName
    }
}
