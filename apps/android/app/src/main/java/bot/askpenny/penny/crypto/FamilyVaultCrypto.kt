package bot.askpenny.penny.crypto

import org.json.JSONObject
import java.security.SecureRandom
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

/**
 * Consumer-friendly Private Family Vault cryptography.
 * Encrypts household budgets, utility bills, and settings locally using AES-256-GCM
 * with keys derived via PBKDF2-HMAC-SHA256 from the family's username, password,
 * and Crockford Base32 recovery key (PNY-XXXX-XXXX-XXXX-XXXX).
 */
object FamilyVaultCrypto {
    private const val PBKDF2_ALGO = "PBKDF2WithHmacSHA256"
    private const val PBKDF2_ITERATIONS = 100_000
    private const val KEY_LENGTH_BITS = 256
    private const val GCM_TAG_BITS = 128
    private const val IV_LEN_BYTES = 12
    private const val SALT_LEN_BYTES = 16
    private const val CROCKFORD = "ABCDEFGHJKMNPQRSTVWXYZ23456789"
    private val secureRandom = SecureRandom()

    fun generateRecoveryKey(): String {
        val groups = (0 until 4).map {
            buildString {
                repeat(4) {
                    append(CROCKFORD[secureRandom.nextInt(CROCKFORD.length)])
                }
            }
        }
        return "PNY-${groups.joinToString("-")}"
    }

    private fun deriveKey(username: String, password: String, salt: ByteArray): SecretKeySpec {
        val normalized = "${username.trim().lowercase()}:$password"
        val spec = PBEKeySpec(normalized.toCharArray(), salt, PBKDF2_ITERATIONS, KEY_LENGTH_BITS)
        val factory = SecretKeyFactory.getInstance(PBKDF2_ALGO)
        val raw = factory.generateSecret(spec).encoded
        return SecretKeySpec(raw, "AES")
    }

    fun encryptVaultJson(
        username: String,
        password: String,
        recoveryKey: String,
        payloadJson: String
    ): String {
        require(username.trim().isNotEmpty()) { "Enter a username or email for your vault." }
        require(password.length >= 6) { "Vault password must be at least 6 characters." }

        val salt = ByteArray(SALT_LEN_BYTES).also { secureRandom.nextBytes(it) }
        val iv = ByteArray(IV_LEN_BYTES).also { secureRandom.nextBytes(it) }
        val key = deriveKey(username, password, salt)

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key, GCMParameterSpec(GCM_TAG_BITS, iv))
        val plaintext = JSONObject().apply {
            put("recoveryKey", recoveryKey)
            put("payload", payloadJson)
        }.toString().toByteArray(Charsets.UTF_8)
        val ciphertext = cipher.doFinal(plaintext)

        val b64 = Base64.getEncoder()
        return JSONObject().apply {
            put("format", "penny-family-vault")
            put("version", 1)
            put("kdf", "PBKDF2-HMAC-SHA256")
            put("iterations", PBKDF2_ITERATIONS)
            put("cipher", "AES-256-GCM")
            put("username", username.trim().lowercase())
            put("salt", b64.encodeToString(salt))
            put("iv", b64.encodeToString(iv))
            put("ciphertext", b64.encodeToString(ciphertext))
        }.toString(2)
    }

    data class DecryptedVault(
        val username: String,
        val recoveryKey: String,
        val payloadJson: String
    )

    fun decryptVaultJson(
        vaultFileContent: String,
        username: String,
        password: String
    ): DecryptedVault {
        val env = JSONObject(vaultFileContent)
        require(env.optString("format") == "penny-family-vault") {
            "This file is not a valid .pennyvault backup."
        }
        val b64 = Base64.getDecoder()
        val salt = b64.decode(env.getString("salt"))
        val iv = b64.decode(env.getString("iv"))
        val ciphertext = b64.decode(env.getString("ciphertext"))
        val effectiveUser = username.trim().ifEmpty { env.optString("username", "") }
        val key = deriveKey(effectiveUser, password, salt)

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(GCM_TAG_BITS, iv))
        val plaintext = String(cipher.doFinal(ciphertext), Charsets.UTF_8)
        val inner = JSONObject(plaintext)
        return DecryptedVault(
            username = effectiveUser,
            recoveryKey = inner.getString("recoveryKey"),
            payloadJson = inner.getString("payload")
        )
    }

    fun buildRecoveryKitText(username: String, recoveryKey: String): String = """
        PENNY AI - PRIVATE FAMILY VAULT RECOVERY KIT
        =============================================
        Keep this file somewhere safe (password manager, printed folder, or encrypted cloud drive).
        Penny AI never stores your password or recovery key on external servers.

        Vault Username: ${username.trim().lowercase()}
        Recovery Key:   $recoveryKey
        Encryption:     AES-256-GCM + PBKDF2-HMAC-SHA256

        How to restore:
        1. Open Penny AI -> Other Apps & Vault -> Restore from Saved .pennyvault File.
        2. Select your .pennyvault backup and enter your Vault Username and Password.
    """.trimIndent()
}
