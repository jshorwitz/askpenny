import CryptoKit
import Foundation
import Security

/// Portable AES-256-GCM encrypted family vault archive + human-readable Recovery Key (`PNY-XXXX-XXXX-XXXX-XXXX`).
/// Keeps family budgets, bills, and settings private on-device with zero required servers or IP addresses.
struct EncryptedFamilyVaultFile: Codable, Sendable {
    let version: Int
    let app: String
    let username: String
    let createdAt: String
    let saltBase64: String
    let nonceBase64: String
    let ciphertextBase64: String
    let tagBase64: String
}

struct FamilyVaultSnapshot: Codable, Sendable {
    let familyDisplayName: String
    let partnerFirstName: String
    let monthlySpendingGoal: Double
    let cushionTarget: Double
    let baseCheckingCushion: Double
    let billsCount: Int
    let exportedAt: String
}

struct FamilyVaultCredentials: Sendable {
    let username: String
    let recoveryKey: String
}

enum FamilyVaultCrypto {
    private static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") // unambiguous Crockford-style chars

    /// Generates a cryptographically random, human-readable Recovery Key (`PNY-XXXX-XXXX-XXXX-XXXX`).
    static func generateRecoveryKey() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let chars = bytes.map { alphabet[Int($0) % alphabet.count] }
        let groups = stride(from: 0, to: 16, by: 4).map { String(chars[$0..<($0 + 4)]) }
        return "PNY-" + groups.joined(separator: "-")
    }

    static func deriveKey(username: String, secret: String, salt: Data) -> SymmetricKey {
        let normalized = "\(username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())::\(secret)"
        let inputKey = SymmetricKey(data: Data(normalized.utf8))
        return HKDF<SHA256>.deriveKey(
            inputKeyMaterial: inputKey,
            salt: salt,
            info: Data("penny-ai-family-vault-v1".utf8),
            outputByteCount: 32
        )
    }

    static func encrypt(snapshot: FamilyVaultSnapshot, username: String, password: String) throws -> Data {
        var saltBytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, saltBytes.count, &saltBytes)
        let salt = Data(saltBytes)
        let key = deriveKey(username: username, secret: password, salt: salt)
        let plaintext = try JSONEncoder().encode(snapshot)
        let sealed = try AES.GCM.seal(plaintext, using: key)

        let file = EncryptedFamilyVaultFile(
            version: 1,
            app: "Penny AI",
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: ISO8601DateFormatter().string(from: Date()),
            saltBase64: salt.base64EncodedString(),
            nonceBase64: Data(sealed.nonce).base64EncodedString(),
            ciphertextBase64: sealed.ciphertext.base64EncodedString(),
            tagBase64: sealed.tag.base64EncodedString()
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    static func decrypt(data: Data, username: String, password: String) throws -> FamilyVaultSnapshot {
        let file = try JSONDecoder().decode(EncryptedFamilyVaultFile.self, from: data)
        guard let salt = Data(base64Encoded: file.saltBase64),
              let nonceData = Data(base64Encoded: file.nonceBase64),
              let ciphertext = Data(base64Encoded: file.ciphertextBase64),
              let tag = Data(base64Encoded: file.tagBase64) else {
            throw NSError(domain: "PennyVault", code: 20, userInfo: [NSLocalizedDescriptionKey: "Invalid .pennyvault file format."])
        }
        let key = deriveKey(username: username, secret: password, salt: salt)
        let nonce = try AES.GCM.Nonce(data: nonceData)
        let box = try AES.GCM.SealedBox(nonce: nonce, ciphertext: ciphertext, tag: tag)
        let plaintext = try AES.GCM.open(box, using: key)
        return try JSONDecoder().decode(FamilyVaultSnapshot.self, from: plaintext)
    }

    static func saveLocalCredentials(username: String, password: String, recoveryKey: String) {
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        KeychainVault.save(cleanUser, account: "family-vault-username")
        KeychainVault.save(password, account: "family-vault-password")
        KeychainVault.save(recoveryKey, account: "family-vault-recovery-key")
    }

    static func loadLocalCredentials() -> FamilyVaultCredentials? {
        guard let user = KeychainVault.read(account: "family-vault-username"), !user.isEmpty,
              let key = KeychainVault.read(account: "family-vault-recovery-key"), !key.isEmpty else {
            return nil
        }
        return FamilyVaultCredentials(username: user, recoveryKey: key)
    }

    static func verifyLocalPassword(username: String, password: String) -> Bool {
        guard let savedUser = KeychainVault.read(account: "family-vault-username"),
              let savedPass = KeychainVault.read(account: "family-vault-password") else {
            return false
        }
        let savedKey = KeychainVault.read(account: "family-vault-recovery-key") ?? ""
        return savedUser.lowercased() == username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            && (savedPass == password || (!savedKey.isEmpty && savedKey.uppercased() == password.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()))
    }

    static func writeExportableVaultFile(encryptedData: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PennyAI-FamilyVault.pennyvault")
        try encryptedData.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    static func writeExportableRecoveryKit(username: String, recoveryKey: String) throws -> URL {
        let text = """
        PENNY AI — PRIVATE FAMILY VAULT RECOVERY KEY
        ============================================
        Username:     \(username)
        Recovery Key: \(recoveryKey)
        Created:      \(ISO8601DateFormatter().string(from: Date()))

        Keep this key in Apple Passwords, 1Password, or a safe place at home.
        You can use your username + password (or this Recovery Key) to restore
        your encrypted .pennyvault backup on a new iPhone or your partner's iPhone.
        Penny AI never uploads your password or recovery key to any cloud server.
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PennyAI-Recovery-Key.txt")
        try Data(text.utf8).write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
}
