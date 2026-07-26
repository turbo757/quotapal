//
//  CollectFailureKind.swift
//  QuotaPalKit
//
//  采集失败的原因分类。采集层现在只把错误拍成一句文本存进 provider_state.last_error，
//  类型信息在落库时丢失，展示层拿不到分类，只能一律显示「暂不可用」。
//
//  本类型把散落在 LocalCredentialError / LocalCollectError / URLError 的失败归到有限
//  几类，并给出展示所需的文案与「是否需要用户动手」。rawValue 保持稳定，供后续落库使用。
//

import Foundation

/// 采集失败原因分类。
public enum CollectFailureKind: String, Sendable, Equatable, CaseIterable {
    /// 工具未安装或未登录，本机没有任何凭据。
    case notConfigured
    /// 凭据存在但已不可用（过期且无法续期、字段缺失、解析失败），需重新登录。
    case credentialInvalid
    /// 该 provider 走 API key，但本机没找到。
    case apiKeyMissing
    /// 找到了 API key，但不是当前额度接口要求的类型。
    case apiKeyUnsupported
    /// 凭据由第三方代理工具托管，本机无法直连。
    case proxyManaged
    /// 接口拒绝授权（401 / 403）。
    case authRejected
    /// 被限流（429）。
    case rateLimited
    /// 接口返回其它错误状态码。
    case serviceError
    /// 网络不可达 / 超时。
    case network
    /// 响应能拿到但解析不了，通常是对方改了字段。
    case responseFormat
    /// 未归类。
    case unknown

    /// 卡片副行短文案。
    /// 是否属于「等一会儿自己会好」的暂时性故障。仅用于诊断与日志。
    public var isTransient: Bool {
        switch self {
        case .rateLimited, .serviceError, .network: return true
        default: return false
        }
    }

    /// 折叠成展示分组。分组依据是「用户能做什么」，不是技术成因——
    /// 用户不关心 429 还是 503，只关心要不要自己动手。
    public var display: CollectFailureDisplay {
        switch self {
        case .notConfigured:
            return .needsLogin
        case .credentialInvalid, .authRejected:
            return .needsReLogin
        case .apiKeyMissing, .apiKeyUnsupported:
            return .needsAPIKey
        case .proxyManaged:
            return .proxyManaged
        case .rateLimited, .serviceError, .network, .responseFormat, .unknown:
            // responseFormat 得改代码才能修，用户同样无从下手，故并入此组：
            // 不给操作提示，也不用抽象说法占位。
            return .temporary
        }
    }
}

/// 失败原因的展示分组。一组对应一件用户能做的事。
public enum CollectFailureDisplay: String, Sendable, Equatable, CaseIterable {
    /// 本机没有该工具的凭据。
    case needsLogin
    /// 凭据在，但已失效。
    case needsReLogin
    /// 走 API key 的 provider，key 缺失或类型不对。
    case needsAPIKey
    /// 凭据由代理工具持有，只能靠 statusline 桥接取数。
    case proxyManaged
    /// 用户无从下手，等即可。
    case temporary

    /// 卡片副行短文案。
    public var title: String {
        switch self {
        case .needsLogin:   return L("failure.needsLogin.title")
        case .needsReLogin: return L("failure.needsReLogin.title")
        case .needsAPIKey:  return L("failure.needsAPIKey.title")
        case .proxyManaged: return L("failure.proxyManaged.title")
        case .temporary:    return L("failure.temporary.title")
        }
    }

    /// 操作提示；nil 表示用户无需、也无法做任何事。
    public var hint: String? {
        switch self {
        case .needsLogin:   return L("failure.needsLogin.hint")
        case .needsReLogin: return L("failure.needsReLogin.hint")
        case .needsAPIKey:  return L("failure.needsAPIKey.hint")
        case .proxyManaged: return L("failure.proxyManaged.hint")
        case .temporary:    return nil
        }
    }

    /// 是否需要用户动手才能恢复。
    public var needsUserAction: Bool { hint != nil }
}

#if os(macOS)
public extension CollectFailureKind {
    /// 把采集链路上任意错误归类。QuotaAgent 的 catch-all 会接到下列四种来源：
    /// LocalCredentialError、LocalCollectError、URLError，以及兜底的未知错误。
    static func classify(_ error: Error) -> CollectFailureKind {
        if let credential = error as? LocalCredentialError {
            switch credential {
            case .notFound:          return .notConfigured
            case .missingAPIKey:     return .apiKeyMissing
            case .unsupportedAPIKey: return .apiKeyUnsupported
            case .unreadable:        return .credentialInvalid
            case .proxyManaged:      return .proxyManaged
            }
        }
        if let collect = error as? LocalCollectError {
            switch collect {
            case .http(let code):
                switch code {
                case 401, 403: return .authRejected
                case 429:      return .rateLimited
                default:       return .serviceError
                }
            case .decode:
                return .responseFormat
            }
        }
        if error is DecodingError { return .responseFormat }
        if error is QuotaDataError { return .notConfigured }
        if let url = error as? URLError {
            switch url.code {
            case .userAuthenticationRequired: return .authRejected
            default:                          return .network
            }
        }
        // URLSession 在部分路径下抛的是 NSError 而非 URLError。
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain { return .network }
        return .unknown
    }
}
#endif
