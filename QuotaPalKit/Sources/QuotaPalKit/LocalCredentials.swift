//
//  LocalCredentials.swift
//  QuotaPalKit
//
//  本地凭据读取（仅 macOS）：从 Keychain / dotfile 读取本机 AI 工具的 OAuth token。
//
//  clean-room：只依据公开「事实」（凭据存放位置 / JSON 字段名），不引入任何第三方实现。
//  - Claude Code → macOS Keychain generic password，service `Claude Code-credentials`
//                  （回退 `~/.claude/.credentials.json`）
//  - Codex       → `$CODEX_HOME/auth.json`（回退 `~/.codex/auth.json`）
//
//  读取其他本机工具的 Keychain / 隐藏文件，故整体 macOS only。
//

#if os(macOS)
import Darwin
import Foundation
import Security

/// 本地凭据读取错误。
public enum LocalCredentialError: LocalizedError {
    /// 凭据不存在（工具未登录 / 未安装）。
    case notFound(tool: String)
    /// API key 型 provider 未在环境变量或本地客户端配置中找到凭据。
    case missingAPIKey(tool: String, variable: String, checkedPaths: [String])
    /// 本地客户端配置中有 API key，但不是当前 quota endpoint 需要的 key 类型。
    case unsupportedAPIKey(tool: String, expectedPrefix: String, sources: [String])
    /// 凭据存在但无法解析（格式变更 / 权限不足）。
    case unreadable(tool: String, detail: String)
    /// 凭据由代理工具托管（如 anyrouter / ccproxy），本机无法直连。
    /// 触发条件：`~/.claude/settings.json` 的 `env.ANTHROPIC_AUTH_TOKEN == "PROXY_MANAGED"`。
    /// 这种情况下只能依赖 statusline 桥接获取数据，不能走 OAuth API 兜底。
    case proxyManaged(tool: String)

    public var errorDescription: String? {
        switch self {
        case .notFound(let tool):
            return String(format: L("cred.notFound"), tool)
        case .missingAPIKey(let tool, let variable, let checkedPaths):
            return String(format: L("cred.missingAPIKey"), tool, variable, checkedPaths.joined(separator: ", "))
        case .unsupportedAPIKey(let tool, let expectedPrefix, let sources):
            return String(format: L("cred.unsupportedAPIKey"), tool, expectedPrefix, sources.joined(separator: ", "))
        case .unreadable(let tool, let detail):
            return String(format: L("cred.unreadable"), tool, detail)
        case .proxyManaged(let tool):
            return String(format: L("cred.proxyManaged"), tool)
        }
    }
}

extension LocalCredentialError {
    /// 是否表示「本机根本没配这个工具」。仅这类 provider 会被面板隐藏；
    /// unsupportedAPIKey / unreadable / proxyManaged 都属于「配了但有问题」，
    /// 必须继续展示，否则真实故障会被悄悄藏起来。
    var meansNotConfigured: Bool {
        switch self {
        case .notFound, .missingAPIKey:
            return true
        case .unsupportedAPIKey, .unreadable, .proxyManaged:
            return false
        }
    }
}

/// 跑一次纯本地的凭据读取（不联网），判断该 provider 在本机是否配置过。
func probeConfigured(_ body: () throws -> Void) -> Bool {
    do {
        try body()
        return true
    } catch let error as LocalCredentialError {
        return !error.meansNotConfigured
    } catch {
        // 非凭据类错误说明配置存在但读取出了别的问题，按已配置处理。
        return true
    }
}

// MARK: - Claude Code

/// Claude Code OAuth 凭据（本机 `Claude Code-credentials` Keychain 条目）。
/// 可被 `~/.claude/settings.json` 的 `env.ANTHROPIC_AUTH_TOKEN` 覆盖（代理工具场景）。
struct ClaudeCredentials {
    let accessToken: String
    let subscriptionType: String?
    /// OAuth usage API base URL。默认 `https://api.anthropic.com`，若用户在
    /// `~/.claude/settings.json` 设了 `env.ANTHROPIC_BASE_URL`，按该值走（代理工具场景）。
    let baseURL: URL
    /// 用于过期后换取新 access token；settings.env 覆盖场景下为 nil。
    let refreshToken: String?
    /// access token 到期时刻；nil 表示来源未提供（如 settings.env 覆盖）。
    let expiresAt: Date?

    init(accessToken: String, subscriptionType: String?, baseURL: URL,
         refreshToken: String? = nil, expiresAt: Date? = nil) {
        self.accessToken = accessToken
        self.subscriptionType = subscriptionType
        self.baseURL = baseURL
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }

    /// Keychain 条目里的 JSON 形状（已用真实条目坐实）。
    /// expiresAt 为毫秒 epoch。
    private struct Stored: Decodable {
        struct OAuth: Decodable {
            let accessToken: String
            let subscriptionType: String?
            let refreshToken: String?
            let expiresAt: Double?
        }
        let claudeAiOauth: OAuth
    }

