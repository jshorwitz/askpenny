import SwiftUI

@main
struct PennyApp: App {
    @State private var store = HouseholdStore()

    init() {
        // Support deterministic launch arguments for Daytona Simulator visual QA
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--demo") {
            _store.wrappedValue.hasCompletedOnboarding = true
        }
        if let idx = args.firstIndex(of: "--tab"), idx + 1 < args.count {
            if let tab = PennyTab(rawValue: args[idx + 1]) {
                _store.wrappedValue.hasCompletedOnboarding = true
                _store.wrappedValue.activeTab = tab
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootContainerView()
                .environment(store)
                .preferredColorScheme(.light)
        }
    }
}

struct RootContainerView: View {
    @Environment(HouseholdStore.self) private var store
    @State private var showHuluSheet = false
    @State private var callTarget: CallSheetTarget?

    var body: some View {
        @Bindable var bindable = store
        ZStack(alignment: .bottom) {
            PennyPalette.daylightBackground

            if !store.hasCompletedOnboarding {
                WelcomeView()
                    .transition(.opacity)
            } else {
                Group {
                    switch store.activeTab {
                    case .home:
                        HomeView(showHuluSheet: $showHuluSheet, callTarget: $callTarget)
                    case .budget:
                        BudgetView()
                    case .penny:
                        AskPennyView()
                    case .bills:
                        BillsView(showHuluSheet: $showHuluSheet, callTarget: $callTarget)
                    case .family:
                        FamilyView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                PennyTabBar(
                    activeTab: $bindable.activeTab,
                    isVoiceListening: store.voiceService.isListening
                ) {
                    if store.activeTab == .penny {
                        store.voiceService.toggleListening { finalText in
                            store.handlePrompt(finalText)
                        }
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            store.activeTab = .penny
                        }
                    }
                }
            }

            // Crisp floating toast pill
            if let toast = store.toastMessage {
                VStack {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(PennyPalette.ink.opacity(0.92)))
                        .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 6)
                        .padding(.top, 10)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(50)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: store.toastMessage)
        .sheet(isPresented: $showHuluSheet) {
            SubscriptionSheetView(callTarget: $callTarget)
                .presentationDetents([.large])
                .presentationCornerRadius(32)
        }
        .sheet(item: $callTarget) { target in
            PennyCallApprovalSheet(target: target)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(32)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--sheet-hulu") {
                store.hasCompletedOnboarding = true
                store.activeTab = .bills
                showHuluSheet = true
            }
        }
    }
}
