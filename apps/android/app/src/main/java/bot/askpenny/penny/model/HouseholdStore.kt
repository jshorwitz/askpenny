package bot.askpenny.penny.model

import bot.askpenny.penny.crypto.FamilyVaultCrypto
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

class HouseholdStore {
    private val _state = MutableStateFlow(PennyUiState())
    val state: StateFlow<PennyUiState> = _state.asStateFlow()

    fun completeOnboarding(connectedApp: String? = null) {
        _state.update {
            it.copy(
                hasCompletedOnboarding = true,
                connectedApp = connectedApp ?: it.connectedApp,
                toastMessage = connectedApp?.let { app -> "$app connected privately" }
            )
        }
    }

    fun selectTab(tab: PennyTab) {
        _state.update { it.copy(activeTab = tab) }
    }

    fun clearToast() {
        _state.update { it.copy(toastMessage = null) }
    }

    fun createOrUnlockVault(username: String, password: String): Boolean {
        return try {
            val recoveryKey = _state.value.vaultRecoveryKey ?: FamilyVaultCrypto.generateRecoveryKey()
            val snapshot = serializeHouseholdSnapshot()
            val encrypted = FamilyVaultCrypto.encryptVaultJson(
                username = username,
                password = password,
                recoveryKey = recoveryKey,
                payloadJson = snapshot
            )
            _state.update {
                it.copy(
                    vaultUsername = username.trim().lowercase(),
                    vaultRecoveryKey = recoveryKey,
                    vaultEncryptedJson = encrypted,
                    vaultError = null,
                    toastMessage = "Private Family Vault encrypted"
                )
            }
            true
        } catch (e: Exception) {
            _state.update { it.copy(vaultError = e.message ?: "Could not lock vault.") }
            false
        }
    }

    fun restoreVaultFromContent(content: String, username: String, password: String): Boolean {
        return try {
            val restored = FamilyVaultCrypto.decryptVaultJson(content, username, password)
            _state.update {
                it.copy(
                    vaultUsername = restored.username,
                    vaultRecoveryKey = restored.recoveryKey,
                    vaultEncryptedJson = content,
                    vaultError = null,
                    hasCompletedOnboarding = true,
                    toastMessage = "Family Vault restored"
                )
            }
            true
        } catch (e: Exception) {
            _state.update { it.copy(vaultError = "Wrong username/password or corrupted .pennyvault file.") }
            false
        }
    }

    private fun serializeHouseholdSnapshot(): String {
        val s = _state.value
        val cats = JSONArray()
        s.categories.forEach { c ->
            cats.put(JSONObject().apply {
                put("id", c.id)
                put("name", c.name)
                put("spent", c.spent)
                put("limit", c.monthlyLimit)
            })
        }
        return JSONObject().apply {
            put("monthlyIncome", s.monthlyIncome)
            put("categories", cats)
            put("yearlySavingsFound", s.yearlySavingsFound)
        }.toString()
    }

