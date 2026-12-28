import SwiftUI

/// AI-First Conversational Budget Setup — ZERO sliders, ZERO spreadsheets.
/// Penny AI analyzes real spending/income, proposes the family budget automatically,
/// and lets parents tweak anything via natural chat or 1-tap prompts.
struct BuildBudgetSheetView: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var chatDraft = ""
    @State private var mondayPulse = true
    @State private var conversation: [(user: String?, penny: String)] = [
        (
            nil,
            "I analyzed your trailing spending ($6,420/mo) and built an $8,500/mo family budget with a $40,000 safety floor. I also spotted $588/yr in quick savings (Xfinity -$30/mo, Hulu -$19/mo). Want me to tighten anything, or approve as-is?"
        )
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 14) {
                            // Penny's Auto-Built Plan Summary (derived from real data — zero sliders!)
                            PennyCard(padding: 15, tintBorder: true) {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack(spacing: 9) {
                                        PennyEmblemBadge(size: 30, cornerRadius: 9)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text("Penny AI · Recommended Budget")
                                                .font(.system(size: 14.5, weight: .bold))
                                                .foregroundStyle(PennyPalette.ink)
                                            Text(store.connectedProvider != nil || store.vaultConnected ? "Built from your live transactions" : "Built from trailing household spending")
                                                .font(.system(size: 12))
                                                .foregroundStyle(PennyPalette.spruce)
                                        }
                                        Spacer()
                                    }

                                    HStack(spacing: 10) {
                                        metricTile(title: "MONTHLY PLAN", value: "$\(Int(store.totalBudgetCap).formatted())", accent: PennyPalette.spruce)
                                        metricTile(title: "CASH FLOOR", value: "$\(Int(store.cushionTarget / 1000))k", accent: PennyPalette.ink)
                                        metricTile(title: "SAVINGS FOUND", value: "+$588/yr", accent: PennyPalette.spruce)
                                    }

                                    Divider()

                                    // Compact AI-assigned category plan (read-only clarity, tweak via chat!)
                                    VStack(spacing: 7) {
                                        ForEach(store.categories.prefix(5)) { cat in
                                            HStack(spacing: 8) {
                                                Image(systemName: cat.symbol)
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(cat.color)
                                                    .frame(width: 20)
                                                Text(cat.name)
                                                    .font(.system(size: 13.5, weight: .medium))
                                                    .foregroundStyle(PennyPalette.ink)
                                                Spacer()
                                                Text("$\(Int(cat.cap).formatted())/mo")
                                                    .font(.system(size: 13.5, weight: .bold))
                                                    .monospacedDigit()
                                                    .foregroundStyle(PennyPalette.ink)
                                            }
                                        }
                                    }
                                }
                            }

                            // Conversational AI Thread (Zero Sliders — just tell Penny what you want)
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(Array(conversation.enumerated()), id: \.offset) { idx, turn in
                                    if let u = turn.user {
                                        HStack {
                                            Spacer(minLength: 44)
                                            Text(u)
                                                .font(.system(size: 13.5))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 13)
                                                .padding(.vertical, 9)
                                                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(PennyPalette.spruce))
                                        }
                                    }
                                    HStack(alignment: .top, spacing: 8) {
                                        ZStack {
                                            Circle().fill(PennyPalette.spruceTint)
                                            PennyBrandMark().fill(PennyPalette.spruce).frame(width: 12, height: 12)
                                        }
                                        .frame(width: 22, height: 22)
                                        .padding(.top, 2)

                                        Text(turn.penny)
                                            .font(.system(size: 13.5))
                                            .foregroundStyle(PennyPalette.ink)
                                            .padding(12)
                                            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(.white))
                                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                                    }
                                    .id(idx)
                                }
                            }

                            // 1-Tap Conversational Adjustment Pills
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    quickChip("Trim $500/mo to save faster")
                                    quickChip("Groceries should be $1,800")
                                    quickChip("Raise dining to $600")
                                    quickChip("Protect a $45k cash floor")
                                }
                            }

                            // Weekly Money Pulse opt-in
                            PennyCard(padding: 13) {
                                Toggle(isOn: $mondayPulse) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Monday 8 AM Money Pulse & Alerts")
                                            .font(.system(size: 14, weight: .semibold))
                                        Text("Penny watches spending pace, utility spikes & leaks automatically.")
                                            .font(.system(size: 12))
                                            .foregroundStyle(PennyPalette.inkSecondary)
                                    }
                                }
                                .tint(PennyPalette.spruce)
                            }
                        }
                        .padding(18)
                    }
                    .onChange(of: conversation.count) { _, _ in
                        withAnimation { proxy.scrollTo(conversation.count - 1, anchor: .bottom) }
                    }
                }

                // Bottom Chat Input + Approve Penny's Plan CTA
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        TextField("Tell Penny how to adjust your budget…", text: $chatDraft)
                            .font(.system(size: 14.5))
                            .submitLabel(.send)
                            .onSubmit { sendAdjustment() }
                            .accessibilityIdentifier("ai-budget-chat-input")

                        Button {
                            sendAdjustment()
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(chatDraft.trimmingCharacters(in: .whitespaces).isEmpty ? PennyPalette.inkMuted : PennyPalette.spruce))
                        }
                        .disabled(chatDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.leading, 14)
                    .padding(.trailing, 6)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white))
                    .overlay(Capsule().strokeBorder(PennyPalette.hairline, lineWidth: 1))

                    Button {
                        store.approveAIBudgetPlan(mondayPulseEnabled: mondayPulse)
                        dismiss()
                    } label: {
                        Label("Approve Penny's Plan", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(PennyPrimaryButtonStyle())
                    .accessibilityIdentifier("ai-budget-approve")
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 16)
                .background(.ultraThinMaterial)
            }
            .background(PennyPalette.canvasBase.ignoresSafeArea())
            .navigationTitle("Penny Builds Your Budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
            }
        }
    }

    private func metricTile(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(PennyPalette.inkMuted)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(PennyPalette.surfaceSubtle))
    }

    private func quickChip(_ text: String) -> some View {
        Button {
            applyPrompt(text)
        } label: {
            Text(text)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(PennyPalette.spruce)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(.white))
                .overlay(Capsule().strokeBorder(PennyPalette.spruceBorder, lineWidth: 1))
        }
    }

    private func sendAdjustment() {
        let trimmed = chatDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        chatDraft = ""
        applyPrompt(trimmed)
    }

    private func applyPrompt(_ text: String) {
        let reply = store.applyAIBudgetChatAdjustment(text)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            conversation.append((user: text, penny: reply))
        }
    }
}