    /// `~/.claude/settings.json` 的 `env` 字段。三方代理（anyrouter / ccproxy 等）
    /// 通常会写入 ANTHROPIC_BASE_URL 指向本地代理端口，把 token 占位为 `PROXY_MANAGED`。
    /// GUI App 读不到 shell 环境变量，所以必须从 settings.json 取。
    private struct SettingsEnv: Decodable {
        let ANTHROPIC_BASE_URL: String?
        let ANTHROPIC_AUTH_TOKEN: String?
    }
    private struct Settings: Decodable {
        let env: SettingsEnv?
    }

    private static let defaultBaseURL = URL(string: "https://api.anthropic.com")!
    private static let proxyManagedSentinel = "PROXY_MANAGED"
    private static let keychainService = "Claude Code-credentials"
    /// OAuth 刷新参数，取自 Claude Code 2.1.x 内置配置的 TOKEN_URL / CLIENT_ID。
    private static let oauthTokenURL = URL(string: "https://platform.claude.com/v1/oauth/token")!
    private static let oauthClientID = "9d1c250a-e61b-44d9-88ed-5944d1962f5e"
    /// 距到期不足该余量就提前刷新，避免边界期打出 401。
    private static let refreshLeeway: TimeInterval = 5 * 60

    /// 本机是否配置过 Claude Code（代理托管也算已配置）。
    static var isConfigured: Bool { probeConfigured { _ = try load() } }

    /// 读取顺序：
    /// 1. 解析 `~/.claude/settings.json` 拿到代理覆盖（如有）
    /// 2. AccessToken：settings.env > Keychain > `~/.claude/.credentials.json` 回退
    /// 3. AccessToken == "PROXY_MANAGED" 抛 `.proxyManaged`（仅 statusline 可用）
    static func load() throws -> ClaudeCredentials {
        let settingsEnv = loadSettingsEnv()
        let baseURL = settingsEnv?.ANTHROPIC_BASE_URL.flatMap(URL.init(string:)) ?? defaultBaseURL

        // settings.env 优先（代理托管场景）
        if let envToken = settingsEnv?.ANTHROPIC_AUTH_TOKEN, !envToken.isEmpty {
            if envToken == proxyManagedSentinel {
                throw LocalCredentialError.proxyManaged(tool: "Claude Code")
            }
            return ClaudeCredentials(accessToken: envToken, subscriptionType: nil, baseURL: baseURL)
        }

        // 默认路径：Keychain → 文件回退
        let (data, _) = try loadRaw()
        return try decode(data, baseURL: baseURL)
    }

    /// 凭据来源，刷新后需原样写回。
    private enum TokenSource {
        case keychain
        case file(URL)
    }

    private static var credentialsFile: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/.credentials.json")
    }

    private static func loadRaw() throws -> (Data, TokenSource) {
        if let data = Keychain.genericPassword(service: keychainService) {
            return (data, .keychain)
        }
        if let data = try? Data(contentsOf: credentialsFile) {
            return (data, .file(credentialsFile))
        }
        throw LocalCredentialError.notFound(tool: "Claude Code")
    }

    /// 与 `load()` 相同，但 access token 已过期（或临近过期）时用 refresh_token 换新，
    /// 并把结果原子写回原来源。Claude Code 未运行时也能保持配额同步。
    static func loadFresh() async throws -> ClaudeCredentials {
        let settingsEnv = loadSettingsEnv()
        let baseURL = settingsEnv?.ANTHROPIC_BASE_URL.flatMap(URL.init(string:)) ?? defaultBaseURL

        // 代理托管场景沿用 load() 语义：不持有 refresh_token，无法也不应刷新。
        if let envToken = settingsEnv?.ANTHROPIC_AUTH_TOKEN, !envToken.isEmpty {
            if envToken == proxyManagedSentinel {
                throw LocalCredentialError.proxyManaged(tool: "Claude Code")
            }
            return ClaudeCredentials(accessToken: envToken, subscriptionType: nil, baseURL: baseURL)
        }

        let (raw, source) = try loadRaw()
        let creds = try decode(raw, baseURL: baseURL)

        // 来源没给 expiresAt 时回退 JWT exp；仍无从判断则按未过期处理。
        let expiry = creds.expiresAt ?? JWT.expiresAt(creds.accessToken)
        if expiry.map({ $0.timeIntervalSinceNow >= refreshLeeway }) ?? true {
            return creds
        }
        // 已过期但没有 refresh_token：交由调用方撞 401，错误信息更明确。
        guard let refresh = creds.refreshToken, !refresh.isEmpty else { return creds }

        let refreshed = try await self.refresh(refreshToken: refresh,
                                               subscriptionType: creds.subscriptionType,
                                               baseURL: baseURL)
        // 写回失败不影响本次取数，下次再刷新即可。
        try? persist(refreshed, into: raw, source: source)
        return refreshed
    }

    private struct RefreshBody: Encodable {
        let grant_type = "refresh_token"
        let refresh_token: String
        let client_id: String
    }

    private struct RefreshResponse: Decodable {
        let access_token: String
        let refresh_token: String?
        let expires_in: Double?
    }

    private static func refresh(refreshToken: String,
                                subscriptionType: String?,
                                baseURL: URL) async throws -> ClaudeCredentials {
        let response = try await CredentialHTTP.postJSON(
            oauthTokenURL,
            body: RefreshBody(refresh_token: refreshToken, client_id: oauthClientID),
            headers: ["anthropic-beta": "oauth-2025-04-20"],
            as: RefreshResponse.self)
        return ClaudeCredentials(
            accessToken: response.access_token,
            subscriptionType: subscriptionType,
            baseURL: baseURL,
            // 服务端可能轮换 refresh_token；未下发则沿用旧值。
            refreshToken: response.refresh_token ?? refreshToken,
            expiresAt: response.expires_in.map { Date().addingTimeInterval($0) })
    }

    /// 保留原 JSON 的其它键，只更新三个字段后原子写回来源。
    private static func persist(_ creds: ClaudeCredentials,
                                into raw: Data,
                                source: TokenSource) throws {
        guard var root = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              var oauth = root["claudeAiOauth"] as? [String: Any] else { return }
        oauth["accessToken"] = creds.accessToken
        if let refresh = creds.refreshToken { oauth["refreshToken"] = refresh }
        if let expiresAt = creds.expiresAt {
            oauth["expiresAt"] = Int(expiresAt.timeIntervalSince1970 * 1000)
        }
        root["claudeAiOauth"] = oauth
        let data = try JSONSerialization.data(withJSONObject: root)

        switch source {
        case .keychain:
            try Keychain.setGenericPasswordString(String(decoding: data, as: UTF8.self),
                                                  service: keychainService)
        case .file(let url):
            try data.write(to: url, options: [.atomic])
            try? FileManager.default.setAttributes([.posixPermissions: 0o600],
                                                   ofItemAtPath: url.path)
        }
    }

    private static func loadSettingsEnv() -> SettingsEnv? {
        let file = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/settings.json")
        guard let data = try? Data(contentsOf: file),
              let settings = try? JSONDecoder().decode(Settings.self, from: data) else { return nil }
        return settings.env
    }

    private static func decode(_ data: Data, baseURL: URL) throws -> ClaudeCredentials {
        do {
            let oauth = try JSONDecoder().decode(Stored.self, from: data).claudeAiOauth
            return ClaudeCredentials(accessToken: oauth.accessToken,
                                     subscriptionType: oauth.subscriptionType,
                                     baseURL: baseURL,
                                     refreshToken: oauth.refreshToken,
                                     expiresAt: oauth.expiresAt.map {
                                         Date(timeIntervalSince1970: $0 / 1000)
                                     })
        } catch {
            throw LocalCredentialError.unreadable(tool: "Claude Code", detail: "\(error)")
        }
    }
}

