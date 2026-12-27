import Foundation

/// Live client bridging the native SwiftUI Penny iOS app to a private Household Operations Vault
/// (`/api/auth/login`, `/api/dashboard`, `/api/penny/call-request`, `/api/bots/chat`).
/// Supports both local loopback (`http://127.0.0.1:8484`) and private HTTPS Daytona/Cloud Run vaults.
struct VaultDashboardDTO: Decodable, Sendable {
    let generatedAt: String?
    let referenceDate: String?
    let runway: VaultRunwayDTO?
    let utilities: [VaultUtilityBillDTO]?
    let billRoutes: [VaultBillRouteDTO]?
    let schedules: [VaultScheduleEventDTO]?
    let callRequests: [VaultCallRequestDTO]?
    let members: [VaultMemberDTO]?
}

struct VaultMemberDTO: Decodable, Sendable {
    let email: String
    let displayName: String?
    let role: String?
}

struct VaultUtilityBillDTO: Decodable, Sendable {
    let id: String
    let category: String // electricity | gas | water | waste | internet | home_services
    let providerName: String
    let billingPeriod: String?
    let dueDate: String?
    let amountCents: Int?
    let usageAmount: Double?
    let usageUnit: String?
    let status: String
    let autopay: Bool?
    let anomalyNote: String?
}

struct VaultBillRouteDTO: Decodable, Sendable {
    let id: String
    let payeeName: String
    let category: String?
    let monthlyAmountCents: Int
    let draftDay: Int?
    let routingStatus: String?
    let isEssential: Bool?
    let notes: String?
}

struct VaultRunwayDTO: Decodable, Sendable {
    let checkingCashCents: Int?
    let redLineFloorCents: Int?
    let usableCushionCents: Int?
    let guardrails: [VaultGuardrailDTO]?
    let cancelList: [VaultCancelItemDTO]?
    let recentTransactions: [VaultTransactionDTO]?
}

struct VaultGuardrailDTO: Decodable, Sendable {
    let id: String
    let categoryKey: String
    let label: String
    let monthlyCapCents: Int
    let spentThisMonthCents: Int
}

struct VaultCancelItemDTO: Decodable, Sendable {
    let id: String
    let serviceName: String
    let monthlyCents: Int
    let billedVia: String?
    let status: String
    let actionNote: String?
    let cancelUrl: String?
}

struct VaultTransactionDTO: Decodable, Sendable {
    let id: String
    let postedDate: String?
    let merchant: String
    let budgetCategoryKey: String?
    let amountCents: Int
    let direction: String?
}

struct VaultScheduleEventDTO: Decodable, Sendable {
    let id: String
    let domain: String
    let calendarOrTeam: String?
    let title: String
    let plainDate: String
    let startTime: String?
    let location: String?
}

struct VaultCallRequestDTO: Decodable, Sendable {
    let id: String
    let vendorName: String
    let actionType: String
    let currentMonthlyCents: Int
    let targetMonthlyCents: Int?
    let status: String
    let transcriptSummary: String?
    let durationLabel: String?
}

struct VaultLoginResponseDTO: Decodable, Sendable {
    let ok: Bool?
    let csrfToken: String?
}

struct VaultBotChatResponseDTO: Decodable, Sendable {
    let ok: Bool?
    let reply: String?
    let assistantMessage: VaultBotMessageDTO?
}

struct VaultBotMessageDTO: Decodable, Sendable {
    let content: String?
}

struct HouseholdVaultConfig: Sendable {
    let baseURL: URL
    let sessionCookie: String?
    let csrfToken: String?
    let previewToken: String?
}

final class HouseholdVaultClient: Sendable {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    static func savedConfig() -> HouseholdVaultConfig? {
        guard let urlStr = KeychainVault.read(account: "vault-base-url"),
              let url = URL(string: urlStr) else { return nil }
        return HouseholdVaultConfig(
            baseURL: url,
            sessionCookie: KeychainVault.read(account: "vault-session-cookie"),
            csrfToken: KeychainVault.read(account: "vault-csrf-token"),
            previewToken: KeychainVault.read(account: "vault-preview-token")
        )
    }

    static func saveConfig(_ config: HouseholdVaultConfig) {
        KeychainVault.save(config.baseURL.absoluteString, account: "vault-base-url")
        if let cookie = config.sessionCookie, !cookie.isEmpty {
            KeychainVault.save(cookie, account: "vault-session-cookie")
        }
        if let csrf = config.csrfToken, !csrf.isEmpty {
            KeychainVault.save(csrf, account: "vault-csrf-token")
        }
        if let pt = config.previewToken, !pt.isEmpty {
            KeychainVault.save(pt, account: "vault-preview-token")
        } else {
            KeychainVault.delete(account: "vault-preview-token")
        }
    }

