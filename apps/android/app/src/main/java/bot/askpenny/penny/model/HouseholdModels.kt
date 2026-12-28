package bot.askpenny.penny.model

enum class PennyTab(val label: String) {
    HOME("Home"),
    BUDGET("Budget"),
    PENNY("Penny"),
    BILLS("Bills"),
    FAMILY("Family")
}

enum class BillKind(val label: String) {
    UTILITY("Utility"),
    SUBSCRIPTION("Subscription"),
    INTERNET("Internet"),
    SPORTS("Kids Sports")
}

data class BudgetCategory(
    val id: String,
    val name: String,
    val spent: Int,
    val monthlyLimit: Int,
    val trailingAverage: Int,
    val aiNote: String
) {
    val remaining: Int get() = monthlyLimit - spent
    val progress: Float get() = if (monthlyLimit <= 0) 0f else (spent.toFloat() / monthlyLimit.toFloat()).coerceIn(0f, 1.2f)
    val isOver: Boolean get() = spent > monthlyLimit
}

data class RecurringBill(
    val id: String,
    val merchant: String,
    val category: String,
    val kind: BillKind,
    val amount: Double,
    val dueLabel: String,
    val actionHint: String? = null,
    val isCancelled: Boolean = false,
    val negotiatedSavingsPerMonth: Double = 0.0
)

data class HouseholdAlert(
    val id: String,
    val title: String,
    val detail: String,
    val actionLabel: String,
    val actionKey: String,
    val isRead: Boolean = false
)

data class FamilyEvent(
    val id: String,
    val title: String,
    val source: String,
    val dateLabel: String,
    val location: String
)

data class ChatMessage(
    val id: String,
    val fromPenny: Boolean,
    val text: String
)

data class PennyUiState(
    val hasCompletedOnboarding: Boolean = false,
    val activeTab: PennyTab = PennyTab.HOME,
    val connectedApp: String? = null,
    val vaultUsername: String? = null,
    val vaultRecoveryKey: String? = null,
    val vaultEncryptedJson: String? = null,
    val vaultError: String? = null,
    val monthlyIncome: Int = 11800,
    val categories: List<BudgetCategory> = defaultCategories(),
    val bills: List<RecurringBill> = defaultBills(),
    val alerts: List<HouseholdAlert> = defaultAlerts(),
    val familyEvents: List<FamilyEvent> = defaultFamilyEvents(),
    val messages: List<ChatMessage> = defaultMessages(),
    val aiBudgetApproved: Boolean = false,
    val yearlySavingsFound: Int = 588,
    val toastMessage: String? = null
) {
    val totalMonthlyBudget: Int get() = categories.sumOf { it.monthlyLimit }
    val totalSpentThisMonth: Int get() = categories.sumOf { it.spent }
    val safeToSpendLeft: Int get() = (totalMonthlyBudget - totalSpentThisMonth).coerceAtLeast(0)
    val unreadAlertCount: Int get() = alerts.count { !it.isRead }
    val activeBillsTotal: Double get() = bills.filter { !it.isCancelled }.sumOf { it.amount - it.negotiatedSavingsPerMonth }
}

fun defaultCategories(): List<BudgetCategory> = listOf(
    BudgetCategory(
        id = "groceries",
        name = "Groceries",
        spent = 910,
        monthlyLimit = 1350,
        trailingAverage = 1380,
        aiNote = "Right on track for your 90-day grocery rhythm."
    ),
    BudgetCategory(
        id = "utilities",
        name = "Utilities (Electric, Gas & Water)",
        spent = 412,
        monthlyLimit = 460,
        trailingAverage = 435,
        aiNote = "Electricity rose 14% this cycle — Penny flagged peak-hour rates."
    ),
    BudgetCategory(
        id = "dining",
        name = "Dining & Takeout",
        spent = 640,
        monthlyLimit = 550,
        trailingAverage = 620,
        aiNote = "Over by \$90. Say 'cut dining by \$100' and Penny rebalances automatically."
    ),
    BudgetCategory(
        id = "sports",
        name = "Kids Sports & Activities",
        spent = 340,
        monthlyLimit = 420,
        trailingAverage = 390,
        aiNote = "Spring soccer registration due next Tuesday."
    ),
    BudgetCategory(
        id = "subscriptions",
        name = "Subscriptions & Streaming",
        spent = 118,
        monthlyLimit = 140,
        trailingAverage = 165,
        aiNote = "Unused Hulu bundle spotted (\$18.99/mo)."
    ),
    BudgetCategory(
        id = "home",
        name = "Home, Fuel & Auto",
        spent = 520,
        monthlyLimit = 780,
        trailingAverage = 740,
        aiNote = "Healthy \$260 buffer left this month."
    )
)

