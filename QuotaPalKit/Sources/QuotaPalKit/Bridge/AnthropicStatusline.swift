//
//  AnthropicStatusline.swift
//  QuotaPalKit
//
//  读取 Claude Code 经桥接（ClaudeBridgeManager）写出的 statusline JSON（仅 macOS），
//  解析 rate_limits 为 Anthropic snapshot。这是 zero-429 主数据源：文件新鲜（<5min，CC
//  仅在调 API 渲染 statusline 时更新）且数据合法才返回；否则 nil → 调用方回退 OAuth usage API。
//
//  文件形状（本机坐实）：
//  { "rate_limits": { "five_hour": {"used_percentage":Double,"resets_at":epoch},
//                     "seven_day": {...} } }
//
//  注意：`rate_limits` 是条件字段——Claude Code 仅在会话已拿到额度数据时才写入
//  （构造处等价于 `...(five_hour || seven_day) && { rate_limits }`）。会话刚启动、
//  尚未发生 API 调用时该键整体缺失，此时返回 nil 走 API 回退属正常路径，不是 schema 失配。
//  API key / Bedrock / Vertex 会话（rate_limits_available=false）同样不含该键。
//

#if os(macOS)
import Foundation

enum AnthropicStatusline {
    /// 文件超过此时长视为陈旧。Claude Code 每次 API 调用都会刷新该文件。
    static let staleThreshold: TimeInterval = 5 * 60

    private struct Window: Decodable {
        let used_percentage: Double
        let resets_at: Int64?
    }
    private struct RateLimits: Decodable {
        let five_hour: Window?
        let seven_day: Window?
    }
    private struct Payload: Decodable {
        let rate_limits: RateLimits?
    }

    /// 新鲜且合法则返回 snapshot；否则 nil（回退 API）。
    static func read(path: String = ClaudeBridgeManager.statuslineDataPath,
                     now: Date = Date()) -> ProviderSnapshotResponse? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
              let mtime = attrs[.modificationDate] as? Date,
              now.timeIntervalSince(mtime) < staleThreshold,
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)), !data.isEmpty,
              let payload = try? JSONDecoder().decode(Payload.self, from: data),
              let rl = payload.rate_limits else { return nil }

        var quotas: [GenericQuota] = []
        if let q = makeQuota(name: "five_hour", display: "5 小时额度", window: rl.five_hour) { quotas.append(q) }
        if let q = makeQuota(name: "seven_day", display: "每周额度", window: rl.seven_day) { quotas.append(q) }
        guard !quotas.isEmpty else { return nil }

        return .current(provider: .anthropic,
                        response: CurrentResponse(capturedAt: mtime, quotas: quotas, promo: nil))
    }

    private static func makeQuota(name: String, display: String, window: Window?) -> GenericQuota? {
        guard let w = window, isValid(w) else { return nil }
        let percent = min(100, max(0, w.used_percentage))   // 容忍超额上报，钳到 0–100
        let resets = w.resets_at.flatMap { $0 == 0 ? nil : Date(timeIntervalSince1970: TimeInterval($0)) }
        return GenericQuota(name: name, displayName: display, status: .healthy,
                            value: .utilization(percent), resetsAt: resets)
    }

    /// 拒绝明显损坏的数据（负值 / 荒谬百分比 / 不合理 epoch），触发 API 回退。
    /// 容忍 >100（超额），仅在 makeQuota 钳位展示。
    private static func isValid(_ w: Window) -> Bool {
        guard w.used_percentage >= 0, w.used_percentage <= 1000 else { return false }
        if let r = w.resets_at, r != 0, (r < 1_704_067_200 || r > 1_893_456_000) { return false }
        return true
    }
}
#endif