// MARK: - Codex

/// Codex OAuth 凭据（`auth.json`）。
struct CodexCredentials {
    let accessToken: String
    let accountID: String?
    /// 用于过期后换取新 access token。
    let refreshToken: String?

    init(accessToken: String, accountID: String?, refreshToken: String? = nil) {
        self.accessToken = accessToken
        self.accountID = accountID
        self.refreshToken = refreshToken
    }

    private struct Stored: Decodable {
        struct Tokens: Decodable {
            let access_token: String
            let account_id: String?
            let refresh_token: String?
        }
        let tokens: Tokens?
    }

    /// OAuth 刷新参数，取自 Codex CLI 0.139.0 内置配置。
    private static let oauthTokenURL = URL(string: "https://auth.openai.com/oauth/token")!
    private static let oauthClientID = "app_EMoamEEZ73f0CkXaXp7hrann"
    private static let oauthScope = "openid profile email offline_access"
    /// 距到期不足该余量就提前刷新。
    private static let refreshLeeway: TimeInterval = 5 * 60

    /// 对齐 Codex 自身写入的 `last_refresh` 形状（带小数秒的 ISO8601）。
    private static let lastRefreshFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    /// `$CODEX_HOME/auth.json` → `~/.codex/auth.json`。
    private static var credentialsFile: URL {
        let codexHome = ProcessInfo.processInfo.environment["CODEX_HOME"].map {
            URL(fileURLWithPath: $0, isDirectory: true)
        } ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        return codexHome.appendingPathComponent("auth.json")
    }

    static func load() throws -> CodexCredentials {
        try decode(loadRaw())
    }

    /// 本机是否配置过 Codex。
    static var isConfigured: Bool { probeConfigured { _ = try load() } }

    /// 与 `load()` 相同，但 access token 已过期（或临近过期）时用 refresh_token 换新，
    /// 并把结果原子写回 auth.json。Codex CLI 长期未运行时也能保持配额同步。
    static func loadFresh() async throws -> CodexCredentials {
        let raw = try loadRaw()
        let creds = try decode(raw)

        // auth.json 不存到期时间，从 access token 的 JWT exp 判断；无 exp 则按未过期处理。
        let expiry = JWT.expiresAt(creds.accessToken)
        if expiry.map({ $0.timeIntervalSinceNow >= refreshLeeway }) ?? true {
            return creds
        }
        guard let refresh = creds.refreshToken, !refresh.isEmpty else { return creds }

        let response = try await self.refresh(refreshToken: refresh)
        let refreshed = CodexCredentials(
            accessToken: response.access_token,
            accountID: creds.accountID,
            // 服务端可能轮换 refresh_token；未下发则沿用旧值。
            refreshToken: response.refresh_token ?? refresh)
        // 写回失败不影响本次取数，下次再刷新即可。
        try? persist(refreshed, idToken: response.id_token, into: raw)
        return refreshed
    }