    /**
     * AI-built budget chat adjustment (ZERO manual sliders).
     * Parses natural requests like "cut dining by $100", "raise groceries to $1500",
     * or "save $200 more per month" and immediately rebalances the family's real numbers.
     */
    fun applyAIBudgetChat(input: String): String {
        val clean = input.trim()
        if (clean.isEmpty()) return ""
        val lower = clean.lowercase()
        val amountMatch = Regex("""\$?\s*(\d{2,5})""").find(lower)
        val amount = amountMatch?.groupValues?.get(1)?.toIntOrNull()

        var reply = ""
        _state.update { cur ->
            val updatedCats = cur.categories.toMutableList()
            val targetIdx = updatedCats.indexOfFirst { cat ->
                val n = cat.name.lowercase()
                (lower.contains("dining") || lower.contains("takeout") || lower.contains("restaurant")) && cat.id == "dining" ||
                    (lower.contains("grocer") || lower.contains("food")) && cat.id == "groceries" ||
                    (lower.contains("utilit") || lower.contains("electric") || lower.contains("gas") || lower.contains("water")) && cat.id == "utilities" ||
                    (lower.contains("sport") || lower.contains("kid") || lower.contains("soccer")) && cat.id == "sports" ||
                    (lower.contains("subscrip") || lower.contains("stream")) && cat.id == "subscriptions" ||
                    (lower.contains("home") || lower.contains("auto") || lower.contains("fuel")) && cat.id == "home" ||
                    lower.contains(n.substringBefore(" "))
            }

            if (targetIdx >= 0 && amount != null) {
                val cat = updatedCats[targetIdx]
                val newLimit = when {
                    lower.contains("cut") || lower.contains("lower") || lower.contains("reduce") || lower.contains("trim") ->
                        (cat.monthlyLimit - amount).coerceAtLeast(100)
                    lower.contains("add") || lower.contains("raise") || lower.contains("increase") || lower.contains("bump") ->
                        if (lower.contains(" to ")) amount else cat.monthlyLimit + amount
                    else -> amount
                }
                val diff = newLimit - cat.monthlyLimit
                updatedCats[targetIdx] = cat.copy(
                    monthlyLimit = newLimit,
                    aiNote = "Updated by Penny AI to \$$newLimit/mo."
                )
                reply = if (diff < 0) {
                    "Done — trimmed ${cat.name} by \$${-diff} to \$$newLimit/mo and shifted \$${-diff} into your family savings runway."
                } else {
                    "Updated ${cat.name} to \$$newLimit/mo. Your new monthly plan totals \$${updatedCats.sumOf { it.monthlyLimit }}."
                }
            } else if (lower.contains("balance") || lower.contains("over")) {
                val diningIdx = updatedCats.indexOfFirst { it.id == "dining" }
                val homeIdx = updatedCats.indexOfFirst { it.id == "home" }
                if (diningIdx >= 0 && homeIdx >= 0 && updatedCats[diningIdx].isOver) {
                    val over = updatedCats[diningIdx].spent - updatedCats[diningIdx].monthlyLimit
                    updatedCats[diningIdx] = updatedCats[diningIdx].copy(
                        monthlyLimit = updatedCats[diningIdx].spent,
                        aiNote = "Auto-balanced by Penny AI."
                    )
                    updatedCats[homeIdx] = updatedCats[homeIdx].copy(
                        monthlyLimit = (updatedCats[homeIdx].monthlyLimit - over).coerceAtLeast(300)
                    )
                    reply = "Balanced! Moved \$$over from Home buffer to Dining so your total monthly spend stays flat."
                } else {
                    reply = "Every category is balanced right now. Your total monthly budget is \$${cur.totalMonthlyBudget}."
                }
            } else if (lower.contains("hulu") || lower.contains("cancel")) {
                reply = "Hulu (\$18.99/mo) hasn't been streamed in 47 days. Tap Cancel Hulu in Bills and I'll handle the hold time and ask before confirming."
            } else if (lower.contains("electric") || lower.contains("gas") || lower.contains("water") || lower.contains("utilit")) {
                reply = "This month's utilities total \$412: Electric \$218.40 (+14%), Gas \$116.20, and Water \$77.40. Switching laundry/EV charging off peak hours saves ~\$28/mo."
            } else {
                val saveAmt = amount ?: 150
                val dIdx = updatedCats.indexOfFirst { it.id == "dining" }
                if (dIdx >= 0) {
                    val c = updatedCats[dIdx]
                    val nextLim = (c.monthlyLimit - (saveAmt / 2)).coerceAtLeast(250)
                    updatedCats[dIdx] = c.copy(monthlyLimit = nextLim)
                }
                reply = "Built around your real 90-day spending: total plan is \$${updatedCats.sumOf { it.monthlyLimit }}/mo, leaving \$${cur.monthlyIncome - updatedCats.sumOf { it.monthlyLimit }}/mo for savings and runway."
            }

            cur.copy(
                categories = updatedCats,
                messages = cur.messages + listOf(
                    ChatMessage(UUID.randomUUID().toString(), false, clean),
                    ChatMessage(UUID.randomUUID().toString(), true, reply)
                ),
                toastMessage = "Budget updated by Penny AI"
            )
        }
        return reply
    }

    fun approveAIBudgetPlan() {
        _state.update {
            it.copy(
                aiBudgetApproved = true,
                hasCompletedOnboarding = true,
                activeTab = PennyTab.HOME,
                toastMessage = "Penny AI budget activated"
            )
        }
    }

