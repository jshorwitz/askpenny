import AuthenticationServices
import Foundation
import Observation
import SwiftUI
import UserNotifications

enum PennyTab: String, CaseIterable, Identifiable {
    case home, budget, penny, bills, family
    var id: String { rawValue }
}

struct HouseholdTransaction: Identifiable, Hashable {
    let id: String
    let merchant: String
    let subtitle: String
    let amount: Double
    let logoAsset: String
    var reviewed: Bool
}

struct BudgetCategory: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let color: Color
    let tint: Color
    var spent: Double
    var cap: Double
}

struct RecurringBill: Identifiable {
    let id: String
    let merchant: String
    let accountLabel: String
    let dueLabel: String
    var amount: Double
    var originalAmount: Double?
    let logo: BrandLogoView.Kind
    let isAmex: Bool
    var isUtility: Bool = false
    var utilityCategory: String? = nil
    var isPaid: Bool
    var isFlagged: Bool
    var isCanceled: Bool = false
    var statusNote: String?
}

struct PennyExchange: Identifiable {
    let id = UUID()
    let userText: String
    let replyTitle: String
    let replyDetail: String
}

struct HouseholdAlert: Identifiable {
    enum Severity {
        case urgent, attention, win

        var fg: Color {
            switch self {
            case .urgent: PennyPalette.coralRed
            case .attention: PennyPalette.amberAccent
            case .win: PennyPalette.spruce
            }
        }

        var bg: Color {
            switch self {
            case .urgent: Color(red: 0.996, green: 0.949, blue: 0.949)
            case .attention: PennyPalette.amberBg
            case .win: PennyPalette.spruceTint
            }
        }
    }

    enum Kind {
        case overBudget(categoryId: String)
        case utilityDue
        case subscriptionLeak
        case negotiateSavings
        case returnDeadline
    }

    let id: String
    let title: String
    let detail: String
    let badge: String
    let symbol: String
    let actionLabel: String
    let severity: Severity
    let kind: Kind
}

@Observable
@MainActor
final class HouseholdStore {
    var hasCompletedOnboarding = false
    var activeTab: PennyTab = .home

    // Clean-room household identity (populated dynamically when connected to Private Vault)
    var familyDisplayName: String = "Family Household"
    var partnerInitials: [String] = ["A", "J"]
    var partnerFirstName: String = "Partner"

    // Live connector state (Quicken Simplifi / Monarch MCP + Private Household Vault)
    var connectedProvider: FinancialProvider? = nil
    var quickenProbeStatus: String = "OAuth 2.1 ready"
    var isConnectingOAuth = false
    var oauthErrorMessage: String?

    var vaultConnected = false
    var vaultBaseURL: String? = nil
    var isSyncingVault = false
    var vaultErrorMessage: String? = nil
    var lastVaultSyncNote: String? = nil

    // Consumer on-device Family Vault (username + password + downloadable recovery key)
    var localVaultUsername: String? = nil
    var localVaultRecoveryKey: String? = nil
    var localVaultFileURL: URL? = nil
    var localRecoveryKitURL: URL? = nil

    // Calendar / Kids Sports (EventKit + .ics)
    var appleCalendarConnected = false
    var detectedSportsSources: Set<SportsSource> = [.playMetrics, .gameChanger]
    var calendarEvents: [FamilyCalendarEvent]
    var calendarStatusNote: String?

    // Household financial state
    var budgetPeriodIsQuarterly = false
    var monthOffset = 0 // -1=Nov, 0=Dec, +1=Jan
    var billsFilter: BillsFilter = .all

