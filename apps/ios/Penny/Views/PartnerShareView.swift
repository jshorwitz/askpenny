import SwiftUI

/// Family Co-Pilot Sync & Savings Win Viral Loop Sheet —
/// turns Penny into a 2-player household habit and natural word-of-mouth referral when Penny saves money.
struct PartnerShareView: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Sculptural Spruce "Savings Win" viral brag card (zero private numbers leaked)
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            HStack(spacing: 8) {
                                PennyEmblemBadge(size: 32, cornerRadius: 9)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Penny AI · Family CFO")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.white)
                                    Text("askpenny.bot")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.75))
                                }
                            }
                            Spacer()
                            Text("ZERO SPREADSHEETS")
                                .font(.system(size: 9.5, weight: .bold))
                                .tracking(0.5)
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(.white.opacity(0.16)))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("$\(store.annualizedSavingsWin)/yr saved")
                                .font(.system(size: 34, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                            Text("Bills negotiated, unused subs canceled & kids' sports synced automatically.")
                                .font(.system(size: 13.5))
                                .foregroundStyle(.white.opacity(0.86))
                        }

                        HStack(spacing: 8) {
                            winPill("Xfinity -$30/mo")
                            winPill("Hulu -$19/mo")
                            winPill("Zero email")
                        }
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.125, green: 0.490, blue: 0.376),
                                        PennyPalette.spruce,
                                        PennyPalette.spruceDeep
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .shadow(color: PennyPalette.spruce.opacity(0.30), radius: 18, x: 0, y: 10)
                    )

                    // 2-Player Partner Co-Pilot Loop
                    PennyCard(padding: 16, tintBorder: true) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 10) {
                                HStack(spacing: 3) {
                                    ForEach(Array(store.partnerInitials.enumerated()), id: \.offset) { idx, initial in
                                        Text(initial)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 28, height: 28)
                                            .background(Circle().fill(idx == 0 ? PennyPalette.spruce : PennyPalette.cobalt))
                                    }
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Co-Pilot with \(store.partnerFirstName)")
                                        .font(.system(size: 15.5, weight: .bold))
                                        .foregroundStyle(PennyPalette.ink)
                                    Text("Both parents get Monday Money Pulse & instant win recaps.")
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(PennyPalette.inkSecondary)
                                }
                            }

                            ShareLink(item: store.partnerSummaryText) {
                                Label("Send \(store.partnerFirstName) Today's Pulse", systemImage: "paperplane.fill")
                            }
                            .buttonStyle(PennyPrimaryButtonStyle())
                            .accessibilityIdentifier("share-partner-pulse")
                        }
                    }

                    // Sideline Parent Referral Loop (Word-of-Mouth)
                    PennyCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 11) {
                            Text("INVITE ANOTHER FAMILY")
                                .font(.system(size: 10.5, weight: .bold))
                                .tracking(0.6)
                                .foregroundStyle(PennyPalette.inkMuted)

                            Text("Share your savings card with friends — never shares balances or account info.")
                                .font(.system(size: 13))
                                .foregroundStyle(PennyPalette.inkSecondary)

                            ShareLink(item: store.viralFriendReferralText) {
                                Label("Share Savings Win (askpenny.bot)", systemImage: "square.and.arrow.up")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(PennyPalette.spruce)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(PennyPalette.spruceTint))
                            }
                            .accessibilityIdentifier("share-viral-win")
                        }
                    }
                }
                .padding(18)
            }
            .background(PennyPalette.canvasBase.ignoresSafeArea())
            .navigationTitle("Partner & Share")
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

    private func winPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(.white.opacity(0.16)))
    }
}