fun defaultBills(): List<RecurringBill> = listOf(
    RecurringBill(
        id = "electric",
        merchant = "City Electric & Power",
        category = "Electricity Utility",
        kind = BillKind.UTILITY,
        amount = 218.40,
        dueLabel = "Due in 4 days",
        actionHint = "+14% vs last month"
    ),
    RecurringBill(
        id = "gas",
        merchant = "Metro Natural Gas",
        category = "Gas Utility",
        kind = BillKind.UTILITY,
        amount = 116.20,
        dueLabel = "Due in 9 days"
    ),
    RecurringBill(
        id = "water",
        merchant = "Municipal Water District",
        category = "Water Utility",
        kind = BillKind.UTILITY,
        amount = 77.40,
        dueLabel = "Due in 12 days"
    ),
    RecurringBill(
        id = "hulu",
        merchant = "Hulu (No Ads)",
        category = "Streaming",
        kind = BillKind.SUBSCRIPTION,
        amount = 18.99,
        dueLabel = "Renews in 3 days",
        actionHint = "Unused 47 days · Save \$228/yr"
    ),
    RecurringBill(
        id = "xfinity",
        merchant = "Xfinity Home Internet",
        category = "Broadband",
        kind = BillKind.INTERNET,
        amount = 109.00,
        dueLabel = "Renews in 8 days",
        actionHint = "Promo expired · Negotiate -\$30/mo"
    ),
    RecurringBill(
        id = "playmetrics",
        merchant = "PlayMetrics Club Dues",
        category = "Youth Soccer",
        kind = BillKind.SPORTS,
        amount = 185.00,
        dueLabel = "Due next Tuesday"
    )
)

fun defaultAlerts(): List<HouseholdAlert> = listOf(
    HouseholdAlert(
        id = "alert-hulu",
        title = "Unused Hulu charge in 3 days",
        detail = "No streams detected in 47 days. Cancel to save \$228/yr.",
        actionLabel = "Cancel Hulu",
        actionKey = "cancel_hulu"
    ),
    HouseholdAlert(
        id = "alert-dining",
        title = "Dining is \$90 over plan",
        detail = "Penny can move \$90 from Home buffer so your total stays flat.",
        actionLabel = "Auto-Balance",
        actionKey = "balance_dining"
    ),
    HouseholdAlert(
        id = "alert-xfinity",
        title = "Xfinity rate jumped \$30/mo",
        detail = "Approve Penny to negotiate back to your \$79/mo loyalty rate.",
        actionLabel = "Negotiate",
        actionKey = "negotiate_xfinity"
    )
)

fun defaultFamilyEvents(): List<FamilyEvent> = listOf(
    FamilyEvent("ev-1", "U10 Soccer Practice", "PlayMetrics", "Thu · 5:30 PM", "North Meadow Field 3"),
    FamilyEvent("ev-2", "Little League Saturday Game", "GameChanger", "Sat · 9:00 AM", "Oak Park Diamond B"),
    FamilyEvent("ev-3", "School Spirit Day & Early Dismissal", "School Calendar", "Fri · 1:15 PM", "Main Campus")
)

fun defaultMessages(): List<ChatMessage> = listOf(
    ChatMessage(
        id = "m-1",
        fromPenny = true,
        text = "Hi! I analyzed your last 90 days of bills and spending. You have \$760 safe to spend this month, and I found \$588/yr in quick savings on Hulu and Xfinity. Ask me anything or tell me how you want your budget adjusted."
    )
)
