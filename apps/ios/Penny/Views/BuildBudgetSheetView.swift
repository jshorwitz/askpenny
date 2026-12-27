import SwiftUI

/// 3-step low-text onboarding wizard for parents building a new family budget from scratch.
struct BuildBudgetSheetView: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var step = 1
    @State private var householdName = ""
    @State private var monthlyGoal: Double = 8500
    @State private var cushionGoal: Double = 40000
    @State private var enableMondayPulse = true
    @State private var enableOverBudgetAlerts = true
    @State private var partnerName = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                // Clean progress pills
                HStack(spacing: 6) {
                    ForEach(1...3, id: \.self) { idx in
                        Capsule()
                            .fill(idx <= step ? PennyPalette.spruce : PennyPalette.hairline)
                            .frame(height: 4)
                    }
                }
                .padding(.top, 4)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        if step == 1 {
                            stepOneGoal
                        } else if step == 2 {
                            stepTwoCaps
                        } else {
                            stepThreeAlertsAndPartner
                        }
                    }
                }

                HStack(spacing: 10) {
                    if step > 1 {
                        Button("Back") {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { step -= 1 }
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PennyPalette.ink)
                        .frame(width: 88, height: 52)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 1))
                    }

                    Button {
                        if step < 3 {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { step += 1 }
                        } else {
                            finishSetup()
                        }
                    } label: {
                        Text(step < 3 ? "Continue" : "Start My Budget")
                    }
                    .buttonStyle(PennyPrimaryButtonStyle())
                    .accessibilityIdentifier(step < 3 ? "wizard-continue" : "wizard-finish")
                }
            }
            .padding(20)
            .background(PennyPalette.canvasBase.ignoresSafeArea())
            .navigationTitle(step == 1 ? "Build Your Budget" : step == 2 ? "Monthly Limits" : "Alerts & Co-Pilot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
            }
        }
    }

    private var stepOneGoal: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Set your family pace in 20 seconds — no spreadsheets.")
                .font(.system(size: 14))
                .foregroundStyle(PennyPalette.inkSecondary)

            PennyCard(padding: 15) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("HOUSEHOLD NAME")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(PennyPalette.inkMuted)
                    TextField("e.g. Rivera Family", text: $householdName)
                        .font(.system(size: 16, weight: .semibold))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
                        .accessibilityIdentifier("wizard-household-name")
                }
            }

            PennyCard(padding: 15) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("MONTHLY BUDGET TARGET")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(PennyPalette.inkMuted)
                        Spacer()
                        Text("$\(Int(monthlyGoal).formatted()) / mo")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PennyPalette.spruce)
                    }
                    Slider(value: $monthlyGoal, in: 3500...20000, step: 250)
                        .tint(PennyPalette.spruce)

                    Divider()

                    HStack {
                        Text("SAFETY CUSHION FLOOR")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(PennyPalette.inkMuted)
                        Spacer()
                        Text("$\(Int(cushionGoal).formatted())")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PennyPalette.ink)
                    }
                    Slider(value: $cushionGoal, in: 5000...100000, step: 2500)
                        .tint(PennyPalette.spruce)
                }
            }
        }
    }

    private var stepTwoCaps: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tap +/- to adjust any limit. Penny watches pace automatically.")
                .font(.system(size: 14))
                .foregroundStyle(PennyPalette.inkSecondary)

            PennyCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(store.categories.prefix(5).enumerated()), id: \.element.id) { idx, cat in
                        if idx > 0 { Divider().padding(.leading, 52) }
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(cat.tint)
                                Image(systemName: cat.symbol)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(cat.color)
                            }
                            .frame(width: 30, height: 30)

                            Text(cat.name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(PennyPalette.ink)

                            Spacer()

                            Button {
                                store.adjustCategoryCap(id: cat.id, delta: -50)
                            } label: {
                                Image(systemName: "minus")
                                    .font(.system(size: 12, weight: .bold))
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(PennyPalette.surfaceSubtle))
                            }
                            .accessibilityIdentifier("wizard-minus-\(cat.id)")

                            Text("$\(Int(cat.cap).formatted())")
                                .font(.system(size: 14, weight: .bold))
                                .monospacedDigit()
                                .frame(width: 58, alignment: .center)

                            Button {
                                store.adjustCategoryCap(id: cat.id, delta: 50)
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(PennyPalette.spruce)
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(PennyPalette.spruceTint))
                            }
                            .accessibilityIdentifier("wizard-plus-\(cat.id)")
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                    }
                }
            }
        }
    }

    private var stepThreeAlertsAndPartner: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Stay effortlessly on track — Penny texts both partners when bills spike or caps run hot.")
                .font(.system(size: 14))
                .foregroundStyle(PennyPalette.inkSecondary)

            PennyCard(padding: 15) {
                VStack(spacing: 12) {
                    Toggle(isOn: $enableMondayPulse) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Monday 8 AM Money Pulse")
                                .font(.system(size: 14.5, weight: .semibold))
                            Text("30-second recap of pace, bills & savings wins")
                                .font(.system(size: 12))
                                .foregroundStyle(PennyPalette.inkSecondary)
                        }
                    }
                    .tint(PennyPalette.spruce)

                    Divider()

                    Toggle(isOn: $enableOverBudgetAlerts) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Bill & Over-Budget Alerts")
                                .font(.system(size: 14.5, weight: .semibold))
                            Text("Flag utility spikes, unused subs & return deadlines")
                                .font(.system(size: 12))
                                .foregroundStyle(PennyPalette.inkSecondary)
                        }
                    }
                    .tint(PennyPalette.spruce)
                }
            }

            PennyCard(padding: 15, tintBorder: true) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "person.2.fill")
                            .foregroundStyle(PennyPalette.spruce)
                        Text("Budget with your partner")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                    TextField("Partner's first name (optional)", text: $partnerName)
                        .font(.system(size: 15))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))

                    ShareLink(item: store.partnerInviteText) {
                        Label("Send Co-Pilot Invite via Messages", systemImage: "paperplane.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(PennyPalette.spruce)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.spruceTint))
                    }
                }
            }
        }
    }

    private func finishSetup() {
        store.applyCustomBudgetSetup(
            householdName: householdName,
            monthlyGoal: monthlyGoal,
            cushionGoal: cushionGoal,
            partnerName: partnerName,
            mondayPulseEnabled: enableMondayPulse,
            alertsEnabled: enableOverBudgetAlerts
        )
        dismiss()
    }
}