    private static func loadRaw() throws -> Data {
        guard let data = try? Data(contentsOf: credentialsFile) else {
            throw LocalCredentialError.notFound(tool: "Codex")
        }
        return data
    }

    private static func decode(_ data: Data) throws -> CodexCredentials {
        do {
            let stored = try JSONDecoder().decode(Stored.self, from: data)
            guard let token = stored.tokens?.access_token, !token.isEmpty else {
                throw LocalCredentialError.notFound(tool: "Codex")
            }
            return CodexCredentials(accessToken: token,
                                    accountID: stored.tokens?.account_id,
                                    refreshToken: stored.tokens?.refresh_token)
        } catch let err as LocalCredentialError {
            throw err
        } catch {
            throw LocalCredentialError.unreadable(tool: "Codex", detail: "\(error)")
        }
    }

    private struct RefreshBody: Encodable {
        let grant_type = "refresh_token"
        let refresh_token: String
        let client_id: String
        let scope: String
    }

    private struct RefreshResponse: Decodable {
        let access_token: String
        let refresh_token: String?
        let id_token: String?
    }

    private static func refresh(refreshToken: String) async throws -> RefreshResponse {
        try await CredentialHTTP.postJSON(
            oauthTokenURL,
            body: RefreshBody(refresh_token: refreshToken,
                              client_id: oauthClientID,
                              scope: oauthScope),
            as: RefreshResponse.self)
    }

    /// 保留 auth.json 其它键（如 OPENAI_API_KEY），只更新 tokens 内字段与 last_refresh。
    private static func persist(_ creds: CodexCredentials, idToken: String?, into raw: Data) throws {
        guard var root = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              var tokens = root["tokens"] as? [String: Any] else { return }
        tokens["access_token"] = creds.accessToken
        if let refresh = creds.refreshToken { tokens["refresh_token"] = refresh }
        if let idToken { tokens["id_token"] = idToken }
        root["tokens"] = tokens
        root["last_refresh"] = lastRefreshFormatter.string(from: Date())
        let data = try JSONSerialization.data(withJSONObject: root)
        let url = credentialsFile
        try data.write(to: url, options: [.atomic])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

// MARK: - Kimi Code

/// Kimi Code OAuth 凭据（`~/.kimi-code/credentials/kimi-code.json`）。
struct KimiCredentials {
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date

    private static let clientID = "17e5f671-d194-4dfb-9706-5516cb48c098"
    private static let refreshThreshold: TimeInterval = 300

    private struct Stored: Codable {
        var access_token: String
        var refresh_token: String
        var expires_at: Double
        var scope: String?
        var token_type: String?
        var expires_in: Double?
    }

    private struct RefreshResponse: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_in: Double
        let scope: String?
        let token_type: String?
    }

    /// 本机是否配置过 Kimi Code。
    static var isConfigured: Bool { probeConfigured { _ = try loadStored() } }

    static func loadFresh() async throws -> KimiCredentials {
        let stored = try loadStored()
        let creds = KimiCredentials(
            accessToken: stored.access_token,
            refreshToken: stored.refresh_token,
            expiresAt: Date(timeIntervalSince1970: stored.expires_at)
        )
        guard !creds.accessToken.isEmpty else {
            throw LocalCredentialError.notFound(tool: "Kimi Code")
        }
        if creds.expiresAt.timeIntervalSinceNow >= refreshThreshold {
            return creds
        }
        return try await refresh(using: stored)
    }

    private static func loadStored() throws -> Stored {
        let file = credentialsFile()
        guard let data = try? Data(contentsOf: file) else {
            throw LocalCredentialError.notFound(tool: "Kimi Code")
        }
        do {
            return try JSONDecoder().decode(Stored.self, from: data)
        } catch {
            throw LocalCredentialError.unreadable(tool: "Kimi Code", detail: "\(error)")
        }
    }

    private static func refresh(using current: Stored) async throws -> KimiCredentials {
        guard !current.refresh_token.isEmpty else {
            throw LocalCredentialError.unreadable(tool: "Kimi Code", detail: L("cred.detail.kimiRelogin"))
        }

        return try await withFileLock(lockFile()) {
            let latest = try loadStored()
            if latest.refresh_token != current.refresh_token ||
                Date(timeIntervalSince1970: latest.expires_at).timeIntervalSinceNow >= refreshThreshold {
                return KimiCredentials(
                    accessToken: latest.access_token,
                    refreshToken: latest.refresh_token,
                    expiresAt: Date(timeIntervalSince1970: latest.expires_at)
                )
            }

            let response = try await CredentialHTTP.postForm(
                URL(string: "https://auth.kimi.com/api/oauth/token")!,
                fields: [
                    "client_id": clientID,
                    "grant_type": "refresh_token",
                    "refresh_token": latest.refresh_token,
                ],
                headers: [
                    "X-Msh-Platform": "kimi_cli",
                ],
                as: RefreshResponse.self
            )

            let refreshed = Stored(
                access_token: response.access_token,
                refresh_token: response.refresh_token,
                expires_at: Date().addingTimeInterval(response.expires_in).timeIntervalSince1970,
                scope: response.scope,
                token_type: response.token_type,
                expires_in: response.expires_in
            )
            try save(refreshed)
            return KimiCredentials(
                accessToken: refreshed.access_token,
                refreshToken: refreshed.refresh_token,
                expiresAt: Date(timeIntervalSince1970: refreshed.expires_at)
            )
        }
    }

    private static func credentialsFile() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".kimi-code/credentials/kimi-code.json")
    }

    private static func lockFile() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".kimi-code/credentials/quotapal-kimi.lock")
    }

    private static func save(_ stored: Stored) throws {
        let file = credentialsFile()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(stored)
        let temp = file.deletingLastPathComponent()
            .appendingPathComponent(".kimi-code.\(UUID().uuidString).tmp")
        try data.write(to: temp, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temp.path)
        if FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
        try FileManager.default.moveItem(at: temp, to: file)
    }
}

