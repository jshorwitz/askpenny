import SwiftUI

struct AskPennyView: View {
    @Environment(HouseholdStore.self) private var store
    @State private var draft = ""
    @State private var showTranscriptSheet = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    // Header
                    HStack {
                        Text("Ask Penny")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(PennyPalette.ink)
                        Spacer()
                        HStack(spacing: 5) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 10))
                            Text("On iPhone")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(PennyPalette.spruce)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(PennyPalette.spruceTint))
                    }

                    // Live listening banner when microphone is active
                    if store.voiceService.isListening {
                        PennyCard(padding: 13, tintBorder: true) {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(PennyPalette.spruce)
                                    .frame(width: 10, height: 10)
                                    .scaleEffect(0.85 + store.voiceService.audioLevel * 0.7)
                                    .animation(.easeOut(duration: 0.1), value: store.voiceService.audioLevel)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(store.voiceService.statusText)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(PennyPalette.spruce)
                                    Text(store.voiceService.transcript.isEmpty ? "Speak naturally…" : store.voiceService.transcript)
                                        .font(.system(size: 14))
                                        .foregroundStyle(PennyPalette.ink)
                                }
                                Spacer()
                                Button("Send") {
                                    store.voiceService.toggleListening { finalText in
                                        store.handlePrompt(finalText)
                                    }
                                }
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(PennyPalette.spruce))
                            }
                        }
                    }

                    // Spoken bubble
                    HStack {
                        Spacer(minLength: 44)
                        Text("“Call Xfinity to lower our bill, block Hulu, and sync kids' sports schedules.”")
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(
                                UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18, bottomTrailingRadius: 4, topTrailingRadius: 18)
                                    .fill(PennyPalette.spruce)
                            )
                    }

                    // Action Receipt Card
                    PennyCard(padding: 14) {
                        VStack(spacing: 11) {
                            HStack {
                                HStack(spacing: 7) {
                                    ZStack {
                                        Circle().fill(PennyPalette.spruceTint)
                                        PennyBrandMark().fill(PennyPalette.spruce).frame(width: 13, height: 13)
                                    }
                                    .frame(width: 22, height: 22)
                                    Text("Done — 3 updates")
                                        .font(.system(size: 14, weight: .bold))
                                }
                                Spacer()
                                Text("Just now")
                                    .font(.system(size: 12))
                                    .foregroundStyle(PennyPalette.inkMuted)
                            }

                            VStack(spacing: 0) {
                                receiptRow(
                                    logo: .asset("xfinity"),
                                    title: "Called Xfinity · -$30/mo",
                                    sub: "4m 12s · $85 → $55/mo (12 mo)",
                                    trailing: AnyView(
                                        Button {
                                            showTranscriptSheet = true
                                        } label: {
                                            Label("Listen", systemImage: "play.fill")
                                                .font(.system(size: 11.5, weight: .bold))
                                                .foregroundStyle(PennyPalette.spruce)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(Capsule().fill(PennyPalette.spruceTint))
                                        }
                                    )
                                )
                                Divider().padding(.leading, 42)
                                receiptRow(
                                    logo: .asset("hulu"),
                                    title: store.huluBlocked ? "Blocked Hulu ($18.99)" : "Hulu block paused",
                                    sub: "Amex ···4018 · Saves $228/yr",
                                    trailing: AnyView(
                                        Button(store.huluBlocked ? "Undo" : "Block") {
                                            store.huluBlocked.toggle()
                                        }
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(PennyPalette.inkSecondary)
                                    )
                                )
                                Divider().padding(.leading, 42)
                                receiptRow(
                                    logo: .asset("playmetrics"),
                                    title: "Synced kids' sports",
                                    sub: "PlayMetrics & GameChanger",
                                    trailing: AnyView(
                                        Button("View") {
                                            store.activeTab = .family
                                        }
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(PennyPalette.inkSecondary)
                                    )
                                )
                            }
                            .padding(.horizontal, 10)
                            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(PennyPalette.surfaceSubtle))

                            HStack {
                                Text("Saves +$588/yr")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(PennyPalette.spruceDeep)
                                Spacer()
                                Text("Cushion $\(Int(store.projectedAugCushion).formatted())")
                                    .font(.system(size: 13, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(PennyPalette.spruce)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(PennyPalette.spruceTint))

                            HStack(spacing: 8) {
                                ShareLink(item: store.partnerSummaryText) {
                                    Label("Share with \(store.partnerFirstName)", systemImage: "paperplane.fill")
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Capsule().fill(PennyPalette.spruce))
                                }

                                Button("View Budget") {
                                    store.activeTab = .budget
                                }
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(PennyPalette.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(PennyPalette.surfaceSubtle))
                                .overlay(Capsule().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                                Spacer()
                            }
                        }
                    }

                    // REI return reminder nudge
                    HStack(spacing: 10) {
                        BrandLogoView(kind: .asset("rei"), size: 28, cornerRadius: 7)
                        Text("REI cleats ($68) return closes Thu.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(PennyPalette.amberInk)
                        Spacer()
                        Button(store.reiReminderSet ? "Set ✓" : "Remind") {
                            store.scheduleREIReminder()
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(store.reiReminderSet ? .white : PennyPalette.amberInk)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(store.reiReminderSet ? PennyPalette.spruce : .white))
                        .overlay(Capsule().strokeBorder(PennyPalette.amberBorder, lineWidth: store.reiReminderSet ? 0 : 1))
                    }
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(PennyPalette.amberBg))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(PennyPalette.amberBorder, lineWidth: 1))

                    // Custom exchanges
                    ForEach(store.customExchanges) { ex in
                        HStack {
                            Spacer(minLength: 48)
                            Text(ex.userText)
                                .font(.system(size: 14))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(PennyPalette.spruce))
                        }
                        PennyCard(padding: 13) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(ex.replyTitle)
                                    .font(.system(size: 14, weight: .bold))
                                Text(ex.replyDetail)
                                    .font(.system(size: 13))
                                    .foregroundStyle(PennyPalette.inkSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .id(ex.id)
                    }

                    // Quick voice prompt pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            quickPill("Electricity & gas bills")
                            quickPill("Bump groceries to $1,650")
                            quickPill("Kids' soccer schedule")
                            quickPill("Raise dining to $600")
                        }
                    }

                    // Composer Dock
                    HStack(spacing: 8) {
                        TextField("Ask or update anything…", text: $draft)
                            .font(.system(size: 15))
                            .submitLabel(.send)
                            .onSubmit { sendDraft() }

                        Button {
                            store.voiceService.toggleListening { finalText in
                                store.handlePrompt(finalText)
                            }
                        } label: {
                            Image(systemName: store.voiceService.isListening ? "stop.fill" : "mic")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(store.voiceService.isListening ? PennyPalette.coralRed : PennyPalette.inkSecondary)
                                .frame(width: 32, height: 32)
                        }

                        Button {
                            if !draft.trimmingCharacters(in: .whitespaces).isEmpty {
                                sendDraft()
                            } else {
                                store.voiceService.toggleListening { finalText in
                                    store.handlePrompt(finalText)
                                }
                            }
                        } label: {
                            Image(systemName: draft.isEmpty ? "waveform" : "arrow.up")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(PennyPalette.spruce))
                        }
                    }
                    .padding(.leading, 16)
                    .padding(.trailing, 6)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white))
                    .overlay(Capsule().strokeBorder(PennyPalette.hairline, lineWidth: 1))
                    .shadow(color: .black.opacity(0.04), radius: 10, x: 0, y: 4)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 118)
            }
            .onChange(of: store.customExchanges.count) { _, _ in
                if let last = store.customExchanges.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
        .sheet(isPresented: $showTranscriptSheet) {
            CallRecordingSheet()
                .presentationDetents([.medium])
                .presentationCornerRadius(30)
        }
    }

    private func sendDraft() {
        let text = draft
        draft = ""
        store.handlePrompt(text)
    }

    private func quickPill(_ text: String) -> some View {
        Button {
            store.handlePrompt(text)
        } label: {
            Text("“\(text)”")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(PennyPalette.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(.white))
                .overlay(Capsule().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
        }
    }

    private func receiptRow(logo: BrandLogoView.Kind, title: String, sub: String, trailing: AnyView) -> some View {
        HStack(spacing: 10) {
            BrandLogoView(kind: logo, size: 30, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(PennyPalette.ink)
                Text(sub)
                    .font(.system(size: 11.5))
                    .foregroundStyle(PennyPalette.inkSecondary)
            }
            Spacer(minLength: 4)
            trailing
        }
        .padding(.vertical, 9)
    }
}

private struct CallRecordingSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 11) {
                BrandLogoView(kind: .asset("xfinity"), size: 38, cornerRadius: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Xfinity Call · 4m 12s")
                        .font(.system(size: 17, weight: .bold))
                    Text("Saved $30/mo ($85 → $55/mo)")
                        .font(.system(size: 13))
                        .foregroundStyle(PennyPalette.spruce)
                }
                Spacer()
            }
            .padding(.top, 8)

            VStack(alignment: .leading, spacing: 10) {
                transcriptRow("0:14 · Penny", "Navigated Xfinity IVR to Retention & verified account.")
                transcriptRow("3:08 · Xfinity", "“Applied 12-month loyalty promo at $55/mo, same 800 Mbps plan.”")
                transcriptRow("3:42 · Approved", "Confirmed #XF-20419 · Annual savings $360/yr.")
            }

            Spacer()

            Button("Done") { dismiss() }
                .buttonStyle(PennyPrimaryButtonStyle())
        }
        .padding(20)
    }

    private func transcriptRow(_ who: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(who.uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(PennyPalette.spruce)
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(PennyPalette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
    }
}
