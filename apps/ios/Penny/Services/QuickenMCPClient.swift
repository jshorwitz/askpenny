import AuthenticationServices
import CryptoKit
import Foundation
import Security

enum FinancialProvider: String, CaseIterable, Identifiable, Sendable {
    case quickenSimplifi
    case monarchMoney

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .quickenSimplifi: "Quicken Simplifi"
        case .monarchMoney: "Monarch Money"
        }
    }

    var logoAsset: String {
        switch self {
        case .quickenSimplifi: "quicken-simplifi"
        case .monarchMoney: "monarch-money"
        }
    }

    var mcpURL: URL {
        switch self {
        case .quickenSimplifi: URL(string: "https://mcp.quicken.com/api/mcp")!
        case .monarchMoney: URL(string: "https://api.monarch.com/mcp")!
        }
    }

    var protectedResourceMetadataURL: URL {
        switch self {
        case .quickenSimplifi: URL(string: "https://mcp.quicken.com/.well-known/oauth-protected-resource")!
        case .monarchMoney: URL(string: "https://api.monarch.com/.well-known/oauth-protected-resource")!
        }
    }

    var authorizationServerMetadataURL: URL {
        switch self {
        case .quickenSimplifi: URL(string: "https://mcp.quicken.com/.well-known/oauth-authorization-server")!
        case .monarchMoney: URL(string: "https://api.monarch.com/.well-known/oauth-authorization-server")!
        }
    }
}

struct MCPOAuthMetadata: Decodable, Sendable {
    let issuer: String?
    let authorizationEndpoint: String?
    let tokenEndpoint: String?
    let registrationEndpoint: String?

    enum CodingKeys: String, CodingKey {
        case issuer
        case authorizationEndpoint = "authorization_endpoint"
        case tokenEndpoint = "token_endpoint"
        case registrationEndpoint = "registration_endpoint"
    }
}

struct MCPProbeResult: Sendable {
    let provider: FinancialProvider
    let reachable: Bool
    let authorizationEndpoint: String?
    let statusMessage: String
}

struct PKCEPair: Sendable {
    let verifier: String
    let challenge: String
    let state: String

    static func generate() -> PKCEPair {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let verifier = Data(bytes).base64URLEncoded()
        let digest = SHA256.hash(data: Data(verifier.utf8))
        let challenge = Data(digest).base64URLEncoded()

        var stateBytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, stateBytes.count, &stateBytes)
        let state = Data(stateBytes).base64URLEncoded()
        return PKCEPair(verifier: verifier, challenge: challenge, state: state)
    }
}

extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// Real OAuth 2.1 DCR + PKCE + Streamable HTTP MCP client for Quicken Simplifi & Monarch Money.
@MainActor
final class QuickenMCPClient: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let callbackScheme = "penny"
    static let redirectURI = "penny://oauth-callback"

    private let session: URLSession
    private var activeAuthSession: ASWebAuthenticationSession?

    init(session: URLSession = .shared) {
        self.session = session
        super.init()
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            return scenes.first?.windows.first(where: { $0.isKeyWindow }) ?? ASPresentationAnchor()
        }
    }

    func probeProvider(_ provider: FinancialProvider) async -> MCPProbeResult {
        do {
            let meta = try await discoverMetadata(for: provider)
            return MCPProbeResult(
                provider: provider,
                reachable: meta.authorizationEndpoint != nil,
                authorizationEndpoint: meta.authorizationEndpoint,
                statusMessage: meta.authorizationEndpoint != nil ? "OAuth 2.1 ready" : "Metadata incomplete"
            )
        } catch {
            return MCPProbeResult(
                provider: provider,
                reachable: false,
                authorizationEndpoint: nil,
                statusMessage: error.localizedDescription
            )
        }
    }

    func discoverMetadata(for provider: FinancialProvider) async throws -> MCPOAuthMetadata {
        var req = URLRequest(url: provider.authorizationServerMetadataURL)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 10
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "PennyMCP", code: 1, userInfo: [NSLocalizedDescriptionKey: "OAuth discovery unavailable"])
        }
        return try JSONDecoder().decode(MCPOAuthMetadata.self, from: data)
    }

    func connect(provider: FinancialProvider) async throws -> [String] {
        let meta = try await discoverMetadata(for: provider)
        guard let authStr = meta.authorizationEndpoint, let authBase = URL(string: authStr),
              let tokenStr = meta.tokenEndpoint, let tokenURL = URL(string: tokenStr) else {
            throw NSError(domain: "PennyMCP", code: 2, userInfo: [NSLocalizedDescriptionKey: "Missing OAuth endpoints"])
        }

        let clientID = try await registerDynamicClient(meta: meta)
        let pkce = PKCEPair.generate()

        var comps = URLComponents(url: authBase, resolvingAgainstBaseURL: false)!
        comps.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_challenge", value: pkce.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: pkce.state),
            URLQueryItem(name: "resource", value: provider.mcpURL.absoluteString)
        ]

        guard let authorizeURL = comps.url else {
            throw NSError(domain: "PennyMCP", code: 3, userInfo: [NSLocalizedDescriptionKey: "Invalid authorize URL"])
        }

        let callbackURL = try await runWebAuth(url: authorizeURL)
        let cbComps = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)
        let code = cbComps?.queryItems?.first(where: { $0.name == "code" })?.value
        let returnedState = cbComps?.queryItems?.first(where: { $0.name == "state" })?.value
        guard let code, returnedState == pkce.state else {
            throw NSError(domain: "PennyMCP", code: 4, userInfo: [NSLocalizedDescriptionKey: "Authorization canceled or state mismatch"])
        }

        let accessToken = try await exchangeCode(
            tokenURL: tokenURL,
            clientID: clientID,
            code: code,
            verifier: pkce.verifier,
            resource: provider.mcpURL.absoluteString
        )
        KeychainVault.save(accessToken, account: "mcp-token-\(provider.rawValue)")

        let tools = try await listMCPTools(endpoint: provider.mcpURL, token: accessToken)
        return tools
    }

    func savedToken(for provider: FinancialProvider) -> String? {
        KeychainVault.read(account: "mcp-token-\(provider.rawValue)")
    }

    func disconnect(provider: FinancialProvider) {
        KeychainVault.delete(account: "mcp-token-\(provider.rawValue)")
    }

    private func registerDynamicClient(meta: MCPOAuthMetadata) async throws -> String {
        guard let regStr = meta.registrationEndpoint, let regURL = URL(string: regStr) else {
            return "penny-ios-public-client"
        }
        var req = URLRequest(url: regURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "client_name": "Penny iOS",
            "client_uri": "https://askpenny.bot",
            "redirect_uris": [Self.redirectURI],
            "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"],
            "token_endpoint_auth_method": "none"
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let cid = obj["client_id"] as? String {
            return cid
        }
        return "penny-ios-public-client"
    }

    private func runWebAuth(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let auth = ASWebAuthenticationSession(url: url, callbackURLScheme: Self.callbackScheme) { cbURL, err in
                self.activeAuthSession = nil
                if let err {
                    continuation.resume(throwing: err)
                } else if let cbURL {
                    continuation.resume(returning: cbURL)
                } else {
                    continuation.resume(throwing: NSError(domain: "PennyMCP", code: 5, userInfo: [NSLocalizedDescriptionKey: "No callback URL"]))
                }
            }
            auth.presentationContextProvider = self
            auth.prefersEphemeralWebBrowserSession = false
            self.activeAuthSession = auth
            auth.start()
        }
    }

    private func exchangeCode(tokenURL: URL, clientID: String, code: String, verifier: String, resource: String) async throws -> String {
        var req = URLRequest(url: tokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = [
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_verifier", value: verifier),
            URLQueryItem(name: "resource", value: resource)
        ]
        req.httpBody = body.percentEncodedQuery?.data(using: .utf8)
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["access_token"] as? String else {
            throw NSError(domain: "PennyMCP", code: 6, userInfo: [NSLocalizedDescriptionKey: "Token exchange failed"])
        }
        return token
    }

    private func listMCPTools(endpoint: URL, token: String) async throws -> [String] {
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        let rpc: [String: Any] = ["jsonrpc": "2.0", "id": 1, "method": "tools/list", "params": [:]]
        req.httpBody = try JSONSerialization.data(withJSONObject: rpc)
        let (data, _) = try await session.data(for: req)
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let result = json["result"] as? [String: Any],
           let tools = result["tools"] as? [[String: Any]] {
            return tools.compactMap { $0["name"] as? String }
        }
        return []
    }
}

enum KeychainVault {
    private static let service = "bot.askpenny.penny.vault"

    static func save(_ value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