// MARK: - Cursor

/// Cursor OAuth 凭据（Cursor Desktop state.vscdb 优先，Keychain 回退）。
struct CursorCredentials {
    let accessToken: String
    let refreshToken: String?
    let expiresAt: Date?
    let source: Source

    enum Source {
        case sqlite
        case keychain
        case environment
    }

    /// 本机是否配置过 Cursor。
    static var isConfigured: Bool { probeConfigured { _ = try load() } }

    static func loadFresh() async throws -> CursorCredentials {
        var creds = try load()
        if let expiresAt = creds.expiresAt, expiresAt.timeIntervalSinceNow < 5 * 60 {
            guard let refreshToken = creds.refreshToken, !refreshToken.isEmpty else {
                throw LocalCredentialError.unreadable(tool: "Cursor", detail: L("cred.detail.cursorRelogin"))
            }
            creds = try await refresh(refreshToken: refreshToken, source: creds.source)
        }
        guard !creds.accessToken.isEmpty else {
            throw LocalCredentialError.notFound(tool: "Cursor")
        }
        return creds
    }

    private static func load() throws -> CursorCredentials {
        if let token = ProcessInfo.processInfo.environment["CURSOR_TOKEN"], !token.isEmpty {
            return CursorCredentials(accessToken: token, refreshToken: nil,
                                     expiresAt: JWT.expiresAt(token), source: .environment)
        }

        let sqlite = readSQLiteCredentials()
        let keychain = readKeychainCredentials()
        if let sqlite, sqlite.accessToken != "" || sqlite.refreshToken != nil {
            if let keychain,
               sqlite.membership == "free",
               let sqliteSubject = JWT.subject(sqlite.accessToken),
               let keychainSubject = JWT.subject(keychain.accessToken),
               sqliteSubject != keychainSubject {
                return keychain
            }
            return sqlite.credentials
        }
        if let keychain { return keychain }
        throw LocalCredentialError.notFound(tool: "Cursor")
    }

    private static func refresh(refreshToken: String, source: Source) async throws -> CursorCredentials {
        struct Body: Encodable {
            let grant_type = "refresh_token"
            let client_id = "KbZUR41cY7W6zRSdpSUJ7I7mLYBKOCmB"
            let refresh_token: String
        }
        struct Response: Decodable {
            let access_token: String
            let refresh_token: String?
            let shouldLogout: Bool?
        }

        let response = try await CredentialHTTP.postJSON(
            URL(string: "https://api2.cursor.sh/oauth/token")!,
            body: Body(refresh_token: refreshToken),
            as: Response.self
        )
        if response.shouldLogout == true {
            throw LocalCredentialError.unreadable(tool: "Cursor", detail: L("cred.detail.cursorExpired"))
        }
        let newRefresh = response.refresh_token ?? refreshToken
        let refreshed = CursorCredentials(accessToken: response.access_token,
                                          refreshToken: newRefresh,
                                          expiresAt: JWT.expiresAt(response.access_token),
                                          source: source)
        try? persist(refreshed)
        return refreshed
    }

    private struct SQLiteAuth {
        let credentials: CursorCredentials
        let membership: String?
        var accessToken: String { credentials.accessToken }
        var refreshToken: String? { credentials.refreshToken }
    }

    private static func readSQLiteCredentials() -> SQLiteAuth? {
        let db = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Cursor/User/globalStorage/state.vscdb")
        guard FileManager.default.fileExists(atPath: db.path) else { return nil }
        let access = readCursorState(db: db, key: "cursorAuth/accessToken") ?? ""
        let refresh = readCursorState(db: db, key: "cursorAuth/refreshToken")
        let membership = readCursorState(db: db, key: "cursorAuth/stripeMembershipType")?.lowercased()
        guard !access.isEmpty || refresh != nil else { return nil }
        return SQLiteAuth(
            credentials: CursorCredentials(accessToken: access, refreshToken: refresh,
                                           expiresAt: JWT.expiresAt(access), source: .sqlite),
            membership: membership
        )
    }

