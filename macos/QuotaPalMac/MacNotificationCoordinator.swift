//
//  MacNotificationCoordinator.swift
//  QuotaPalMac
//
//  QuotaAgent 成功采集后的通知副作用：读取本地偏好 → 纯规则求值 →
//  UNUserNotificationCenter 请求 → SQLite 账本去重。通知权限只由设置页主动申请。
//

import Foundation
import UserNotifications
import os
import QuotaPalKit

enum MacNotificationPreferenceKeys {
    static let enabled = "notifications.enabled"
    static let warningEnabled = "notifications.warningEnabled"
    static let exhaustedEnabled = "notifications.exhaustedEnabled"
    static let resetSoonEnabled = "notifications.resetSoonEnabled"
    static let warningThreshold = "notifications.warningThreshold"
    static let resetLeadMinutes = "notifications.resetLeadMinutes"
}

enum MacNotificationPreferences {
    static func current(defaults: UserDefaults = .standard) -> QuotaNotificationPolicy {
        QuotaNotificationPolicy(
            isEnabled: defaults.bool(forKey: MacNotificationPreferenceKeys.enabled),
            warningEnabled: value(defaults, key: MacNotificationPreferenceKeys.warningEnabled,
                                  fallback: true),
            exhaustedEnabled: value(defaults, key: MacNotificationPreferenceKeys.exhaustedEnabled,
                                    fallback: true),
            resetSoonEnabled: value(defaults, key: MacNotificationPreferenceKeys.resetSoonEnabled,
                                    fallback: true),
            warningThreshold: defaults.object(forKey: MacNotificationPreferenceKeys.warningThreshold) as? Double ?? 95,
            exhaustedThreshold: 99.5,
            resetLeadTime: Double(defaults.object(forKey: MacNotificationPreferenceKeys.resetLeadMinutes) as? Int ?? 15) * 60
        )
    }

    private static func value(_ defaults: UserDefaults, key: String, fallback: Bool) -> Bool {
        defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
    }
}

actor MacNotificationCoordinator: QuotaEventSink {
    private let store: any QuotaStore
    private let center: UNUserNotificationCenter
    private let logger = Logger(subsystem: "dev.quotapal.mac", category: "notifications")
    private static let requestPrefix = "qp.alert."

    init(store: any QuotaStore, center: UNUserNotificationCenter = .current()) {
        self.store = store
        self.center = center
    }

    func didRecordSuccess(provider: Provider,
                          snapshot: ProviderSnapshotResponse,
                          capturedAt: Date) async {
        let policy = MacNotificationPreferences.current()
        guard policy.isEnabled, await authorizationAllowsDelivery() else { return }

        let observations = QuotaNotificationEvaluator.observations(provider: provider, snapshot: snapshot)
        for observation in observations {
            let result = QuotaNotificationEvaluator.evaluate(observation, policy: policy, now: capturedAt)

            for eventID in result.eventIDsToRearm {
                try? store.removeNotificationEvent(eventID: eventID)
            }

            for intent in result.intents {
                do {
                    guard try !store.notificationEventExists(eventID: intent.id) else { continue }
                    try await replacePendingRequest(with: intent)
                    try store.recordNotificationEvent(QuotaNotificationEventRow(
                        eventID: intent.id,
                        provider: intent.provider.rawValue,
                        quotaName: intent.quotaName,
                        kind: intent.kind.rawValue,
                        triggerAt: intent.triggerAt,
                        requestedAt: Date()
                    ))
                    logger.info("notification requested: \(intent.id, privacy: .public)")
                } catch {
                    logger.error("notification request failed: \(intent.id, privacy: .public) — \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    /// 仅由用户在设置页打开总开关时调用；不在启动阶段抢先弹权限。
    func requestAuthorization() async -> String? {
        do {
            let granted = try await withCheckedThrowingContinuation {
                (continuation: CheckedContinuation<Bool, Error>) in
                center.requestAuthorization(options: [.alert, .sound]) { granted, error in
                    if let error { continuation.resume(throwing: error) }
                    else { continuation.resume(returning: granted) }
                }
            }
            return granted ? nil : L("notifyPerm.denied")
        } catch {
            return String(format: L("notifyPerm.requestFailed"), error.localizedDescription)
        }
    }

    func sendTestNotification() async -> String? {
        guard await authorizationAllowsDelivery() else {
            return L("notifyPerm.notGranted")
        }
        let intent = QuotaNotificationIntent(
            id: "\(Self.requestPrefix)test",
            replacementPrefix: "\(Self.requestPrefix)test",
            kind: .warning,
            provider: .anthropic,
            quotaName: "test",
            title: L("notifyTest.title"),
            body: L("notifyTest.body"),
            delivery: .immediate,
            triggerAt: Date()
        )
        do {
            try await replacePendingRequest(with: intent)
            return nil
        } catch {
            return String(format: L("notifyTest.failed"), error.localizedDescription)
        }
    }

    /// 设置变化后清掉旧计划和账本；下一个成功 poll 会按新规则完整重建。
    func preferencesDidChange() async {
        await removeQuotaPalPendingRequests()
        do { try store.clearNotificationEvents() }
        catch { logger.error("clear notification ledger failed: \(error.localizedDescription, privacy: .public)") }
    }

    func disableNotifications() async {
        await preferencesDidChange()
    }

    private func authorizationAllowsDelivery() async -> Bool {
        let settings = await notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    private func replacePendingRequest(with intent: QuotaNotificationIntent) async throws {
        let existing = await pendingRequests()
        let obsolete = existing.map(\.identifier).filter {
            $0.hasPrefix(intent.replacementPrefix) && $0 != intent.id
        }
        if !obsolete.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: obsolete)
        }

        let content = UNMutableNotificationContent()
        content.title = intent.title
        content.body = intent.body
        content.sound = .default
        content.userInfo = [
            "provider": intent.provider.rawValue,
            "quota": intent.quotaName,
            "kind": intent.kind.rawValue,
        ]

        let trigger: UNNotificationTrigger?
        switch intent.delivery {
        case .immediate:
            trigger = nil
        case .scheduled(let date):
            trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: max(1, date.timeIntervalSinceNow), repeats: false
            )
        }

        let request = UNNotificationRequest(identifier: intent.id, content: content, trigger: trigger)
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            center.add(request) { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: ()) }
            }
        }
    }

    private func removeQuotaPalPendingRequests() async {
        let ids = await pendingRequests().map(\.identifier).filter { $0.hasPrefix(Self.requestPrefix) }
        if !ids.isEmpty { center.removePendingNotificationRequests(withIdentifiers: ids) }
    }

    private func pendingRequests() async -> [UNNotificationRequest] {
        await withCheckedContinuation { continuation in
            center.getPendingNotificationRequests { continuation.resume(returning: $0) }
        }
    }

    private func notificationSettings() async -> UNNotificationSettings {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { continuation.resume(returning: $0) }
        }
    }
}
