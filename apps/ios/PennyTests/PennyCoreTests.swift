import XCTest
@testable import Penny

@MainActor
final class PennyCoreTests: XCTestCase {
    func testPKCEGenerationIsURLSafeAndDeterministicLength() {
        let pair = PKCEPair.generate()
        XCTAssertGreaterThanOrEqual(pair.verifier.count, 40)
        XCTAssertGreaterThanOrEqual(pair.challenge.count, 40)
        XCTAssertFalse(pair.verifier.contains("+"))
        XCTAssertFalse(pair.verifier.contains("/"))
        XCTAssertFalse(pair.challenge.contains("="))
    }

    func testPlayMetricsAndGameChangerICSParser() {
        let ics = """
        BEGIN:VCALENDAR
        VERSION:2.0
        BEGIN:VEVENT
        UID:pm-101
        DTSTART:20261227T173000Z
        SUMMARY:Youth Soccer Practice
        LOCATION:North Field\\, City Park
        END:VEVENT
        BEGIN:VEVENT
        UID:gc-202
        DTSTART:20261228T211500Z
        SUMMARY:Winter Hoops Game
        LOCATION:East Gym
        END:VEVENT
        END:VCALENDAR
        """
        let events = CalendarSyncService.parseICS(ics, fallbackSource: .appleCalendar)
        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(events[0].title, "Youth Soccer Practice")
        XCTAssertEqual(events[0].source, .playMetrics)
        XCTAssertEqual(events[0].location, "North Field, City Park")
        XCTAssertEqual(events[1].source, .gameChanger)
    }

    func testXfinitySavingsAndGroceriesPromptUpdateState() {
        let store = HouseholdStore()
        XCTAssertEqual(Int(store.currentCushion), 38450)
        store.applyXfinitySavings()
        XCTAssertTrue(store.xfinityNegotiated)
        XCTAssertEqual(Int(store.currentCushion), 38810)
        XCTAssertEqual(store.bills.first(where: { $0.id == "xfinity" })?.amount, 55.0)

        store.handlePrompt("Bump groceries to $1,650 for holiday dinner")
        XCTAssertEqual(store.categories.first(where: { $0.id == "groceries" })?.cap, 1650)
        XCTAssertEqual(store.customExchanges.count, 1)
    }

    func testVaultDashboardHydratesElectricityAndGasBillsAndRunway() throws {
        let json = """
        {
          "generatedAt": "2026-12-26T20:00:00Z",
          "referenceDate": "2026-12-26",
          "members": [
            { "email": "alex@example.com", "displayName": "Alex Rivera", "role": "owner" },
            { "email": "jordan@example.com", "displayName": "Jordan Rivera", "role": "member" }
          ],
          "runway": {
            "checkingCashCents": 3716851,
            "redLineFloorCents": 1500000,
            "usableCushionCents": 2216851,
            "guardrails": [
              { "id": "g-groc", "categoryKey": "groceries", "label": "Groceries", "monthlyCapCents": 150000, "spentThisMonthCents": 112000 }
            ],
            "cancelList": [
              { "id": "sub-hulu", "serviceName": "Hulu Live", "monthlyCents": 1899, "billedVia": "Amex ...4018", "status": "active_leak", "actionNote": "Unused 48d" }
            ],
            "recentTransactions": [
              { "id": "tx-1", "postedDate": "2026-12-24", "merchant": "Costco Wholesale", "budgetCategoryKey": "groceries", "amountCents": 21450, "direction": "outflow" }
            ]
          },
          "utilities": [
            {
              "id": "util-elec-1",
              "category": "electricity",
              "providerName": "PGE Electric",
              "billingPeriod": "2026-12",
              "dueDate": "2026-12-28",
              "amountCents": 28450,
              "usageAmount": 685,
              "usageUnit": "kWh",
              "status": "upcoming",
              "autopay": true,
              "anomalyNote": "Usage spiked +42%"
            },
            {
              "id": "util-gas-1",
              "category": "gas",
              "providerName": "Natural Gas Co",
              "billingPeriod": "2026-12",
              "dueDate": "2026-12-29",
              "amountCents": 7640,
              "usageAmount": 42,
              "usageUnit": "therms",
              "status": "autopay_scheduled",
              "autopay": true
            }
          ],
          "schedules": [
            {
              "id": "ev-1",
              "domain": "sports",
              "calendarOrTeam": "PlayMetrics U12",
              "title": "Youth Soccer Match",
              "plainDate": "2026-12-29",
              "startTime": "10:00",
              "location": "North Field"
            }
          ],
          "callRequests": []
        }
        """
        let dto = try JSONDecoder().decode(VaultDashboardDTO.self, from: Data(json.utf8))
        let store = HouseholdStore()
        store.applyVaultDashboard(dto)

        XCTAssertEqual(store.familyDisplayName, "Rivera Family")
        XCTAssertEqual(store.partnerInitials, ["A", "J"])
        XCTAssertEqual(store.partnerFirstName, "Jordan")
        XCTAssertEqual(Int(store.currentCushion), 37168)

        let elec = store.bills.first(where: { $0.utilityCategory == "electricity" })
        let gas = store.bills.first(where: { $0.utilityCategory == "gas" })
        XCTAssertEqual(elec?.providerOrName, "PGE Electric")
        XCTAssertEqual(elec?.amount, 284.50)
        XCTAssertTrue(elec?.statusNote?.contains("685 kWh") == true)
        XCTAssertTrue(elec?.isFlagged == true)

        XCTAssertEqual(gas?.merchant, "Natural Gas Co")
        XCTAssertEqual(gas?.amount, 76.40)
        XCTAssertTrue(gas?.statusNote?.contains("42 therms") == true)
        XCTAssertEqual(store.calendarEvents.first?.title, "Youth Soccer Match")
    }