    enum BillsFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case utilities = "Utilities"
        case amex = "Amex ···4018"
        case watchlist = "Watchlist"
        var id: String { rawValue }
    }

    var baseCheckingCushion: Double = 38450.0
    var cushionTarget: Double = 40000.0
    var monthlySpendingGoal: Double = 8500.0
    var mondayPulseEnabled = true
    var overBudgetAlertsEnabled = true
    var dismissedAlertIDs: Set<String> = []
    var xfinityNegotiated = false
    var huluBlocked = true
    var huluCanceled = false
    var reiReminderSet = false
    var utilityReminderSet = false
    var toastMessage: String?

    var transactions: [HouseholdTransaction] = [
        HouseholdTransaction(id: "costco", merchant: "Costco Wholesale", subtitle: "Yesterday · Groceries", amount: 214.80, logoAsset: "costco", reviewed: false),
        HouseholdTransaction(id: "soccer", merchant: "Club Soccer · PlayMetrics", subtitle: "Kids Sports · Dec 15", amount: 145.00, logoAsset: "playmetrics", reviewed: false)
    ]

    var categories: [BudgetCategory] = [
        BudgetCategory(id: "home", name: "Home & Utilities", symbol: "house", color: PennyPalette.spruce, tint: PennyPalette.spruceTint, spent: 2950, cap: 3200),
        BudgetCategory(id: "groceries", name: "Groceries", symbol: "cart", color: PennyPalette.cobalt, tint: Color(red: 0.937, green: 0.965, blue: 1.0), spent: 1140, cap: 1500),
        BudgetCategory(id: "kids", name: "Kids & School", symbol: "backpack", color: Color(red: 0.051, green: 0.580, blue: 0.533), tint: Color(red: 0.941, green: 0.992, blue: 0.980), spent: 685, cap: 950),
        BudgetCategory(id: "dining", name: "Dining Out", symbol: "fork.knife", color: PennyPalette.coralRed, tint: Color(red: 0.996, green: 0.949, blue: 0.949), spent: 520, cap: 500),
        BudgetCategory(id: "cars", name: "Cars & Gas", symbol: "car", color: Color(red: 0.851, green: 0.467, blue: 0.024), tint: PennyPalette.amberBg, spent: 615, cap: 850),
        BudgetCategory(id: "subs", name: "Subscriptions", symbol: "repeat", color: Color(red: 0.486, green: 0.227, blue: 0.929), tint: Color(red: 0.961, green: 0.953, blue: 1.0), spent: 188, cap: 250),
        BudgetCategory(id: "fun", name: "Family Fun", symbol: "sun.max", color: Color(red: 0.020, green: 0.588, blue: 0.412), tint: Color(red: 0.925, green: 0.992, blue: 0.961), spent: 322, cap: 1250)
    ]

    var bills: [RecurringBill] = [
        RecurringBill(id: "xfinity", merchant: "Xfinity Fiber", accountLabel: "Checking ···8821", dueLabel: "Dec 2", amount: 85.00, originalAmount: nil, logo: .asset("xfinity"), isAmex: false, isUtility: true, utilityCategory: "internet", isPaid: true, isFlagged: false, statusNote: "Save ~$30/mo"),
        RecurringBill(id: "pge", merchant: "PGE Electric", accountLabel: "Checking ···8821", dueLabel: "Dec 18", amount: 184.00, originalAmount: nil, logo: .asset("pge"), isAmex: false, isUtility: true, utilityCategory: "electricity", isPaid: false, isFlagged: false, statusNote: "612 kWh · Electric"),
        RecurringBill(id: "gas", merchant: "Natural Gas", accountLabel: "Checking ···8821", dueLabel: "Dec 21", amount: 78.40, originalAmount: nil, logo: .utility("gas"), isAmex: false, isUtility: true, utilityCategory: "gas", isPaid: true, isFlagged: false, statusNote: "42 therms · Gas"),
        RecurringBill(id: "hulu", merchant: "Hulu (No Ads)", accountLabel: "Amex ···4018", dueLabel: "Dec 12", amount: 18.99, originalAmount: nil, logo: .asset("hulu"), isAmex: true, isUtility: false, isPaid: false, isFlagged: true, statusNote: "Unused 48d"),
        RecurringBill(id: "statefarm", merchant: "State Farm Auto", accountLabel: "Checking ···8821", dueLabel: "Dec 5", amount: 218.00, originalAmount: nil, logo: .asset("state-farm"), isAmex: false, isUtility: false, isPaid: true, isFlagged: false),
        RecurringBill(id: "icloud", merchant: "iCloud+ 2TB Family", accountLabel: "Apple Card ···1904", dueLabel: "Dec 10", amount: 9.99, originalAmount: nil, logo: .iCloud, isAmex: false, isUtility: false, isPaid: true, isFlagged: false),
        RecurringBill(id: "playmetrics", merchant: "Club Soccer · PlayMetrics", accountLabel: "Amex ···4018", dueLabel: "Dec 20", amount: 165.00, originalAmount: nil, logo: .asset("playmetrics"), isAmex: true, isUtility: false, isPaid: false, isFlagged: false),
        RecurringBill(id: "verizon", merchant: "Verizon Wireless", accountLabel: "Checking ···8821", dueLabel: "Dec 24", amount: 142.00, originalAmount: nil, logo: .asset("verizon"), isAmex: false, isUtility: true, utilityCategory: "internet", isPaid: false, isFlagged: false)
    ]

    var customExchanges: [PennyExchange] = []

    let mcpClient = QuickenMCPClient()
    let vaultClient = HouseholdVaultClient()
    let calendarService = CalendarSyncService()
    let voiceService = LocalVoiceService()

    init() {
        let now = Date()
        let cal = Calendar.current
        func demoDate(daysAhead: Int, hour: Int, minute: Int) -> Date {
            let base = cal.date(byAdding: .day, value: daysAhead, to: now) ?? now
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: base) ?? base
        }
        self.calendarEvents = [
            FamilyCalendarEvent(
                id: "demo-soccer",
                title: "Youth Soccer · Practice",
                startDate: demoDate(daysAhead: 1, hour: 9, minute: 30),
                location: "North Field",
                source: .playMetrics,
                isDeadline: false
            ),
            FamilyCalendarEvent(
                id: "demo-hoops",
                title: "Winter Hoops Scrimmage",
                startDate: demoDate(daysAhead: 2, hour: 13, minute: 15),
                location: "East Gym",
                source: .gameChanger,
                isDeadline: false
            ),
            FamilyCalendarEvent(
                id: "demo-rei",
                title: "REI Cleats Return ($68)",
                startDate: demoDate(daysAhead: 4, hour: 9, minute: 0),
                location: "Local REI",
                source: .appleCalendar,
                isDeadline: true
            )
        ]

        if mcpClient.savedToken(for: .quickenSimplifi) != nil {
            connectedProvider = .quickenSimplifi
        }
        if let savedVault = HouseholdVaultClient.savedConfig() {
            vaultBaseURL = savedVault.baseURL.absoluteString
            vaultConnected = true
        }
        if let localCreds = FamilyVaultCrypto.loadLocalCredentials() {
            localVaultUsername = localCreds.username
            localVaultRecoveryKey = localCreds.recoveryKey
            vaultConnected = true
        }
    }

    // MARK: - Computed Summaries

    var currentCushion: Double {
        var base = baseCheckingCushion
        if xfinityNegotiated { base += 360.0 }
        if huluCanceled { base += 228.0 }
        return base
    }

    var cushionPercent: Int {
        min(100, Int((currentCushion / max(1.0, cushionTarget) * 100.0).rounded()))
    }

    var projectedAugCushion: Double {
        (baseCheckingCushion + 3502.0) + (xfinityNegotiated ? 360.0 : 360.0) + (huluBlocked || huluCanceled ? 228.0 : 0.0)
    }

    var potentialMonthlySavings: Int {
        var total = 22
        if !xfinityNegotiated { total += 30 }
        if !huluCanceled { total += 19 }
        return total
    }

    var monthTitle: String {
        if budgetPeriodIsQuarterly { return "Q4 2026" }
        switch monthOffset {
        case -1: return "November 2026"
        case 1: return "January 2027"
        default: return "December 2026"
        }
    }

    var totalBudgetSpent: Double {
        let mult = budgetPeriodIsQuarterly ? 3.0 : (monthOffset == -1 ? 1.18 : monthOffset == 1 ? 0.65 : 1.0)
        return categories.reduce(0) { $0 + $1.spent * mult }
    }

    var totalBudgetCap: Double {
        let mult = budgetPeriodIsQuarterly ? 3.0 : 1.0
        return categories.reduce(0) { $0 + $1.cap * mult }
    }

    var filteredBills: [RecurringBill] {
        switch billsFilter {
        case .all: return bills
        case .utilities: return bills.filter { $0.isUtility }
        case .amex: return bills.filter { $0.isAmex }
        case .watchlist: return bills.filter { $0.isFlagged || ($0.id == "xfinity" && !xfinityNegotiated) }
        }
    }

    var billsPaidTotal: Double {
        bills.filter { $0.isPaid && !$0.isCanceled }.reduce(0) { $0 + $1.amount }
    }

    var billsRemainingTotal: Double {
        bills.filter { !$0.isPaid && !$0.isCanceled }.reduce(0) { $0 + $1.amount }
    }

    var billsMonthlyTotal: Double {
        bills.filter { !$0.isCanceled }.reduce(0) { $0 + $1.amount }
    }

    var billsPaidPercent: Int {
        guard billsMonthlyTotal > 0 else { return 0 }
        return Int((billsPaidTotal / billsMonthlyTotal * 100.0).rounded())
    }

    var nextUpcomingUtilityBill: RecurringBill {
        bills.first(where: { $0.isUtility && !$0.isPaid && !$0.isCanceled })
            ?? bills.first(where: { $0.isUtility })
            ?? bills[0]
    }

    var utilityBillsSummary: String {
        let utils = bills.filter { $0.utilityCategory == "electricity" || $0.utilityCategory == "gas" || $0.utilityCategory == "water" }
        if utils.isEmpty { return "No electricity or gas statements synced yet." }
        return utils.map { "\($0.merchant): $\(String(format: "%.2f", $0.amount)) (\($0.statusNote ?? $0.dueLabel))" }.joined(separator: " · ")
    }

    var annualizedSavingsWin: Int {
        var total = 0
        if xfinityNegotiated { total += 360 }
        if huluCanceled || huluBlocked { total += 228 }
        return max(588, total)
    }

    /// Live proactive household alerts computed from budget caps, utility bills, unused subs, and return windows.
    var activeAlerts: [HouseholdAlert] {
        var list: [HouseholdAlert] = []
        if overBudgetAlertsEnabled {
            for cat in categories where cat.spent > cat.cap {
                let over = Int((cat.spent - cat.cap).rounded())
                let aid = "over-\(cat.id)"
                if !dismissedAlertIDs.contains(aid) {
                    list.append(HouseholdAlert(
                        id: aid,
                        title: "\(cat.name) is $\(over) over",
                        detail: "Spent $\(Int(cat.spent).formatted()) of $\(Int(cat.cap).formatted()) limit this month.",
                        badge: "OVER CAP",
                        symbol: "exclamationmark.triangle.fill",
                        actionLabel: "Raise +$100",
                        severity: .urgent,
                        kind: .overBudget(categoryId: cat.id)
                    ))
                }
            }
        }
        let nextUtil = nextUpcomingUtilityBill
        if !utilityReminderSet && !dismissedAlertIDs.contains("util-due") {
            list.append(HouseholdAlert(
                id: "util-due",
                title: "\(nextUtil.merchant) due \(nextUtil.dueLabel)",
                detail: "$\(String(format: "%.2f", nextUtil.amount)) · \(nextUtil.statusNote ?? nextUtil.accountLabel)",
                badge: "UTILITY",
                symbol: "bolt.fill",
                actionLabel: "Remind Me",
                severity: .attention,
                kind: .utilityDue
            ))
        }
        if !huluCanceled && !dismissedAlertIDs.contains("sub-hulu") {
            list.append(HouseholdAlert(
                id: "sub-hulu",
                title: "Hulu unused 48 days ($18.99/mo)",
                detail: "Safe to cancel on Amex ···4018. Saves $228/yr.",
                badge: "LEAK",
                symbol: "creditcard.trianglebadge.exclamationmark",
                actionLabel: "Cancel with Penny",
                severity: .attention,
                kind: .subscriptionLeak
            ))
        }
        if !xfinityNegotiated && !dismissedAlertIDs.contains("win-xfinity") {
            list.append(HouseholdAlert(
                id: "win-xfinity",
                title: "Save $30/mo on Xfinity Fiber",
                detail: "Penny can call Retention to lower $85 → $55/mo ($360/yr).",
                badge: "SAVE $360",
                symbol: "phone.arrow.up.right",
                actionLabel: "Negotiate Rate",
                severity: .win,
                kind: .negotiateSavings
            ))
        }
        if !reiReminderSet && !dismissedAlertIDs.contains("ret-rei") {
            list.append(HouseholdAlert(
                id: "ret-rei",
                title: "REI Cleats ($68) return closes Thu",
                detail: "Set a morning alert so you don't miss the return window.",
                badge: "DEADLINE",
                symbol: "clock.badge.exclamationmark",
                actionLabel: "Set Alert",
                severity: .attention,
                kind: .returnDeadline
            ))
        }
        return list
    }

    func dismissAlert(_ id: String) {
        dismissedAlertIDs.insert(id)
    }

    func dismissAllAlerts() {
        for a in activeAlerts { dismissedAlertIDs.insert(a.id) }
        showToast("Alerts cleared")
    }

    func setMondayPulseEnabled(_ enabled: Bool) {
        mondayPulseEnabled = enabled
        let center = UNUserNotificationCenter.current()
        if !enabled {
            center.removePendingNotificationRequests(withIdentifiers: ["penny-monday-pulse"])
            showToast("Monday Money Pulse paused")
            return
        }
        Task {
            let ok = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            if ok {
                var dc = DateComponents()
                dc.weekday = 2 // Monday
                dc.hour = 8
                dc.minute = 0
                let content = UNMutableNotificationContent()
                content.title = "Monday Money Pulse · \(familyDisplayName)"
                content.body = "You're $470 under pace this month. Tap to review bills & savings wins."
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
                let req = UNNotificationRequest(identifier: "penny-monday-pulse", content: content, trigger: trigger)
                try? await center.add(req)
            }
        }
        showToast("Monday 8 AM Money Pulse active")
    }

    func scheduleUtilityReminder() {
        utilityReminderSet = true
        let nextUtil = nextUpcomingUtilityBill
        Task {
            let center = UNUserNotificationCenter.current()
            let ok = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            if ok {
                let content = UNMutableNotificationContent()
                content.title = "\(nextUtil.merchant) Due Soon"
                content.body = "$\(String(format: "%.2f", nextUtil.amount)) due \(nextUtil.dueLabel)."
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 60 * 60 * 6, repeats: false)
                let req = UNNotificationRequest(identifier: "penny-utility-due", content: content, trigger: trigger)
                try? await center.add(req)
            }
        }
        showToast("Reminder set for \(nextUtil.merchant)")
    }

    func applyCustomBudgetSetup(
        householdName: String,
        monthlyGoal: Double,
        cushionGoal: Double,
        partnerName: String,
        mondayPulseEnabled: Bool,
        alertsEnabled: Bool
    ) {
        let cleanName = householdName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanName.isEmpty {
            familyDisplayName = cleanName
        }
        let cleanPartner = partnerName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanPartner.isEmpty {
            partnerFirstName = cleanPartner
            if let ch = cleanPartner.first {
                partnerInitials = [partnerInitials.first ?? "A", String(ch).uppercased()]
            }
        }
        monthlySpendingGoal = monthlyGoal
        cushionTarget = cushionGoal
        overBudgetAlertsEnabled = alertsEnabled
        setMondayPulseEnabled(mondayPulseEnabled)
        hasCompletedOnboarding = true
        showToast("\(familyDisplayName) budget ready · $\(Int(monthlyGoal).formatted())/mo")
    }

    /// Conversational AI budget adjustment — Penny recalculates category caps or cash floor from plain English (zero sliders!).
    func applyAIBudgetChatAdjustment(_ raw: String) -> String {
        let lower = raw.lowercased()
        let digits = raw.filter { $0.isNumber }
        let number = Double(digits)

        if lower.contains("trim") || lower.contains("cut") || lower.contains("save faster") {
            let cut = number ?? 500
            let funCut = min(cut * 0.6, 400)
            let dinCut = max(50, cut - funCut)
            if let fIdx = categories.firstIndex(where: { $0.id == "fun" }) {
                categories[fIdx].cap = max(250, categories[fIdx].cap - funCut)
            }
            if let dIdx = categories.firstIndex(where: { $0.id == "dining" }) {
                categories[dIdx].cap = max(250, categories[dIdx].cap - dinCut)
            }
            monthlySpendingGoal = totalBudgetCap
            return "Done — I trimmed $\(Int(cut))/mo across Family Fun and Dining Out. Your new plan is $\(Int(totalBudgetCap).formatted())/mo, putting +$\(Int(cut * 12).formatted())/yr back into your cushion."
        }
        if lower.contains("grocer") {
            let val = number ?? 1800
            if let idx = categories.firstIndex(where: { $0.id == "groceries" }) {
                categories[idx].cap = val
            }
            monthlySpendingGoal = totalBudgetCap
            return "Updated Groceries to $\(Int(val).formatted())/mo. Your total monthly plan is now $\(Int(totalBudgetCap).formatted())/mo and your cash cushion stays safe."
        }
        if lower.contains("dining") || lower.contains("restaurant") {
            let val = number ?? 600
            if let idx = categories.firstIndex(where: { $0.id == "dining" }) {
                categories[idx].cap = val
            }
            monthlySpendingGoal = totalBudgetCap
            return "Raised Dining Out to $\(Int(val).formatted())/mo so your current pace is back in the green."
        }
        if lower.contains("floor") || lower.contains("cushion") {
            let val: Double
            if let n = number {
                val = n < 500 ? n * 1000 : n
            } else {
                val = 45000
            }
            cushionTarget = val
            return "Locked your safety cushion floor at $\(Int(val).formatted()). I'll alert you early if any bill or spending spike threatens it."
        }
        if lower.contains("income") || lower.contains("make") || lower.contains("earn") {
            if let n = number {
                let monthly = n < 100 ? n * 1000 : n
                let targetSpend = max(3500, (monthly * 0.75 / 50).rounded() * 50)
                let scale = targetSpend / max(1, totalBudgetCap)
                for i in categories.indices {
                    categories[i].cap = max(150, (categories[i].cap * scale / 25).rounded() * 25)
                }
                monthlySpendingGoal = totalBudgetCap
                return "Based on $\(Int(monthly).formatted())/mo income, I built a $\(Int(totalBudgetCap).formatted())/mo budget so you automatically save ~$\(Int(monthly - totalBudgetCap).formatted())/mo."
            }
        }
        if lower.contains("family") || lower.contains("call us") || lower.contains("name") {
            let cleaned = raw.replacingOccurrences(of: "call us", with: "", options: .caseInsensitive)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty && cleaned.count < 32 {
                familyDisplayName = cleaned
                return "Got it — set your household to \(familyDisplayName). Ready to launch whenever you are."
            }
        }
        return "Noted! I'll factor that into your $\(Int(totalBudgetCap).formatted())/mo plan and alert you proactively if anything drifts off pace."
    }

    func approveAIBudgetPlan(mondayPulseEnabled: Bool) {
        monthlySpendingGoal = totalBudgetCap
        overBudgetAlertsEnabled = true
        setMondayPulseEnabled(mondayPulseEnabled)
        hasCompletedOnboarding = true
        showToast("Penny AI budget active · $\(Int(totalBudgetCap).formatted())/mo")
    }

    func addCustomBill(name: String, amount: Double, dueLabel: String, utilityCategory: String?, enableAlert: Bool) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, amount > 0 else { return }
        let isUtil = utilityCategory != nil
        let logo: BrandLogoView.Kind = isUtil ? .utility(utilityCategory!) : Self.inferLogoKind(merchant: clean, utilityCategory: nil)
        let bill = RecurringBill(
            id: "custom-\(UUID().uuidString.prefix(8))",
            merchant: clean,
            accountLabel: enableAlert ? "Alert ON" : "Auto-pay",
            dueLabel: dueLabel.isEmpty ? "Monthly" : dueLabel,
            amount: amount,
            originalAmount: nil,
            logo: logo,
            isAmex: false,
            isUtility: isUtil,
            utilityCategory: utilityCategory,
            isPaid: false,
            isFlagged: false,
            statusNote: enableAlert ? "Due alert ON" : nil
        )
        bills.insert(bill, at: 0)
        showToast("Added \(clean) ($\(String(format: "%.2f", amount)))")
    }

    // MARK: - Actions & Live Connectors

    func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            if toastMessage == message { toastMessage = nil }
        }
    }

    func probeQuickenLive() async {
        let res = await mcpClient.probeProvider(.quickenSimplifi)
        quickenProbeStatus = res.statusMessage
    }

    func connectFinancialProvider(_ provider: FinancialProvider) async {
        isConnectingOAuth = true
        oauthErrorMessage = nil
        defer { isConnectingOAuth = false }
        do {
            let tools = try await mcpClient.connect(provider: provider)
            connectedProvider = provider
            hasCompletedOnboarding = true
            let suffix = tools.isEmpty ? "" : " (\(tools.count) tools)"
            showToast("Connected \(provider.displayName)\(suffix)")
        } catch {
            if (error as NSError).code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
                oauthErrorMessage = nil
            } else {
                oauthErrorMessage = error.localizedDescription
            }
        }
    }

    /// Creates or unlocks the consumer on-device AES-256-GCM Family Vault with username + password
    /// and prepares both the encrypted `.pennyvault` backup and Recovery Key kit for download.
    func createOrUnlockLocalVault(username: String, password: String) -> Bool {
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanUser.isEmpty else {
            vaultErrorMessage = "Enter a username or email."
            return false
        }
        guard password.count >= 6 else {
            vaultErrorMessage = "Choose a vault password with at least 6 characters."
            return false
        }
        vaultErrorMessage = nil

        if let existing = FamilyVaultCrypto.loadLocalCredentials(),
           existing.username.lowercased() == cleanUser.lowercased() {
            guard FamilyVaultCrypto.verifyLocalPassword(username: cleanUser, password: password) else {
                vaultErrorMessage = "Incorrect vault password or recovery key."
                return false
            }
            localVaultUsername = existing.username
            localVaultRecoveryKey = existing.recoveryKey
        } else {
            let newKey = FamilyVaultCrypto.generateRecoveryKey()
            FamilyVaultCrypto.saveLocalCredentials(username: cleanUser, password: password, recoveryKey: newKey)
            localVaultUsername = cleanUser
            localVaultRecoveryKey = newKey
        }

        let snapshot = FamilyVaultSnapshot(
            familyDisplayName: familyDisplayName,
            partnerFirstName: partnerFirstName,
            monthlySpendingGoal: monthlySpendingGoal,
            cushionTarget: cushionTarget,
            baseCheckingCushion: baseCheckingCushion,
            billsCount: bills.count,
            exportedAt: ISO8601DateFormatter().string(from: Date())
        )
        if let encrypted = try? FamilyVaultCrypto.encrypt(snapshot: snapshot, username: cleanUser, password: password),
           let vaultURL = try? FamilyVaultCrypto.writeExportableVaultFile(encryptedData: encrypted) {
            localVaultFileURL = vaultURL
        }
        if let rk = localVaultRecoveryKey,
           let kitURL = try? FamilyVaultCrypto.writeExportableRecoveryKit(username: cleanUser, recoveryKey: rk) {
            localRecoveryKitURL = kitURL
        }

        vaultConnected = true
        lastVaultSyncNote = "Encrypted on iPhone · \(cleanUser)"
        showToast("Family Vault locked & recovery key ready")
        return true
    }

    func restoreLocalVault(from url: URL, username: String, password: String) -> Bool {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let snap = try FamilyVaultCrypto.decrypt(data: data, username: username, password: password)
            familyDisplayName = snap.familyDisplayName
            partnerFirstName = snap.partnerFirstName
            monthlySpendingGoal = snap.monthlySpendingGoal
            cushionTarget = snap.cushionTarget
            baseCheckingCushion = snap.baseCheckingCushion
            vaultConnected = true
            hasCompletedOnboarding = true
            vaultErrorMessage = nil
            showToast("Restored \(snap.familyDisplayName) vault")
            return true
        } catch {
            vaultErrorMessage = "Could not unlock vault file. Check username & password."
            return false
        }
    }

    /// Signs into a self-hosted Household Operations Vault (`/api/auth/login` -> `/api/dashboard`)
    /// and hydrates live electricity, gas, water, runway, and family schedule data.
    func connectPrivateVault(baseURL: String, email: String, password: String, previewToken: String?) async -> Bool {
        isSyncingVault = true
        vaultErrorMessage = nil
        defer { isSyncingVault = false }
        do {
            let cfg = try await vaultClient.login(
                baseURLString: baseURL,
                email: email,
                password: password,
                previewToken: previewToken
            )
            let dash = try await vaultClient.fetchDashboard(config: cfg)
            applyVaultDashboard(dash)
            vaultConnected = true
            vaultBaseURL = cfg.baseURL.absoluteString
            hasCompletedOnboarding = true
            let utilCount = dash.utilities?.count ?? 0
            lastVaultSyncNote = "Vault synced · \(utilCount) utility bills"
            showToast("Household Vault synced (\(utilCount) utility bills)")
            return true
        } catch {
            vaultErrorMessage = error.localizedDescription
            return false
        }
    }

    func refreshVaultIfConnected() async {
        guard let cfg = HouseholdVaultClient.savedConfig() else { return }
        isSyncingVault = true
        defer { isSyncingVault = false }
        do {
            let dash = try await vaultClient.fetchDashboard(config: cfg)
            applyVaultDashboard(dash)
            vaultConnected = true
            let utilCount = dash.utilities?.count ?? 0
            lastVaultSyncNote = "Synced · \(utilCount) utility bills"
            showToast("Refreshed \(utilCount) live utility bills")
        } catch {
            vaultErrorMessage = error.localizedDescription
        }
    }

    /// Maps live `/api/dashboard` payload (electricity, gas, water, waste, internet, runway, schedules, callRequests) into iOS state.
    func applyVaultDashboard(_ dto: VaultDashboardDTO) {
        if let members = dto.members, !members.isEmpty {
            let names = members.compactMap { $0.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            if let firstFull = names.first {
                let parts = firstFull.split(separator: " ")
                if parts.count >= 2, let last = parts.last {
                    familyDisplayName = "\(last) Family"
                } else {
                    familyDisplayName = "\(firstFull) Household"
                }
            }
            let initials = names.compactMap { $0.first.map { String($0).uppercased() } }
            if !initials.isEmpty {
                partnerInitials = Array(initials.prefix(2))
            }
            if names.count >= 2, let secondFirst = names[1].split(separator: " ").first {
                partnerFirstName = String(secondFirst)
            }
        }

        if let runway = dto.runway {
            if let cashCents = runway.checkingCashCents, cashCents > 0 {
                baseCheckingCushion = Double(cashCents) / 100.0
            }
            if let guardrails = runway.guardrails, !guardrails.isEmpty {
                categories = guardrails.map { g in
                    let style = Self.categoryStyle(for: g.categoryKey)
                    return BudgetCategory(
                        id: g.id,
                        name: g.label,
                        symbol: style.symbol,
                        color: style.color,
                        tint: style.tint,
                        spent: Double(g.spentThisMonthCents) / 100.0,
                        cap: max(50.0, Double(g.monthlyCapCents) / 100.0)
                    )
                }
            }
            if let recent = runway.recentTransactions, !recent.isEmpty {
                transactions = recent.prefix(6).map { tx in
                    HouseholdTransaction(
                        id: tx.id,
                        merchant: tx.merchant,
                        subtitle: [tx.postedDate, tx.budgetCategoryKey?.replacingOccurrences(of: "_", with: " ").capitalized].compactMap { $0 }.joined(separator: " · "),
                        amount: Double(abs(tx.amountCents)) / 100.0,
                        logoAsset: Self.inferLogoAsset(merchant: tx.merchant) ?? "costco",
                        reviewed: false
                    )
                }
            }
        }

        var mappedBills: [RecurringBill] = []

        if let utilities = dto.utilities, !utilities.isEmpty {
            for u in utilities {
                let amount = Double(u.amountCents ?? 0) / 100.0
                let catTitle = Self.utilityCategoryLabel(u.category)
                var parts: [String] = []
                if let usage = u.usageAmount, let unit = u.usageUnit, !unit.isEmpty {
                    let formattedUsage = usage.rounded() == usage ? "\(Int(usage))" : String(format: "%.1f", usage)
                    parts.append("\(formattedUsage) \(unit)")
                }
                parts.append(catTitle)
                if let note = u.anomalyNote, !note.isEmpty {
                    parts.append("Spike")
                }
                let logo: BrandLogoView.Kind = Self.inferLogoKind(merchant: u.providerName, utilityCategory: u.category)
                let paid = u.status == "paid" || u.status == "autopay_scheduled"
                let flagged = (u.anomalyNote?.isEmpty == false) || u.status == "overdue"
                mappedBills.append(
                    RecurringBill(
                        id: u.id,
                        merchant: u.providerName,
                        accountLabel: u.autopay == true ? "Auto-pay" : "Manual pay",
                        dueLabel: Self.shortMonthDay(from: u.dueDate) ?? (u.billingPeriod ?? "Current"),
                        amount: amount,
                        originalAmount: nil,
                        logo: logo,
                        isAmex: false,
                        isUtility: true,
                        utilityCategory: u.category,
                        isPaid: paid,
                        isFlagged: flagged,
                        statusNote: parts.joined(separator: " · ")
                    )
                )
            }
        }

        if let cancels = dto.runway?.cancelList {
            for item in cancels where item.status == "active_leak" || item.status == "cancel_pending" {
                let isAmex = (item.billedVia ?? "").lowercased().contains("amex")
                let logo = Self.inferLogoKind(merchant: item.serviceName, utilityCategory: nil)
                mappedBills.append(
                    RecurringBill(
                        id: item.id,
                        merchant: item.serviceName,
                        accountLabel: item.billedVia ?? "Card",
                        dueLabel: "Monthly",
                        amount: Double(item.monthlyCents) / 100.0,
                        originalAmount: nil,
                        logo: logo,
                        isAmex: isAmex,
                        isUtility: false,
                        isPaid: false,
                        isFlagged: true,
                        statusNote: item.actionNote ?? "Review subscription"
                    )
                )
            }
        }

        if !mappedBills.isEmpty {
            bills = mappedBills
        }

        if let sched = dto.schedules, !sched.isEmpty {
            let mappedEvents = sched.compactMap { ev -> FamilyCalendarEvent? in
                guard let dt = Self.parseVaultDate(plainDate: ev.plainDate, startTime: ev.startTime) else { return nil }
                let src = SportsSource.detect(from: ev.calendarOrTeam ?? "", summary: ev.title)
                return FamilyCalendarEvent(
                    id: ev.id,
                    title: ev.title,
                    startDate: dt,
                    location: (ev.location?.isEmpty == false ? ev.location! : (ev.calendarOrTeam ?? "Calendar")),
                    source: src,
                    isDeadline: false
                )
            }.sorted { $0.startDate < $1.startDate }
            if !mappedEvents.isEmpty {
                calendarEvents = Array(mappedEvents.prefix(25))
            }
        }

        if let calls = dto.callRequests {
            if calls.contains(where: { $0.vendorName.lowercased().contains("xfinity") && ($0.status == "completed" || $0.status == "approved_queued") }) {
                xfinityNegotiated = true
            }
            if calls.contains(where: { $0.vendorName.lowercased().contains("hulu") && $0.actionType == "cancel" && ($0.status == "completed" || $0.status == "approved_queued") }) {
                huluCanceled = true
            }
        }
    }

    func syncAppleCalendar() async {
        do {
            let result = try await calendarService.requestAndSyncAppleCalendar()
            appleCalendarConnected = true
            detectedSportsSources.formUnion(result.detectedSources)
            if !result.events.isEmpty {
                calendarEvents = result.events
                calendarStatusNote = "Synced \(result.events.count) live events from Apple Calendar"
            } else {
                calendarStatusNote = "Apple Calendar connected · No events in next 21 days"
            }
            showToast("Apple Calendar synced · Zero email access")
        } catch {
            calendarStatusNote = error.localizedDescription
            showToast("Calendar permission needed in Settings")
        }
    }

    func importICSFeed(urlString: String, source: SportsSource) async -> Bool {
        do {
            let parsed = try await calendarService.fetchICSFeed(rawURLString: urlString, hintSource: source)
            detectedSportsSources.insert(source)
            if !parsed.isEmpty {
                let merged = (parsed + calendarEvents).sorted { $0.startDate < $1.startDate }
                calendarEvents = Array(merged.prefix(25))
            }
            calendarStatusNote = "Synced \(parsed.count) events from \(source.rawValue)"
            showToast("\(source.rawValue) calendar synced")
            return true
        } catch {
            calendarStatusNote = error.localizedDescription
            return false
        }
    }

    func applyXfinitySavings() {
        xfinityNegotiated = true
        if let idx = bills.firstIndex(where: { $0.id == "xfinity" || $0.merchant.lowercased().contains("xfinity") }) {
            bills[idx].originalAmount = bills[idx].amount
            bills[idx].amount = 55.0
            bills[idx].statusNote = "Locked 12 mo · -$30/mo"
        }
        showToast("Xfinity locked at $55/mo · Saved $360/yr")
    }

    func markHuluCanceled() {
        huluCanceled = true
        huluBlocked = true
        if let idx = bills.firstIndex(where: { $0.id == "hulu" || $0.merchant.lowercased().contains("hulu") }) {
            bills[idx].isCanceled = true
            bills[idx].isFlagged = false
            bills[idx].statusNote = "Canceled · Saves $228/yr"
        }
        showToast("Hulu canceled · Saves $228/yr")
    }

    /// Saves approved call locally AND submits `userApproved: true` to the live Household Vault if connected.
    func submitCallApproval(merchant: String, mode: CallSheetTarget.Mode, currentMonthly: Double, targetMonthly: Double?) {
        if merchant.lowercased().contains("xfinity") {
            applyXfinitySavings()
        } else if mode == .cancel && merchant.lowercased().contains("hulu") {
            markHuluCanceled()
        } else {
            showToast("\(merchant) call queued with Penny")
        }

        guard let cfg = HouseholdVaultClient.savedConfig() else { return }
        let actionType = mode == .cancel ? "cancel" : "negotiate_rate"
        Task {
            try? await vaultClient.submitCallApproval(
                config: cfg,
                vendorName: merchant,
                actionType: actionType,
                currentMonthlyDollars: currentMonthly,
                targetMonthlyDollars: targetMonthly
            )
        }
    }

    func toggleReviewed(_ id: String) {
        if let idx = transactions.firstIndex(where: { $0.id == id }) {
            transactions[idx].reviewed.toggle()
        }
    }

    func markAllReviewed() {
        for i in transactions.indices { transactions[i].reviewed = true }
        showToast("All transactions reviewed")
    }

    func adjustCategoryCap(id: String, delta: Double) {
        if let idx = categories.firstIndex(where: { $0.id == id }) {
            categories[idx].cap = max(100, categories[idx].cap + delta)
            showToast("\(categories[idx].name) cap → $\(Int(categories[idx].cap))")
        }
    }

    func scheduleREIReminder() {
        reiReminderSet.toggle()
        guard reiReminderSet else {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["penny-rei-cleats"])
            showToast("Reminder cleared")
            return
        }
        Task {
            let center = UNUserNotificationCenter.current()
            let ok = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            if ok {
                let content = UNMutableNotificationContent()
                content.title = "REI Cleats Return Closes Today"
                content.body = "Your REI cleats ($68) return window closes today."
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 60 * 60 * 12, repeats: false)
                let req = UNNotificationRequest(identifier: "penny-rei-cleats", content: content, trigger: trigger)
                try? await center.add(req)
            }
        }
        showToast("Reminder set for Thu 9:00 AM")
    }

    /// Instant on-device natural language action router, upgraded automatically with live Household Vault bot replies when connected.
    func handlePrompt(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let lower = text.lowercased()

        if lower.contains("grocer") {
            let digits = text.filter { $0.isNumber }
            let val = Double(digits) ?? 1650
            if let idx = categories.firstIndex(where: { $0.id == "groceries" || $0.name.lowercased().contains("grocer") }) {
                categories[idx].cap = val
            }
            customExchanges.append(PennyExchange(
                userText: text,
                replyTitle: "Groceries cap → $\(Int(val))/mo",
                replyDetail: "Updated locally on iPhone. Cushion stays safely above target."
            ))
        } else if lower.contains("dining") {
            let digits = text.filter { $0.isNumber }
            let val = Double(digits) ?? 600
            if let idx = categories.firstIndex(where: { $0.id == "dining" || $0.name.lowercased().contains("dining") }) {
                categories[idx].cap = val
            }
            customExchanges.append(PennyExchange(
                userText: text,
                replyTitle: "Dining Out cap → $\(Int(val))/mo",
                replyDetail: "Updated monthly budget limit."
            ))
        } else if lower.contains("electric") || lower.contains("gas") || lower.contains("utilit") || lower.contains("pge") {
            customExchanges.append(PennyExchange(
                userText: text,
                replyTitle: "Electricity & Gas Bills",
                replyDetail: utilityBillsSummary
            ))
        } else if lower.contains("soccer") || lower.contains("schedule") || lower.contains("sports") {
            let next = calendarEvents.first
            let detail = next.map { "\($0.dayShort) \($0.dayNumber) · \($0.title) at \($0.location)" } ?? "No upcoming events found."
            customExchanges.append(PennyExchange(
                userText: text,
                replyTitle: "Next synced family event",
                replyDetail: detail
            ))
        } else if lower.contains("xfinity") || lower.contains("call") {
            customExchanges.append(PennyExchange(
                userText: text,
                replyTitle: "Ready to negotiate",
                replyDetail: "Tap any bill in Bills to review guardrails before Penny dials."
            ))
        } else if let cfg = HouseholdVaultClient.savedConfig(), vaultConnected {
            let placeholder = PennyExchange(
                userText: text,
                replyTitle: "Checking Household Vault…",
                replyDetail: "Querying your private encrypted statements."
            )
            customExchanges.append(placeholder)
            let exchangeId = placeholder.id
            Task {
                if let liveReply = try? await vaultClient.askVaultPenny(config: cfg, message: text),
                   !liveReply.isEmpty,
                   let idx = customExchanges.firstIndex(where: { $0.id == exchangeId }) {
                    customExchanges[idx] = PennyExchange(
                        userText: text,
                        replyTitle: "Penny · Household Vault",
                        replyDetail: liveReply
                    )
                }
            }
        } else {
            customExchanges.append(PennyExchange(
                userText: text,
                replyTitle: "Saved privately on iPhone",
                replyDetail: "Logged to \(familyDisplayName) with zero cloud telemetry."
            ))
        }
    }

    var partnerSummaryText: String {
        let xfin = xfinityNegotiated ? "Xfinity lowered $85 → $55/mo (-$360/yr)" : "Xfinity ready to negotiate (-$30/mo)"
        let hulu = huluCanceled ? "Hulu canceled (-$228/yr)" : (huluBlocked ? "Hulu blocked on Amex ···4018" : "Hulu flagged ($18.99/mo)")
        return "Penny AI Family Update (\(familyDisplayName)):\n• Utilities: \(utilityBillsSummary)\n• \(xfin)\n• \(hulu)\n• Projected cushion: $\(Int(projectedAugCushion).formatted())"
    }

    var partnerInviteText: String {
        "Join me on Penny AI (\(familyDisplayName)) — AI runs our family budget, utility alerts, and kids' sports calendars without spreadsheets: https://askpenny.bot"
    }

    var viralFriendReferralText: String {
        "Penny AI just saved our family $\(annualizedSavingsWin)/yr by negotiating bills & flagging unused subscriptions — zero spreadsheets, runs privately on iPhone: https://askpenny.bot"
    }

    // MARK: - Helpers

    private static func utilityCategoryLabel(_ raw: String) -> String {
        switch raw.lowercased() {
        case "electricity": "Electric"
        case "gas": "Gas"
        case "water": "Water"
        case "waste": "Waste"
        case "internet": "Internet"
        default: "Utility"
        }
    }

    private static func inferLogoAsset(merchant: String) -> String? {
        let lower = merchant.lowercased()
        if lower.contains("pge") || lower.contains("pg&e") || lower.contains("portland general") { return "pge" }
        if lower.contains("xfinity") || lower.contains("comcast") { return "xfinity" }
        if lower.contains("hulu") { return "hulu" }
        if lower.contains("verizon") { return "verizon" }
        if lower.contains("state farm") { return "state-farm" }
        if lower.contains("costco") { return "costco" }
        if lower.contains("playmetrics") || lower.contains("soccer") { return "playmetrics" }
        if lower.contains("rei") { return "rei" }
        if lower.contains("chase") { return "chase" }
        return nil
    }

    private static func inferLogoKind(merchant: String, utilityCategory: String?) -> BrandLogoView.Kind {
        if let asset = inferLogoAsset(merchant: merchant) {
            return .asset(asset)
        }
        if merchant.lowercased().contains("icloud") || merchant.lowercased().contains("apple") {
            return .iCloud
        }
        if let cat = utilityCategory {
            return .utility(cat)
        }
        return .utility("home_services")
    }

    private static func categoryStyle(for key: String) -> (symbol: String, color: Color, tint: Color) {
        let k = key.lowercased()
        if k.contains("grocer") { return ("cart", PennyPalette.cobalt, Color(red: 0.937, green: 0.965, blue: 1.0)) }
        if k.contains("kid") || k.contains("school") || k.contains("sport") { return ("backpack", Color(red: 0.051, green: 0.580, blue: 0.533), Color(red: 0.941, green: 0.992, blue: 0.980)) }
        if k.contains("dining") || k.contains("food") { return ("fork.knife", PennyPalette.coralRed, Color(red: 0.996, green: 0.949, blue: 0.949)) }
        if k.contains("car") || k.contains("auto") || k.contains("gas") { return ("car", Color(red: 0.851, green: 0.467, blue: 0.024), PennyPalette.amberBg) }
        if k.contains("sub") || k.contains("discretionary") { return ("repeat", Color(red: 0.486, green: 0.227, blue: 0.929), Color(red: 0.961, green: 0.953, blue: 1.0)) }
        return ("house", PennyPalette.spruce, PennyPalette.spruceTint)
    }

    private static func shortMonthDay(from isoDate: String?) -> String? {
        guard let isoDate, isoDate.count >= 10 else { return nil }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        guard let d = df.date(from: String(isoDate.prefix(10))) else { return nil }
        let out = DateFormatter()
        out.dateFormat = "MMM d"
        return out.string(from: d)
    }

    private static func parseVaultDate(plainDate: String, startTime: String?) -> Date? {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone.current
        if let t = startTime, !t.isEmpty {
            df.dateFormat = "yyyy-MM-dd HH:mm"
            if let d = df.date(from: "\(plainDate) \(t)") { return d }
        }
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: plainDate)
    }
}