    private static func readKeychainCredentials() -> CursorCredentials? {
        let access = Keychain.genericPasswordString(service: "cursor-access-token") ?? ""
        let refresh = Keychain.genericPasswordString(service: "cursor-refresh-token")
        guard !access.isEmpty || refresh != nil else { return nil }
        return CursorCredentials(accessToken: access, refreshToken: refresh,
                                 expiresAt: JWT.expiresAt(access), source: .keychain)
    }

    private static func readCursorState(db: URL, key: String) -> String? {
        runSQLite(db: db, sql: "SELECT value FROM ItemTable WHERE key = '\(key)' LIMIT 1;")
    }

    private static func persist(_ creds: CursorCredentials) throws {
        if creds.source == .sqlite {
            let db = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/Cursor/User/globalStorage/state.vscdb")
            if FileManager.default.fileExists(atPath: db.path) {
                _ = runSQLite(db: db, sql: "INSERT OR REPLACE INTO ItemTable (key, value) VALUES ('cursorAuth/accessToken', '\(sqliteEscape(creds.accessToken))');")
                if let refresh = creds.refreshToken {
                    _ = runSQLite(db: db, sql: "INSERT OR REPLACE INTO ItemTable (key, value) VALUES ('cursorAuth/refreshToken', '\(sqliteEscape(refresh))');")
                }
            }
        }
        try Keychain.setGenericPasswordString(creds.accessToken, service: "cursor-access-token")
        if let refresh = creds.refreshToken {
            try Keychain.setGenericPasswordString(refresh, service: "cursor-refresh-token")
        }
    }
}

// MARK: - MiniMax

struct MiniMaxCredentials {
    let apiKey: String
    let region: String

    /// 本机是否配置过 MiniMax（缺 key 抛 missingAPIKey，视为未配置）。
    static var isConfigured: Bool { probeConfigured { _ = try load() } }

    static func load() throws -> MiniMaxCredentials {
        // 占位符视同未设置，继续往下找真实配置。
        if let key = nonEmpty(ProcessInfo.processInfo.environment["MINIMAX_API_KEY"]),
           !looksLikePlaceholderKey(key) {
            guard looksLikeTokenPlanKey(key) else {
                throw LocalCredentialError.unsupportedAPIKey(
                    tool: "MiniMax",
                    expectedPrefix: "sk-cp",
                    sources: ["MINIMAX_API_KEY"]
                )
            }
            return MiniMaxCredentials(apiKey: key,
                                      region: normalizedRegion(ProcessInfo.processInfo.environment["MINIMAX_REGION"],
                                                               baseURL: nil))
        }

        var unsupportedLocalKeyPaths: [String] = []
        for file in configFiles() {
            if let local = loadFromMavisConfig(file) {
                // 占位符不记为「类型不对」，否则会催用户去改一个他从没配过的 key。
                if looksLikePlaceholderKey(local.apiKey) { continue }
                guard looksLikeTokenPlanKey(local.apiKey) else {
                    unsupportedLocalKeyPaths.append(file.path)
                    continue
                }
                return MiniMaxCredentials(apiKey: local.apiKey,
                                          region: normalizedRegion(ProcessInfo.processInfo.environment["MINIMAX_REGION"],
                                                                   baseURL: local.baseURL))
            }
        }

        if !unsupportedLocalKeyPaths.isEmpty {
            throw LocalCredentialError.unsupportedAPIKey(
                tool: "MiniMax",
                expectedPrefix: "sk-cp",
                sources: unsupportedLocalKeyPaths
            )
        }

        throw LocalCredentialError.missingAPIKey(
            tool: "MiniMax",
            variable: "MINIMAX_API_KEY",
            checkedPaths: configFiles().map(\.path)
        )
    }