    func testCleanRoomDefaultsIncludeElectricityAndGasAndGenericHousehold() {
        let store = HouseholdStore()
        XCTAssertEqual(store.familyDisplayName, "Family Household")
        XCTAssertEqual(store.partnerFirstName, "Partner")
        XCTAssertTrue(store.bills.contains(where: { $0.utilityCategory == "electricity" }))
        XCTAssertTrue(store.bills.contains(where: { $0.utilityCategory == "gas" }))
        XCTAssertGreaterThan(store.billsPaidTotal, 0)
        XCTAssertGreaterThan(store.billsRemainingTotal, 0)
        XCTAssertGreaterThanOrEqual(store.activeAlerts.count, 4)
    }

    func testCustomBudgetOnboardingAlertsAndViralReferralLoop() {
        let store = HouseholdStore()
        store.applyCustomBudgetSetup(
            householdName: "Rivera Family",
            monthlyGoal: 9000,
            cushionGoal: 45000,
            partnerName: "Jordan",
            mondayPulseEnabled: true,
            alertsEnabled: true
        )
        XCTAssertTrue(store.hasCompletedOnboarding)
        XCTAssertEqual(store.familyDisplayName, "Rivera Family")
        XCTAssertEqual(store.partnerFirstName, "Jordan")
        XCTAssertEqual(store.monthlySpendingGoal, 9000)

        let beforeBills = store.bills.count
        store.addCustomBill(name: "City Water", amount: 64, dueLabel: "Jan 5", utilityCategory: "water", enableAlert: true)
        XCTAssertEqual(store.bills.count, beforeBills + 1)
        XCTAssertEqual(store.bills.first?.merchant, "City Water")

        XCTAssertTrue(store.viralFriendReferralText.contains("askpenny.bot"))
        XCTAssertFalse(store.viralFriendReferralText.contains("38,450"))
    }

    func testFamilyVaultEncryptDecryptAndRecoveryKeyGeneration() throws {
        let key = FamilyVaultCrypto.generateRecoveryKey()
        XCTAssertTrue(key.hasPrefix("PNY-"))
        XCTAssertEqual(key.count, 23) // PNY-XXXX-XXXX-XXXX-XXXX

        let snap = FamilyVaultSnapshot(
            familyDisplayName: "Rivera Family",
            partnerFirstName: "Jordan",
            monthlySpendingGoal: 8500,
            cushionTarget: 40000,
            baseCheckingCushion: 38450,
            billsCount: 8,
            exportedAt: "2026-12-28T07:00:00Z"
        )
        let encrypted = try FamilyVaultCrypto.encrypt(snapshot: snap, username: "alex@example.com", password: "StrongFamilyPass!26")
        XCTAssertFalse(String(data: encrypted, encoding: .utf8)!.contains("Rivera Family"))

        let decrypted = try FamilyVaultCrypto.decrypt(data: encrypted, username: "alex@example.com", password: "StrongFamilyPass!26")
        XCTAssertEqual(decrypted.familyDisplayName, "Rivera Family")
        XCTAssertEqual(decrypted.cushionTarget, 40000)

        XCTAssertThrowsError(try FamilyVaultCrypto.decrypt(data: encrypted, username: "alex@example.com", password: "WrongPassword"))
    }

    func testAIBudgetChatReplacesManualSliders() {
        let store = HouseholdStore()
        let beforeCap = store.totalBudgetCap
        let trimReply = store.applyAIBudgetChatAdjustment("Trim $500/mo to save faster")
        XCTAssertTrue(trimReply.contains("trimmed"))
        XCTAssertLessThan(store.totalBudgetCap, beforeCap)

        let floorReply = store.applyAIBudgetChatAdjustment("Protect a $45k cash floor")
        XCTAssertTrue(floorReply.contains("45,000"))
        XCTAssertEqual(store.cushionTarget, 45000)

        let grocReply = store.applyAIBudgetChatAdjustment("Groceries should be $1,800")
        XCTAssertTrue(grocReply.contains("1,800"))
        XCTAssertEqual(store.categories.first(where: { $0.id == "groceries" })?.cap, 1800)
    }
}

private extension RecurringBill {
    var providerOrName: String { merchant }
}