    static func clearConfig() {
        KeychainVault.delete(account: "vault-base-url")
        KeychainVault.delete(account: "vault-session-cookie")
        KeychainVault.delete(account: "vault-csrf-token")
        KeychainVault.delete(account: "vault-preview-token")
    }

    /// Authenticates against `/api/auth/login`, captures the `hh_vault_session` cookie + CSRF token, and stores them in Keychain.
    func login(
        baseURLString: String,
        email: String,
        password: String,
        previewToken: String? = nil
    ) async throws -> HouseholdVaultConfig {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let baseURL = URL(string: trimmed), baseURL.scheme == "https" || baseURL.scheme == "http" else {
            throw NSError(domain: "PennyVault", code: 10, userInfo: [NSLocalizedDescriptionKey: "Enter a valid https:// or http:// vault URL."])
        }

        let loginURL = baseURL.appendingPathComponent("api/auth/login")
        var req = URLRequest(url: loginURL)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let pt = previewToken?.trimmingCharacters(in: .whitespacesAndNewlines), !pt.isEmpty {
            req.setValue(pt, forHTTPHeaderField: "X-Daytona-Preview-Token")
            req.setValue("true", forHTTPHeaderField: "X-Daytona-Skip-Preview-Warning")
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
            "password": password
        ])

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let msg = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            throw NSError(domain: "PennyVault", code: 11, userInfo: [NSLocalizedDescriptionKey: msg ?? "Vault sign-in failed. Check email and password."])
        }

        let setCookie = http.value(forHTTPHeaderField: "Set-Cookie") ?? ""
        let cookiePair = setCookie.components(separatedBy: ";").first?.trimmingCharacters(in: .whitespacesAndNewlines)
        let decoded = try? JSONDecoder().decode(VaultLoginResponseDTO.self, from: data)

        let cfg = HouseholdVaultConfig(
            baseURL: baseURL,
            sessionCookie: (cookiePair?.isEmpty == false) ? cookiePair : nil,
            csrfToken: decoded?.csrfToken,
            previewToken: previewToken?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        )
        Self.saveConfig(cfg)
        return cfg
    }

    func fetchDashboard(config: HouseholdVaultConfig) async throws -> VaultDashboardDTO {
        let url = config.baseURL.appendingPathComponent("api/dashboard")
        var req = makeRequest(url: url, method: "GET", config: config)
        req.timeoutInterval = 12
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "PennyVault", code: 1, userInfo: [NSLocalizedDescriptionKey: "Vault sign-in required or server unreachable."])
        }
        return try JSONDecoder().decode(VaultDashboardDTO.self, from: data)
    }

    func submitCallApproval(
        config: HouseholdVaultConfig,
        vendorName: String,
        actionType: String,
        currentMonthlyDollars: Double,
        targetMonthlyDollars: Double?
    ) async throws {
        let url = config.baseURL.appendingPathComponent("api/penny/call-request")
        var req = makeRequest(url: url, method: "POST", config: config)
        var body: [String: Any] = [
            "vendorName": vendorName,
            "actionType": actionType,
            "currentMonthlyDollars": currentMonthlyDollars,
            "maxContractMonths": 12,
            "userApproved": true
        ]
        if let target = targetMonthlyDollars {
            body["targetMonthlyDollars"] = target
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (_, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "PennyVault", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not save call request to vault."])
        }
    }

    func askVaultPenny(config: HouseholdVaultConfig, message: String) async throws -> String? {
        let url = config.baseURL.appendingPathComponent("api/bots/chat")
        var req = makeRequest(url: url, method: "POST", config: config)
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "botId": "steward",
            "message": message
        ])
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return nil
        }
        let decoded = try JSONDecoder().decode(VaultBotChatResponseDTO.self, from: data)
        return decoded.assistantMessage?.content ?? decoded.reply
    }

    private func makeRequest(url: URL, method: String, config: HouseholdVaultConfig) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if method == "POST" {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let csrf = config.csrfToken, !csrf.isEmpty {
                req.setValue(csrf, forHTTPHeaderField: "X-CSRF-Token")
            }
        }
        if let cookie = config.sessionCookie, !cookie.isEmpty {
            req.setValue(cookie, forHTTPHeaderField: "Cookie")
        }
        if let preview = config.previewToken, !preview.isEmpty {
            req.setValue(preview, forHTTPHeaderField: "X-Daytona-Preview-Token")
            req.setValue("true", forHTTPHeaderField: "X-Daytona-Skip-Preview-Warning")
        }
        return req
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