    private static func configFiles() -> [URL] {
        [
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".minimax/config.yaml"),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".mavis/config.yaml"),
        ]
    }

    private static func loadFromMavisConfig(_ file: URL) -> (apiKey: String, baseURL: String?)? {
        guard let text = try? String(contentsOf: file) else { return nil }
        var stack: [(indent: Int, key: String)] = []
        var apiKey: String?
        var baseURL: String?

        for line in text.components(separatedBy: .newlines) {
            let withoutComment = stripYAMLComment(line)
            let trimmed = withoutComment.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("- ") else { continue }
            let indent = withoutComment.prefix { $0 == " " }.count
            while let last = stack.last, last.indent >= indent { stack.removeLast() }

            let parts = trimmed.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard let rawKey = parts.first else { continue }
            let key = String(rawKey).trimmingCharacters(in: .whitespacesAndNewlines)
            let rawValue = parts.count > 1 ? String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines) : ""
            let path = stack.map(\.key) + [key]

            if path == ["provider", "minimax", "options", "apiKey"] {
                apiKey = nonEmpty(unquoteYAML(rawValue))
            } else if path == ["provider", "minimax", "options", "baseURL"] {
                baseURL = nonEmpty(unquoteYAML(rawValue))
            }

            if rawValue.isEmpty {
                stack.append((indent, key))
            }
        }

        guard let apiKey else { return nil }
        return (apiKey, baseURL)
    }

    private static func normalizedRegion(_ raw: String?, baseURL: String?) -> String {
        if let raw = nonEmpty(raw)?.lowercased() {
            return raw == "cn" ? "cn" : "global"
        }
        if let baseURL = baseURL?.lowercased(), baseURL.contains("minimaxi.com") {
            return "cn"
        }
        return "global"
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private static func looksLikeTokenPlanKey(_ value: String) -> Bool {
        value.hasPrefix("sk-cp")
    }

    /// 明显是文档占位符而非真实 key（如 `sk-xxx`）。这类配置等同没配过，
    /// 按未配置处理让该 provider 不进面板；真实但类型不对的 key 仍会提示，
    /// 那才是用户需要动手改的情况。
    static func looksLikePlaceholderKey(_ value: String) -> Bool {
        let key = value.lowercased()
        let markers = ["xxx", "your", "example", "placeholder", "changeme", "todo", "<", ">"]
        if markers.contains(where: key.contains) { return true }
        return key.count < 10   // 真实 key 远长于此，过短只可能是截断示例
    }

    private static func unquoteYAML(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return trimmed }
        let first = trimmed.first
        let last = trimmed.last
        if (first == "\"" && last == "\"") || (first == "'" && last == "'") {
            return String(trimmed.dropFirst().dropLast())
        }
        return trimmed
    }

    private static func stripYAMLComment(_ line: String) -> String {
        var result = ""
        var quote: Character?
        var previous: Character?
        for ch in line {
            if ch == "\"" || ch == "'" {
                if quote == ch {
                    quote = nil
                } else if quote == nil {
                    quote = ch
                }
            }
            if ch == "#", quote == nil, previous?.isWhitespace ?? true {
                break
            }
            result.append(ch)
            previous = ch
        }
        return result
    }
}

// MARK: - Gemini CLI

struct GeminiCredentials {
    let accessToken: String
    let refreshToken: String?
    let expiresAt: Date?

    private struct Stored: Codable {
        var access_token: String?
        var refresh_token: String?
        var id_token: String?
        var scope: String?
        var token_type: String?
        var expiry_date: Double?
    }

    private struct RefreshResponse: Decodable {
        let access_token: String
        let expires_in: Double
        let scope: String?
        let token_type: String?
        let id_token: String?
    }

    /// 本机是否配置过 Gemini CLI。只有一份过期又无法续期的凭据不算配置过。
    static var isConfigured: Bool { probeConfigured { _ = try usableStored() } }

    /// 读出凭据并确认它至少还有能用的可能：要么未过期，要么能刷新。
    /// 二者皆无说明这份凭据从未生效过（例如残留的桩文件），等同未登录——
    /// 此时提示「重新登录」是误导，用户可能根本没装过这个工具。
    private static func usableStored() throws -> Stored {
        let stored = try loadStored()
        guard isUsable(accessToken: stored.access_token,
                       expiryDateMillis: stored.expiry_date,
                       refreshToken: stored.refresh_token) else {
            throw LocalCredentialError.notFound(tool: "Gemini CLI")
        }
        return stored
    }

    /// 判定规则本身，与文件读取解耦以便单测。
    static func isUsable(accessToken: String?, expiryDateMillis: Double?,
                         refreshToken: String?, now: Date = Date()) -> Bool {
        guard let token = accessToken, !token.isEmpty else { return false }
        let expired = (expiryDateMillis.map { Date(timeIntervalSince1970: $0 / 1000) }
                       ?? .distantFuture) <= now
        let canRefresh = !(refreshToken ?? "").isEmpty
        return !expired || canRefresh
    }

    static func loadFresh() async throws -> GeminiCredentials {
        var stored = try usableStored()
        let expiresAt = stored.expiry_date.map { Date(timeIntervalSince1970: $0 / 1000) }
        if let token = stored.access_token, !token.isEmpty,
           expiresAt?.timeIntervalSinceNow ?? .greatestFiniteMagnitude >= 15 * 60 {
            return GeminiCredentials(accessToken: token,
                                     refreshToken: stored.refresh_token,
                                     expiresAt: expiresAt)
        }
        guard let refresh = stored.refresh_token, !refresh.isEmpty else {
            throw LocalCredentialError.unreadable(tool: "Gemini CLI", detail: L("cred.detail.geminiRelogin"))
        }
        let refreshed = try await refreshToken(refresh)
        stored.access_token = refreshed.access_token
        stored.expiry_date = Date().addingTimeInterval(refreshed.expires_in).timeIntervalSince1970 * 1000
        if let scope = refreshed.scope { stored.scope = scope }
        if let tokenType = refreshed.token_type { stored.token_type = tokenType }
        if let idToken = refreshed.id_token { stored.id_token = idToken }
        try save(stored)
        return GeminiCredentials(accessToken: refreshed.access_token,
                                 refreshToken: stored.refresh_token,
                                 expiresAt: Date(timeIntervalSince1970: (stored.expiry_date ?? 0) / 1000))
    }

    private static func loadStored() throws -> Stored {
        let file = credentialsFile()
        guard let data = try? Data(contentsOf: file) else {
            throw LocalCredentialError.notFound(tool: "Gemini CLI")
        }
        do {
            return try JSONDecoder().decode(Stored.self, from: data)
        } catch {
            throw LocalCredentialError.unreadable(tool: "Gemini CLI", detail: "\(error)")
        }
    }

