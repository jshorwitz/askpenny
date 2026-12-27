import SwiftUI

struct FamilyView: View {
    @Environment(HouseholdStore.self) private var store
    @State private var showICSSheet = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack {
                    Text("Family")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(PennyPalette.ink)
                    Spacer()
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.shield")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Zero email")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(PennyPalette.spruce)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(PennyPalette.spruceTint))
                }

                // Single clean Apple Calendar (EventKit) card — pulls PlayMetrics, GameChanger, TeamSnap, ParentSquare!
                PennyCard(padding: 15, tintBorder: store.appleCalendarConnected) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            BrandLogoView(kind: .appleCalendar, size: 42, cornerRadius: 11)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.appleCalendarConnected ? "Apple Calendar Synced" : "Sync Kids' Sports & School")
                                    .font(.system(size: 15.5, weight: .bold))
                                    .foregroundStyle(PennyPalette.ink)
                                Text("Reads PlayMetrics, GameChanger, TeamSnap & ParentSquare from iPhone Calendar.")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(PennyPalette.inkSecondary)
                            }
                        }

                        // Compact official logo badge strip
                        HStack(spacing: 8) {
                            ForEach([SportsSource.playMetrics, .gameChanger, .teamSnap, .parentSquare]) { src in
                                let active = store.detectedSportsSources.contains(src)
                                HStack(spacing: 5) {
                                    if let asset = src.logoAsset {
                                        BrandLogoView(kind: .asset(asset), size: 20, cornerRadius: 5)
                                    }
                                    if active {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(PennyPalette.spruce)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(active ? PennyPalette.spruceTint : PennyPalette.surfaceSubtle))
                            }
                            Spacer()
                        }

                        HStack(spacing: 9) {
                            Button {
                                Task { await store.syncAppleCalendar() }
                            } label: {
                                Text(store.appleCalendarConnected ? "Refresh Calendar" : "Connect Apple Calendar")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.spruce))
                            }

                            Button {
                                showICSSheet = true
                            } label: {
                                Text("+ .ics Link")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(PennyPalette.ink)
                                    .padding(.horizontal, 14)
                                    .frame(height: 40)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                            }
                        }

                        if let note = store.calendarStatusNote {
                            Text(note)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(PennyPalette.spruce)
                        }
                    }
                }

                // Upcoming events list
                HStack {
                    Text("UPCOMING")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(PennyPalette.inkSecondary)
                    Spacer()
                    Text("\(store.calendarEvents.count) events")
                        .font(.system(size: 12))
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
                .padding(.horizontal, 4)

                PennyCard(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(store.calendarEvents.enumerated()), id: \.element.id) { idx, ev in
                            if idx > 0 { Divider().padding(.leading, 68) }
                            HStack(spacing: 12) {
                                VStack(spacing: 0) {
                                    Text(ev.dayShort)
                                        .font(.system(size: 10, weight: .bold))
                                    Text(ev.dayNumber)
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                }
                                .foregroundStyle(ev.isDeadline ? PennyPalette.amberAccent : PennyPalette.spruce)
                                .frame(width: 44, height: 42)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(ev.isDeadline ? PennyPalette.amberBg : PennyPalette.spruceTint)
                                )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ev.title)
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(PennyPalette.ink)
                                    Text("\(ev.timeLabel) · \(ev.location)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(PennyPalette.inkSecondary)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 6)

                                if let asset = ev.source.logoAsset {
                                    BrandLogoView(kind: .asset(asset), size: 26, cornerRadius: 7)
                                } else if ev.isDeadline {
                                    BrandLogoView(kind: .asset("rei"), size: 26, cornerRadius: 7)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 118)
        }
        .sheet(isPresented: $showICSSheet) {
            PasteICSFeedSheet()
                .presentationDetents([.medium])
                .presentationCornerRadius(30)
        }
    }
}

private struct PasteICSFeedSheet: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var selectedSource: SportsSource = .playMetrics
    @State private var urlText = ""
    @State private var isSyncing = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Picker("App", selection: $selectedSource) {
                    Text("PlayMetrics").tag(SportsSource.playMetrics)
                    Text("GameChanger").tag(SportsSource.gameChanger)
                    Text("TeamSnap").tag(SportsSource.teamSnap)
                    Text("ParentSquare").tag(SportsSource.parentSquare)
                }
                .pickerStyle(.segmented)

                TextField("webcal:// or https:// calendar link", text: $urlText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(13)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(PennyPalette.surfaceSubtle))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 1))

                Text("In \(selectedSource.rawValue), open Calendar → Sync Calendar → Copy Link. Zero email access needed.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(PennyPalette.inkSecondary)

                Spacer()

                Button {
                    isSyncing = true
                    Task {
                        let ok = await store.importICSFeed(urlString: urlText, source: selectedSource)
                        isSyncing = false
                        if ok { dismiss() }
                    }
                } label: {
                    if isSyncing {
                        ProgressView().tint(.white)
                    } else {
                        Text("Sync \(selectedSource.rawValue) Feed")
                    }
                }
                .buttonStyle(PennyPrimaryButtonStyle())
                .disabled(urlText.trimmingCharacters(in: .whitespaces).isEmpty || isSyncing)
            }
            .padding(20)
            .navigationTitle("Add Calendar Link")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
            }
        }
    }
}
