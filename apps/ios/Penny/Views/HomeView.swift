import SwiftUI

struct HomeView: View {
    @Environment(HouseholdStore.self) private var store
    @Binding var showHuluSheet: Bool
    @Binding var callTarget: CallSheetTarget?

    @State private var scrubbedDay: Int? = nil
    @State private var hapticTick = 0
    @State private var showAlertsSheet = false
    @State private var showPartnerShareSheet = false

    // December cumulative daily spend samples (days 1..26)
    private let dailySpend: [Double] = [
        210, 490, 740, 1020, 1290, 1620, 1890, 2140, 2380, 2610,
        2940, 3220, 3490, 3760, 4050, 4290, 4560, 4810, 5040, 5310,
        5520, 5780, 5960, 6150, 6290, 6420
    ]

    private var displayedSpend: Double {
        if let day = scrubbedDay, day >= 1, day <= dailySpend.count {
            return dailySpend[day - 1]
        }
        return 6420
    }

    private var displayedDayLabel: String {
        if let day = scrubbedDay { return "Dec \(day)" }
        return "in Dec"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                headerBar

                // Ultra-clean 1-line Penny action card (low text!)
                pennyPromptCard

                // Sculptural tactile Spending Pace Card with haptic scrubbing
                spendingPaceCard

                // Needs a Quick Look
                quickLookSection

                // Compact Bottom Bento
                bottomBento
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 118)
        }
        .sensoryFeedback(.selection, trigger: hapticTick)
        .sheet(isPresented: $showAlertsSheet) {
            AlertsCenterView(showHuluSheet: $showHuluSheet, callTarget: $callTarget)
                .presentationDetents([.large])
                .presentationCornerRadius(32)
        }
        .sheet(isPresented: $showPartnerShareSheet) {
            PartnerShareView()
                .presentationDetents([.large])
                .presentationCornerRadius(32)
        }
    }

    private var headerBar: some View {
        HStack {
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    store.hasCompletedOnboarding = false
                }
            } label: {
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(PennyPalette.spruce)
                        PennyBrandMark().fill(.white).frame(width: 15, height: 15)
                    }
                    .frame(width: 26, height: 26)
                    Text(store.familyDisplayName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PennyPalette.ink)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
                .padding(.leading, 5)
                .padding(.trailing, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.9)))
                .overlay(Capsule().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    showPartnerShareSheet = true
                } label: {
                    HStack(spacing: 3) {
                        ForEach(Array(store.partnerInitials.enumerated()), id: \.offset) { idx, initial in
                            avatar(initial, color: idx == 0 ? PennyPalette.spruce : PennyPalette.cobalt)
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(Color.white.opacity(0.9)))
                    .overlay(Capsule().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                }
                .accessibilityIdentifier("home-partner-share")

                Button {
                    showAlertsSheet = true
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: store.activeAlerts.isEmpty ? "bell" : "bell.badge")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(PennyPalette.ink)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.9)))
                            .overlay(Circle().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                        if !store.activeAlerts.isEmpty {
                            Text("\(store.activeAlerts.count)")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(minWidth: 16, minHeight: 16)
                                .background(Circle().fill(PennyPalette.coralRed))
                                .offset(x: 3, y: -3)
                        }
                    }
                }
                .accessibilityIdentifier("home-alerts-bell")
            }
        }
    }

    private func avatar(_ initial: String, color: Color) -> some View {
        Text(initial)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 23, height: 23)
            .background(Circle().fill(color))
    }

    private var pennyPromptCard: some View {
        PennyCard(padding: 14, tintBorder: true) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(PennyPalette.spruce)
                        PennyBrandMark().fill(.white).frame(width: 14, height: 14)
                    }
                    .frame(width: 24, height: 24)

                    Text(store.xfinityNegotiated ? "Xfinity saved $30/mo" : "Save $30/mo on Xfinity?")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PennyPalette.ink)

                    Spacer()

                    Button {
                        store.activeTab = .penny
                    } label: {
                        Image(systemName: "waveform")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(PennyPalette.spruce))
                    }
                    .accessibilityLabel("Talk to Penny")
                }

                HStack(spacing: 8) {
                    Button {
                        callTarget = CallSheetTarget(merchant: "Xfinity Fiber", logoAsset: "xfinity", mode: .negotiate)
                    } label: {
                        Label(store.xfinityNegotiated ? "Locked $55/mo" : "Call Xfinity", systemImage: store.xfinityNegotiated ? "checkmark.circle.fill" : "phone.arrow.up.right")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(PennyPalette.spruce)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(PennyPalette.spruceTint))
                    }

                    Button {
                        showHuluSheet = true
                    } label: {
                        Label(store.huluCanceled ? "Hulu canceled" : "Block Hulu · $18.99", systemImage: "checkmark.shield")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(PennyPalette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(PennyPalette.surfaceSubtle))
                            .overlay(Capsule().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                    }

                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var spendingPaceCard: some View {
        PennyCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("$\(Int(displayedSpend).formatted())")
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PennyPalette.ink)
                                .contentTransition(.numericText())
                            Text(displayedDayLabel)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(PennyPalette.inkSecondary)
                        }
                        Text("$6,890 last month")
                            .font(.system(size: 12.5))
                            .foregroundStyle(PennyPalette.inkMuted)
                    }
                    Spacer()
                    HStack(spacing: 5) {
                        Circle().fill(PennyPalette.spruce).frame(width: 6, height: 6)
                        Text("$470 under")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(PennyPalette.spruce)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(PennyPalette.spruceTint))
                }

                // Tactile interactive Canvas chart
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let maxVal: Double = 8800
                    let activeCount = dailySpend.count
                    let activeDay = scrubbedDay ?? activeCount

                    ZStack(alignment: .topTrailing) {
                        Text("$8,500 cap")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(PennyPalette.inkMuted)
                            .padding(.top, 2)

                        Canvas { ctx, size in
                            // Ideal budget cap dashed diagonal
                            var capLine = Path()
                            capLine.move(to: CGPoint(x: 0, y: size.height - 6))
                            capLine.addLine(to: CGPoint(x: size.width, y: 12))
                            ctx.stroke(capLine, with: .color(PennyPalette.inkMuted.opacity(0.45)), style: StrokeStyle(lineWidth: 1.4, dash: [4, 4]))

                            // Spend curve
                            func pointForDay(_ d: Int) -> CGPoint {
                                let x = size.width * CGFloat(d - 1) / 30.0
                                let frac = dailySpend[d - 1] / maxVal
                                let y = (size.height - 6) - CGFloat(frac) * (size.height - 18)
                                return CGPoint(x: x, y: y)
                            }

                            var curve = Path()
                            curve.move(to: pointForDay(1))
                            for d in 2...activeCount {
                                curve.addLine(to: pointForDay(d))
                            }

                            var area = curve
                            let lastPt = pointForDay(activeCount)
                            area.addLine(to: CGPoint(x: lastPt.x, y: size.height - 4))
                            area.addLine(to: CGPoint(x: 0, y: size.height - 4))
                            area.closeSubpath()

                            ctx.fill(
                                area,
                                with: .linearGradient(
                                    Gradient(colors: [PennyPalette.spruce.opacity(0.18), PennyPalette.spruce.opacity(0.01)]),
                                    startPoint: CGPoint(x: 0, y: 14),
                                    endPoint: CGPoint(x: 0, y: size.height)
                                )
                            )
                            ctx.stroke(curve, with: .color(PennyPalette.spruce), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))

                            let focusPt = pointForDay(activeDay)
                            let haloRect = CGRect(x: focusPt.x - 9, y: focusPt.y - 9, width: 18, height: 18)
                            ctx.fill(Path(ellipseIn: haloRect), with: .color(PennyPalette.spruce.opacity(0.18)))
                            let dotRect = CGRect(x: focusPt.x - 4.5, y: focusPt.y - 4.5, width: 9, height: 9)
                            ctx.fill(Path(ellipseIn: dotRect), with: .color(PennyPalette.spruce))
                            ctx.stroke(Path(ellipseIn: dotRect), with: .color(.white), lineWidth: 2)
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let ratio = max(0, min(1, value.location.x / max(1, w)))
                                let day = max(1, min(activeCount, Int((ratio * 30.0).rounded()) + 1))
                                if scrubbedDay != day {
                                    scrubbedDay = day
                                    hapticTick += 1
                                }
                            }
                            .onEnded { _ in
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    scrubbedDay = nil
                                }
                            }
                    )
                    .onTapGesture {
                        store.activeTab = .budget
                    }
                }
                .frame(height: 76)

                HStack {
                    Text("Dec 1")
                    Spacer()
                    Text("Dec 15")
                    Spacer()
                    Text("Dec 31")
                }
                .font(.system(size: 11))
                .foregroundStyle(PennyPalette.inkMuted)
            }
        }
    }

    private var quickLookSection: some View {
        VStack(spacing: 8) {
            HStack {
                Text("QUICK LOOK")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(PennyPalette.inkSecondary)
                Spacer()
                Button(store.transactions.allSatisfy(\.reviewed) ? "Reviewed ✓" : "Mark reviewed") {
                    store.markAllReviewed()
                    hapticTick += 1
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(PennyPalette.spruce)
            }
            .padding(.horizontal, 4)

            PennyCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(store.transactions.enumerated()), id: \.element.id) { idx, tx in
                        if idx > 0 { Divider().padding(.leading, 60) }
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                store.toggleReviewed(tx.id)
                            }
                            hapticTick += 1
                        } label: {
                            HStack(spacing: 12) {
                                BrandLogoView(kind: .asset(tx.logoAsset), size: 36, cornerRadius: 10)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tx.merchant)
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(PennyPalette.ink)
                                    Text(tx.subtitle)
                                        .font(.system(size: 12))
                                        .foregroundStyle(PennyPalette.inkSecondary)
                                }
                                Spacer()
                                Text(String(format: "$%.2f", tx.amount))
                                    .font(.system(size: 15, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(PennyPalette.ink)
                                if tx.reviewed {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 15))
                                        .foregroundStyle(PennyPalette.spruce)
                                } else {
                                    Circle()
                                        .fill(PennyPalette.cobalt)
                                        .frame(width: 7, height: 7)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .opacity(tx.reviewed ? 0.58 : 1.0)
                        }
                    }
                }
            }
        }
    }

    private var bottomBento: some View {
        HStack(spacing: 11) {
            let nextUtility = store.nextUpcomingUtilityBill
            Button {
                store.billsFilter = .utilities
                store.activeTab = .bills
            } label: {
                PennyCard(padding: 13) {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text(nextUtility.dueLabel.uppercased())
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(PennyPalette.amberAccent)
                            Spacer()
                            Text("$\(Int(nextUtility.amount.rounded()))")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PennyPalette.ink)
                        }
                        HStack(spacing: 8) {
                            BrandLogoView(kind: nextUtility.logo, size: 22, cornerRadius: 6)
                            Text(nextUtility.merchant)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(PennyPalette.ink)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Button {
                store.activeTab = .penny
            } label: {
                PennyCard(padding: 13) {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text("CUSHION")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(PennyPalette.inkSecondary)
                            Spacer()
                            Text("\(store.cushionPercent)%")
                                .font(.system(size: 12, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(PennyPalette.spruce)
                        }
                        Text("$\(Int(store.currentCushion).formatted()) / $40k")
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PennyPalette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(PennyPalette.hairline)
                                Capsule()
                                    .fill(PennyPalette.spruce)
                                    .frame(width: g.size.width * CGFloat(store.cushionPercent) / 100.0)
                            }
                        }
                        .frame(height: 6)
                    }
                }
            }
        }
    }
}
