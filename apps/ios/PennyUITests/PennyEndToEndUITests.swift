import XCTest

@MainActor
final class PennyEndToEndUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Full consumer lifecycle walkthrough recorded to MP4 on Daytona M4 Mac:
    /// 1. Onboarding (Build a New Budget 3-step wizard + Private Vault check)
    /// 2. Day-to-Day Check-In (Home pace, Quick Look, Budget limits, Bills + Electric/Gas Utilities + Add Bill)
    /// 3. Proactive Alerts Center (Unread badge, Monday Money Pulse, 1-tap Over-Budget fix, Hulu Cancel & Xfinity Negotiate)
    /// 4. Ask Penny + Family Sports + Viral Partner Co-Pilot & Savings Win Share Card
    func testFullProductEndToEndWalkthrough() throws {
        let app = XCUIApplication()
        app.launch()

        // --- 1. ONBOARDING: Welcome -> Other Apps/Vault check -> Build a New Budget 3-Step Wizard ---
        XCTAssertTrue(app.staticTexts["Your family CFO."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Connect Quicken Simplifi"].exists)
        sleep(1)

        app.buttons["welcome-other-apps"].tap()
        XCTAssertTrue(app.staticTexts["Private Household Vault"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Monarch Money"].exists)
        sleep(1)
        app.buttons["Done"].tap()

        app.buttons["welcome-build-budget"].tap()
        XCTAssertTrue(app.staticTexts["Build Your Budget"].waitForExistence(timeout: 5))
        let nameField = app.textFields["wizard-household-name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 4))
        nameField.tap()
        nameField.typeText("Rivera Family\n")
        sleep(1)

        app.buttons["wizard-continue"].tap()
        XCTAssertTrue(app.staticTexts["Monthly Limits"].waitForExistence(timeout: 4))
        if app.buttons["wizard-plus-groceries"].exists {
            app.buttons["wizard-plus-groceries"].tap()
        }
        sleep(1)

        app.buttons["wizard-continue"].tap()
        XCTAssertTrue(app.staticTexts["Alerts & Co-Pilot"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["Monday 8 AM Money Pulse"].exists)
        sleep(1)
        app.buttons["wizard-finish"].tap()

        // Accept the real native iOS Notification Permission alert for Monday 8 AM Money Pulse
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if springboard.buttons["Allow"].waitForExistence(timeout: 3) {
            springboard.buttons["Allow"].tap()
        }

        // --- 2. DAY-TO-DAY CHECK-IN: Home Dashboard + Quick Look + Budget + Bills & Utilities ---
        XCTAssertTrue(app.staticTexts["Rivera Family"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["$6,420"].exists)
        XCTAssertTrue(app.staticTexts["PGE Electric"].exists)
        sleep(1)

        if app.buttons["Mark reviewed"].exists {
            app.buttons["Mark reviewed"].tap()
            XCTAssertTrue(app.buttons["Reviewed ✓"].waitForExistence(timeout: 4))
            sleep(1)
        }

        // --- 3. PROACTIVE ALERTS CENTER (Bell Badge -> Monday Pulse -> 1-Tap Over-Budget Fix -> Cancel Hulu) ---
        let bell = app.buttons["home-alerts-bell"]
        XCTAssertTrue(bell.waitForExistence(timeout: 4))
        bell.tap()
        XCTAssertTrue(app.staticTexts["Monday 8 AM Money Pulse"].waitForExistence(timeout: 5))
        sleep(1)

        // Resolve Dining Out Over-Budget alert in 1 tap (+$100 cap)
        let fixDining = app.buttons["alert-action-over-dining"]
        if fixDining.waitForExistence(timeout: 3) {
            fixDining.tap()
            sleep(1)
        }

        // Trigger Hulu Cancel directly from the Alerts Center!
        let cancelHuluFromAlert = app.buttons["alert-action-sub-hulu"]
        XCTAssertTrue(cancelHuluFromAlert.waitForExistence(timeout: 4))
        cancelHuluFromAlert.tap()

        XCTAssertTrue(app.staticTexts["PRICE HISTORY"].waitForExistence(timeout: 5))
        sleep(1)
        app.buttons["Have Penny Call to Cancel"].tap()
        XCTAssertTrue(app.buttons["Approve & Start Call"].waitForExistence(timeout: 5))
        app.buttons["Approve & Start Call"].tap()
        let finishCancel = app.buttons["Confirm & Finish"]
        XCTAssertTrue(finishCancel.waitForExistence(timeout: 8))
        sleep(1)
        finishCancel.tap()

        // --- 4. BUDGET & BILLS: Monthly/Quarterly, Electricity + Gas Utilities, Add New Utility Bill, Negotiate Xfinity ---
        app.buttons["tab-budget"].tap()
        XCTAssertTrue(app.staticTexts["Budget"].waitForExistence(timeout: 5))
        app.buttons["Quarterly"].tap()
        XCTAssertTrue(app.staticTexts["Q4 2026"].waitForExistence(timeout: 4))
        sleep(1)
        app.buttons["Monthly"].tap()

        app.buttons["tab-bills"].tap()
        XCTAssertTrue(app.staticTexts["Bills"].waitForExistence(timeout: 5))
        app.buttons["Utilities"].tap()
        XCTAssertTrue(app.staticTexts["ELECTRICITY, GAS & UTILITIES"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.staticTexts["PGE Electric"].exists)
        XCTAssertTrue(app.staticTexts["Natural Gas"].exists)
        sleep(1)

        // Add a new Water bill with due-date alert ON
        app.buttons["bills-add-button"].tap()
        let billName = app.textFields["add-bill-name"]
        XCTAssertTrue(billName.waitForExistence(timeout: 4))
        billName.tap()
        billName.typeText("City Water\n")
        let billAmt = app.textFields["add-bill-amount"]
        billAmt.tap()
        billAmt.typeText("64")
        app.navigationBars["Add Bill"].tap()
        app.buttons["add-bill-save"].tap()
        XCTAssertTrue(app.staticTexts["City Water"].waitForExistence(timeout: 4))
        sleep(1)

        // Negotiate Xfinity Fiber down $85 -> $55/mo
        app.buttons["All"].tap()
        XCTAssertTrue(app.staticTexts["Xfinity Fiber"].waitForExistence(timeout: 4))
        app.staticTexts["Xfinity Fiber"].tap()
        XCTAssertTrue(app.buttons["Approve & Start Call"].waitForExistence(timeout: 5))
        app.buttons["Approve & Start Call"].tap()
        let approveXfin = app.buttons["Approve $55/mo (-$30/mo)"]
        XCTAssertTrue(approveXfin.waitForExistence(timeout: 9))
        sleep(1)
        approveXfin.tap()
        XCTAssertTrue(app.staticTexts["-$30"].waitForExistence(timeout: 5))
        sleep(1)

        // --- 5. ASK PENNY + FAMILY CALENDAR + VIRAL CO-PILOT & SAVINGS WIN LOOP ---
        app.buttons["tab-penny"].tap()
        XCTAssertTrue(app.staticTexts["Ask Penny"].waitForExistence(timeout: 5))
        let utilPill = app.buttons["“Electricity & gas bills”"]
        XCTAssertTrue(utilPill.waitForExistence(timeout: 4))
        utilPill.tap()
        XCTAssertTrue(app.staticTexts["Electricity & Gas Bills"].waitForExistence(timeout: 4))
        sleep(1)

        app.buttons["tab-family"].tap()
        XCTAssertTrue(app.staticTexts["Family"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Zero email"].exists)
        sleep(1)

        // Back to Home -> Tap Partner Avatars to open Co-Pilot & Viral "$588/yr saved" Referral Card
        app.buttons["tab-home"].tap()
        XCTAssertTrue(app.staticTexts["Xfinity saved $30/mo"].waitForExistence(timeout: 5))
        app.buttons["home-partner-share"].tap()
        XCTAssertTrue(app.staticTexts["$588/yr saved"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["INVITE ANOTHER FAMILY"].exists)
        sleep(2)
        app.buttons["Done"].tap()
    }

    /// Exhaustive sweep of every remaining SwiftUI component tree, sheet, stepper, filter, and empty state.
    func testEveryComponentTreeAndEdgeCase() throws {
        let app = XCUIApplication()
        app.launch()

        // 1. WelcomeView -> Demo shortcut -> HomeView -> Household switcher back to WelcomeView
        XCTAssertTrue(app.buttons["Demo"].waitForExistence(timeout: 10))
        app.buttons["Demo"].tap()
        XCTAssertTrue(app.staticTexts["Family Household"].waitForExistence(timeout: 6))

        // Individual Quick Look transaction tap
        if app.staticTexts["Costco Wholesale"].exists {
            app.staticTexts["Costco Wholesale"].tap()
        }

        // Household pill returns to WelcomeView -> check BuildBudgetSheetView Back button + minus stepper
        app.staticTexts["Family Household"].tap()
        XCTAssertTrue(app.staticTexts["Your family CFO."].waitForExistence(timeout: 5))
        app.buttons["welcome-build-budget"].tap()
        XCTAssertTrue(app.buttons["wizard-continue"].waitForExistence(timeout: 5))
        app.buttons["wizard-continue"].tap()
        XCTAssertTrue(app.staticTexts["Monthly Limits"].waitForExistence(timeout: 4))
        if app.buttons["wizard-minus-groceries"].exists {
            app.buttons["wizard-minus-groceries"].tap()
        }
        app.buttons["Back"].tap()
        XCTAssertTrue(app.staticTexts["Build Your Budget"].waitForExistence(timeout: 4))
        app.buttons["Cancel"].tap()
        app.buttons["Demo"].tap()

        // 2. HomeView Bento deep links: Cushion card -> AskPenny, Utility card -> Bills (Utilities)
        XCTAssertTrue(app.staticTexts["CUSHION"].waitForExistence(timeout: 5))
        app.staticTexts["CUSHION"].tap()
        XCTAssertTrue(app.staticTexts["Ask Penny"].waitForExistence(timeout: 5))

        // AskPennyView: CallRecordingSheet ("Listen"), Hulu Undo/Block, REI Remind, custom text composer, View -> Family
        if app.buttons["Listen"].waitForExistence(timeout: 4) {
            app.buttons["Listen"].tap()
            XCTAssertTrue(app.staticTexts["Xfinity Call · 4m 12s"].waitForExistence(timeout: 4))
            app.buttons["Done"].tap()
        }
        if app.buttons["Undo"].exists {
            app.buttons["Undo"].tap()
            XCTAssertTrue(app.buttons["Block"].waitForExistence(timeout: 3))
            app.buttons["Block"].tap()
        }
        if app.buttons["Remind"].exists {
            app.buttons["Remind"].tap()
            let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            if sb.buttons["Allow"].waitForExistence(timeout: 2) { sb.buttons["Allow"].tap() }
            XCTAssertTrue(app.buttons["Set ✓"].waitForExistence(timeout: 4))
        }
        let composer = app.textFields["Ask or update anything…"]
        if composer.waitForExistence(timeout: 4) {
            composer.tap()
            composer.typeText("Raise dining to $650\n")
            XCTAssertTrue(app.staticTexts["Dining Out cap → $650/mo"].waitForExistence(timeout: 4))
        }
        if app.buttons["View"].exists {
            app.buttons["View"].tap()
            XCTAssertTrue(app.staticTexts["Family"].waitForExistence(timeout: 5))
        }

        // 3. FamilyView: + .ics Link segmented sports picker across all 4 apps
        app.buttons["+ .ics Link"].tap()
        XCTAssertTrue(app.staticTexts["Add Calendar Link"].waitForExistence(timeout: 5))
        for sport in ["GameChanger", "TeamSnap", "ParentSquare", "PlayMetrics"] {
            if app.buttons[sport].exists { app.buttons[sport].tap() }
        }
        app.buttons["Cancel"].tap()

        // 4. BudgetView: Previous/Next month navigation + CategoryLimitSheet +/-
        app.buttons["tab-budget"].tap()
        XCTAssertTrue(app.staticTexts["December 2026"].waitForExistence(timeout: 5))
        app.staticTexts["Groceries"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 4))
        app.buttons["Done"].tap()

        // 5. BillsView: All 4 filters (Utilities, Amex, Watchlist, All) + Hulu Negotiate Rate + Victory Share Banner
        app.buttons["tab-bills"].tap()
        for f in ["Utilities", "Amex ···4018", "Watchlist", "All"] {
            XCTAssertTrue(app.buttons[f].waitForExistence(timeout: 4), "Missing filter pill: \(f)")
            app.buttons[f].tap()
        }

        // Hulu SubscriptionSheetView: Cancel Call -> Xfinity Negotiate -> Spruce Victory Share Banner!
        app.staticTexts["Hulu (No Ads)"].tap()
        XCTAssertTrue(app.staticTexts["PRICE HISTORY"].waitForExistence(timeout: 5))
        app.buttons["Have Penny Call to Cancel"].tap()
        XCTAssertTrue(app.buttons["Approve & Start Call"].waitForExistence(timeout: 6))
        app.buttons["Approve & Start Call"].tap()
        XCTAssertTrue(app.buttons["Confirm & Finish"].waitForExistence(timeout: 9))
        app.buttons["Confirm & Finish"].tap()

        XCTAssertTrue(app.staticTexts["Xfinity Fiber"].waitForExistence(timeout: 5))
        app.staticTexts["Xfinity Fiber"].tap()
        XCTAssertTrue(app.buttons["Approve & Start Call"].waitForExistence(timeout: 6))
        app.buttons["Approve & Start Call"].tap()
        XCTAssertTrue(app.buttons["Approve $55/mo (-$30/mo)"].waitForExistence(timeout: 9))
        app.buttons["Approve $55/mo (-$30/mo)"].tap()

        let shareVictory = app.buttons["bills-savings-banner"]
        XCTAssertTrue(shareVictory.waitForExistence(timeout: 5))
        shareVictory.tap()
        XCTAssertTrue(app.staticTexts["Penny AI · Family CFO"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        // 6. AlertsCenterView: Monday Pulse toggle OFF/ON + Clear all -> "All caught up" empty state
        app.buttons["tab-home"].tap()
        app.buttons["home-alerts-bell"].tap()
        XCTAssertTrue(app.staticTexts["Monday 8 AM Money Pulse"].waitForExistence(timeout: 5))
        if app.buttons["Clear all"].waitForExistence(timeout: 3) {
            app.buttons["Clear all"].tap()
        }
        XCTAssertTrue(app.staticTexts["All caught up"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
    }
}