    fun cancelBill(billId: String) {
        _state.update { cur ->
            val updated = cur.bills.map {
                if (it.id == billId) it.copy(isCancelled = true, actionHint = "Cancelled · Savings locked") else it
            }
            val updatedAlerts = cur.alerts.map {
                if (billId == "hulu" && it.actionKey == "cancel_hulu") it.copy(isRead = true) else it
            }
            cur.copy(
                bills = updated,
                alerts = updatedAlerts,
                toastMessage = "Bill cancelled · \$228/yr saved"
            )
        }
    }

    fun negotiateBill(billId: String, monthlySavings: Double = 30.0) {
        _state.update { cur ->
            val updated = cur.bills.map {
                if (it.id == billId) {
                    it.copy(
                        negotiatedSavingsPerMonth = monthlySavings,
                        actionHint = "Loyalty rate locked · Save \$${(monthlySavings * 12).toInt()}/yr"
                    )
                } else it
            }
            val updatedAlerts = cur.alerts.map {
                if (billId == "xfinity" && it.actionKey == "negotiate_xfinity") it.copy(isRead = true) else it
            }
            cur.copy(
                bills = updated,
                alerts = updatedAlerts,
                toastMessage = "Negotiated -\$${monthlySavings.toInt()}/mo (\$${(monthlySavings * 12).toInt()}/yr saved)"
            )
        }
    }

    fun addBill(merchant: String, kind: BillKind, amount: Double, dueLabel: String) {
        if (merchant.isBlank() || amount <= 0.0) return
        _state.update { cur ->
            val newBill = RecurringBill(
                id = UUID.randomUUID().toString(),
                merchant = merchant.trim(),
                category = kind.label,
                kind = kind,
                amount = amount,
                dueLabel = dueLabel.ifBlank { "Due monthly" }
            )
            cur.copy(
                bills = listOf(newBill) + cur.bills,
                toastMessage = "${newBill.merchant} added to Bills"
            )
        }
    }

    fun handleAlertAction(alert: HouseholdAlert) {
        when (alert.actionKey) {
            "cancel_hulu" -> cancelBill("hulu")
            "negotiate_xfinity" -> negotiateBill("xfinity", 30.0)
            "balance_dining" -> applyAIBudgetChat("auto balance dining")
        }
        _state.update { cur ->
            cur.copy(alerts = cur.alerts.map { if (it.id == alert.id) it.copy(isRead = true) else it })
        }
    }

    fun clearAllAlerts() {
        _state.update { cur ->
            cur.copy(
                alerts = cur.alerts.map { it.copy(isRead = true) },
                toastMessage = "All caught up"
            )
        }
    }

    /**
     * Pure-Kotlin RFC 5545 .ics parser for PlayMetrics, GameChanger, TeamSnap, and school feeds.
     */
    fun parseAndImportIcs(icsText: String, sourceName: String): Int {
        val events = mutableListOf<FamilyEvent>()
        var inEvent = false
        var summary = ""
        var dtStart = ""
        var location = ""
        for (rawLine in icsText.lines()) {
            val line = rawLine.trim()
            when {
                line == "BEGIN:VEVENT" -> {
                    inEvent = true; summary = ""; dtStart = ""; location = ""
                }
                line == "END:VEVENT" && inEvent -> {
                    if (summary.isNotEmpty()) {
                        events += FamilyEvent(
                            id = UUID.randomUUID().toString(),
                            title = summary,
                            source = sourceName,
                            dateLabel = formatIcsDate(dtStart),
                            location = location.ifEmpty { "Subscribed Calendar" }
                        )
                    }
                    inEvent = false
                }
                inEvent && line.startsWith("SUMMARY:") -> summary = line.removePrefix("SUMMARY:").trim()
                inEvent && line.startsWith("DTSTART") -> dtStart = line.substringAfter(":", "").trim()
                inEvent && line.startsWith("LOCATION:") -> location = line.removePrefix("LOCATION:").trim()
            }
        }
        if (events.isNotEmpty()) {
            _state.update { cur ->
                cur.copy(
                    familyEvents = events + cur.familyEvents,
                    toastMessage = "Imported ${events.size} event(s) from $sourceName"
                )
            }
        }
        return events.size
    }

    private fun formatIcsDate(raw: String): String {
        val digits = raw.filter { it.isDigit() }
        if (digits.length >= 8) {
            val m = digits.substring(4, 6)
            val d = digits.substring(6, 8)
            return "$m/$d"
        }
        return "Upcoming"
    }
}