    /// Google 的 token endpoint 要求 client_id + client_secret。这两个值属于
    /// Gemini CLI 自己的 OAuth 客户端，不随本仓库分发：公开仓库里放 `GOCSPX-`
    /// 形态的 secret 会被密钥扫描判定为泄露并触发吊销。需要 Gemini 续期的用户
    /// 自行通过环境变量提供；未提供时不影响未过期的 token 继续可用。
    private static let clientIDVariable = "GEMINI_CLIENT_ID"
    private static let clientSecretVariable = "GEMINI_CLIENT_SECRET"

    private static func refreshToken(_ refreshToken: String) async throws -> RefreshResponse {
        let env = ProcessInfo.processInfo.environment
        guard let clientID = env[clientIDVariable], !clientID.isEmpty,
              let clientSecret = env[clientSecretVariable], !clientSecret.isEmpty else {
            throw LocalCredentialError.unreadable(
                tool: "Gemini CLI",
                detail: String(format: L("cred.detail.geminiClientMissing"),
                               clientIDVariable, clientSecretVariable))
        }
        return try await CredentialHTTP.postForm(
            URL(string: "https://oauth2.googleapis.com/token")!,
            fields: [
                "grant_type": "refresh_token",
                "refresh_token": refreshToken,
                "client_id": clientID,
                "client_secret": clientSecret,
            ],
            headers: ["User-Agent": "QuotaPal"],
            as: RefreshResponse.self
        )
    }

    private static func credentialsFile() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".gemini/oauth_creds.json")
    }

    private static func save(_ stored: Stored) throws {
        let file = credentialsFile()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(stored)
        try data.write(to: file, options: [.atomic])
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}

// MARK: - Keychain

/// 最小 Keychain 读取封装（generic password）。
enum Keychain {
    /// 按 service 名读 generic password 的 data；找不到返回 nil。
    static func genericPassword(service: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return data
    }

    static func genericPasswordString(service: String) -> String? {
        genericPassword(service: service).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func setGenericPasswordString(_ value: String, service: String) throws {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        let attrs: [String: Any] = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if status == errSecSuccess { return }
        if status == errSecItemNotFound {
            var item = query
            item[kSecValueData as String] = data
            let add = SecItemAdd(item as CFDictionary, nil)
            if add == errSecSuccess { return }
            throw LocalCredentialError.unreadable(tool: service, detail: "Keychain write failed: \(add)")
        }
        throw LocalCredentialError.unreadable(tool: service, detail: "Keychain update failed: \(status)")
    }
}

// MARK: - Shared helpers

private enum CredentialHTTP {
    static func postForm<T: Decodable>(
        _ url: URL,
        fields: [String: String],
        headers: [String: String] = [:],
        as type: T.Type
    ) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = fields.map {
            "\($0.key.urlQueryEscaped)=\($0.value.urlQueryEscaped)"
        }.joined(separator: "&").data(using: .utf8)
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        return try await send(request, as: type)
    }

    static func postJSON<Body: Encodable, T: Decodable>(
        _ url: URL,
        body: Body,
        headers: [String: String] = [:],
        as type: T.Type
    ) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
        return try await send(request, as: type)
    }

    private static func send<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LocalCredentialError.unreadable(tool: "OAuth", detail: "missing HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 || http.statusCode == 403 {
                throw LocalCredentialError.unreadable(tool: "OAuth", detail: L("cred.detail.invalid"))
            }
            throw LocalCredentialError.unreadable(tool: "OAuth", detail: "HTTP \(http.statusCode)")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

private func withFileLock<T>(_ url: URL, operation: () async throws -> T) async throws -> T {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                            withIntermediateDirectories: true)
    let fd = open(url.path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
    guard fd >= 0 else { return try await operation() }
    defer { close(fd) }
    _ = flock(fd, LOCK_EX)
    defer { _ = flock(fd, LOCK_UN) }
    return try await operation()
}

private func runSQLite(db: URL, sql: String) -> String? {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
    process.arguments = [db.path, sql]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = Pipe()
    do {
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    } catch {
        return nil
    }
}

private func sqliteEscape(_ value: String) -> String {
    value.replacingOccurrences(of: "'", with: "''")
}

private enum JWT {
    static func expiresAt(_ token: String) -> Date? {
        claim(token, key: "exp").flatMap { value in
            if let double = value as? Double { return Date(timeIntervalSince1970: double) }
            if let int = value as? Int { return Date(timeIntervalSince1970: Double(int)) }
            return nil
        }
    }

    static func subject(_ token: String) -> String? {
        guard let raw = claim(token, key: "sub") as? String else { return nil }
        if let pipe = raw.lastIndex(of: "|") {
            return String(raw[raw.index(after: pipe)...])
        }
        return raw
    }

    private static func claim(_ token: String, key: String) -> Any? {
        let parts = token.split(separator: ".")
        guard parts.count > 1 else { return nil }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload.append("=") }
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json[key]
    }
}

private extension String {
    var urlQueryEscaped: String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: ":#[]@!$&'()*+,;=")
        return addingPercentEncoding(withAllowedCharacters: allowed) ?? self
    }
}
#endif
