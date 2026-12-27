import SwiftUI

/// Proactive Household Alerts Center — pulls parents back in with actionable bill, budget, return, and savings alerts.
struct AlertsCenterView: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var showHuluSheet: Bool
    @Binding var callTarget: CallSheetTarget?

    var body: some View {
        @Bindable var bindable = store
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Recurring habit trigger: Monday 8 AM Money Pulse
                    PennyCard(padding: 14, tintBorder: store.mondayPulseEnabled) {
                        Toggle(isOn: Binding(
                            get: { store.mondayPulseEnabled },
                            set: { store.setMondayPulseEnabled($0) }
                        )) {
                            HStack(spacing: 11) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(PennyPalette.spruceTint)
                                    Image(systemName: "bell.badge.fill")
                                        .font(.system(size: 16))
                                        .foregroundStyle(PennyPalette.spruce)
                                }
                                .frame(width: 36, height: 36)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Monday 8 AM Money Pulse")
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundStyle(PennyPalette.ink)
                                    Text(store.mondayPulseEnabled ? "Active · Weekly pace, bills & savings" : "Paused · Turn on weekly check-ins")
                                        .font(.system(size: 12))
                                        .foregroundStyle(PennyPalette.inkSecondary)
                                }
                            }
                        }
                        .tint(PennyPalette.spruce)
                        .accessibilityIdentifier("toggle-monday-pulse")
                    }

                    HStack {
                        Text("NEEDS ACTION (\(store.activeAlerts.count))")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.6)
                            .foregroundStyle(PennyPalette.inkSecondary)
                        Spacer()
                        if !store.activeAlerts.isEmpty {
                            Button("Clear all") {
                                withAnimation { store.dismissAllAlerts() }
                            }
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(PennyPalette.spruce)
                        }
                    }
                    .padding(.horizontal, 4)

                    if store.activeAlerts.isEmpty {
                        PennyCard(padding: 24) {
                            VStack(spacing: 8) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 30))
                                    .foregroundStyle(PennyPalette.spruce)
                                Text("All caught up")
                                    .font(.system(size: 17, weight: .bold))
                                Text("Penny will alert you if a utility spikes, a return closes, or spending runs hot.")
                                    .font(.system(size: 13))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(PennyPalette.inkSecondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        ForEach(store.activeAlerts) { alert in
                            alertCard(alert)
                        }
                    }
                }
                .padding(18)
            }
            .background(PennyPalette.canvasBase.ignoresSafeArea())
            .navigationTitle("Alerts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(PennyPalette.spruce)
                }
            }
        }
    }

    private func alertCard(_ alert: HouseholdAlert) -> some View {
        PennyCard(padding: 14) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top, spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(alert.severity.bg)
                        Image(systemName: alert.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(alert.severity.fg)
                    }
                    .frame(width: 34, height: 34)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(alert.title)
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(PennyPalette.ink)
                            Spacer()
                            Text(alert.badge)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(alert.severity.fg)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(alert.severity.bg))
                        }
                        Text(alert.detail)
                            .font(.system(size: 12.5))
                            .foregroundStyle(PennyPalette.inkSecondary)
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        handleAlertAction(alert)
                    } label: {
                        Text(alert.actionLabel)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(PennyPalette.spruce))
                    }
                    .accessibilityIdentifier("alert-action-\(alert.id)")

                    Button("Dismiss") {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            store.dismissAlert(alert.id)
                        }
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(PennyPalette.inkSecondary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(PennyPalette.surfaceSubtle))

                    Spacer()
                }
            }
        }
    }

    private func handleAlertAction(_ alert: HouseholdAlert) {
        switch alert.kind {
        case .overBudget(let catId):
            store.adjustCategoryCap(id: catId, delta: 100)
            store.dismissAlert(alert.id)
        case .utilityDue:
            store.scheduleUtilityReminder()
            store.dismissAlert(alert.id)
        case .subscriptionLeak:
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                showHuluSheet = true
            }
        case .negotiateSavings:
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                callTarget = CallSheetTarget(merchant: "Xfinity Fiber", logoAsset: "xfinity", mode: .negotiate)
            }
        case .returnDeadline:
            store.scheduleREIReminder()
            store.dismissAlert(alert.id)
        }
    }
}
