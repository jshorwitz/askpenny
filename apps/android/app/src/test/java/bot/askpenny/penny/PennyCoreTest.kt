package bot.askpenny.penny

import bot.askpenny.penny.crypto.FamilyVaultCrypto
import bot.askpenny.penny.model.BillKind
import bot.askpenny.penny.model.HouseholdStore
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PennyCoreTest {

    @Test
    fun recoveryKeyFollowsCrockfordFormat() {
        val key = FamilyVaultCrypto.generateRecoveryKey()
        assertTrue("Key format mismatch: $key", Regex("""^PNY-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$""").matches(key))
    }

    @Test
    fun familyVaultAesGcmRoundTripAndWrongPasswordRejection() {
        val recovery = FamilyVaultCrypto.generateRecoveryKey()
        val payload = """{"monthlyIncome":11800,"utilities":412}"""
        val encrypted = FamilyVaultCrypto.encryptVaultJson("parent@family.org", "superSecret99", recovery, payload)
        assertTrue(encrypted.contains("AES-256-GCM"))
        assertFalse(encrypted.contains("11800"))

        val decrypted = FamilyVaultCrypto.decryptVaultJson(encrypted, "parent@family.org", "superSecret99")
        assertEquals(recovery, decrypted.recoveryKey)
        assertEquals(payload, decrypted.payloadJson)

        var failedWithWrongPass = false
        try {
            FamilyVaultCrypto.decryptVaultJson(encrypted, "parent@family.org", "wrongPass123")
        } catch (_: Exception) {
            failedWithWrongPass = true
        }
        assertTrue("Wrong password must fail AES-GCM authentication", failedWithWrongPass)
    }

    @Test
    fun aiBudgetChatAdjustsBudgetWithoutSliders() {
        val store = HouseholdStore()
        val beforeDining = store.state.value.categories.first { it.id == "dining" }.monthlyLimit
        val reply = store.applyAIBudgetChat("Cut dining by \$100")
        val afterDining = store.state.value.categories.first { it.id == "dining" }.monthlyLimit
        assertEquals(beforeDining - 100, afterDining)
        assertTrue(reply.contains("trimmed"))
    }

    @Test
    fun billCancellationAndUtilityAdditionUpdateTotals() {
        val store = HouseholdStore()
        val initialCount = store.state.value.bills.size
        store.addBill("Solar Storage Plan", BillKind.UTILITY, 65.0, "Due 15th")
        assertEquals(initialCount + 1, store.state.value.bills.size)

        store.cancelBill("hulu")
        assertTrue(store.state.value.bills.first { it.id == "hulu" }.isCancelled)
    }

    @Test
    fun icsParserImportsKidsSportsEvents() {
        val store = HouseholdStore()
        val ics = """
            BEGIN:VCALENDAR
            BEGIN:VEVENT
            SUMMARY:PlayMetrics Cup Final
            DTSTART:20261231T160000Z
            LOCATION:Valley Field 2
            END:VEVENT
            END:VCALENDAR
        """.trimIndent()
        val added = store.parseAndImportIcs(ics, "PlayMetrics")
        assertEquals(1, added)
        assertEquals("PlayMetrics Cup Final", store.state.value.familyEvents.first().title)
        assertNotNull(store.state.value.toastMessage)
    }
}
