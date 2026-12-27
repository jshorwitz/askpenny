import SwiftUI

/// Floating Liquid Glass 5-slot dock with raised circular Penny / Talk hero orb.
struct PennyTabBar: View {
    @Binding var activeTab: PennyTab
    var isVoiceListening: Bool
    var onTapCenter: () -> Void

    @State private var tapTick = 0

    var body: some View {
        ZStack(alignment: .center) {
            // Frosted Liquid Glass capsule
            HStack(spacing: 0) {
                tabButton(.home, title: "Home", icon: "house", selectedIcon: "house.fill")
                tabButton(.budget, title: "Budget", icon: "chart.pie", selectedIcon: "chart.pie.fill")

                Spacer().frame(width: 76)

                tabButton(.bills, title: "Bills", icon: "doc.text", selectedIcon: "doc.text.fill")
                tabButton(.family, title: "Family", icon: "calendar", selectedIcon: "calendar")
            }
            .padding(.horizontal, 6)
            .frame(height: 62)
            .background(
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(Color.white.opacity(0.68)))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.95), Color.black.opacity(0.08)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.9
                            )
                    )
                    .shadow(color: Color.black.opacity(0.11), radius: 22, x: 0, y: 10)
                    .shadow(color: Color.black.opacity(0.04), radius: 4, x: 0, y: 2)
            )

            // Raised Center Penny / Talk Orb
            ZStack {
                if activeTab == .penny {
                    Circle()
                        .fill(PennyPalette.spruce.opacity(isVoiceListening ? 0.28 : 0.16))
                        .frame(width: 76, height: 76)
                        .offset(y: -8)
                }

                Button {
                    tapTick += 1
                    onTapCenter()
                } label: {
                    VStack(spacing: 1) {
                        if activeTab == .penny {
                            Image(systemName: "waveform")
                                .font(.system(size: 21, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            PennyBrandMark()
                                .fill(.white)
                                .frame(width: 24, height: 24)
                        }
                        Text(activeTab == .penny ? "Talk" : "Penny")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 64, height: 64)
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.125, green: 0.485, blue: 0.373),
                                        PennyPalette.spruce,
                                        PennyPalette.spruceDeep
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: 3.5))
                            .shadow(color: PennyPalette.spruce.opacity(0.38), radius: 14, x: 0, y: 7)
                    )
                }
                .offset(y: -8)
                .accessibilityIdentifier("tab-penny")
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 6)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }

    private func tabButton(_ tab: PennyTab, title: String, icon: String, selectedIcon: String) -> some View {
        let isActive = activeTab == tab
        return Button {
            tapTick += 1
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                activeTab = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: isActive ? selectedIcon : icon)
                    .font(.system(size: 18, weight: isActive ? .semibold : .regular))
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
            }
            .foregroundStyle(isActive ? PennyPalette.spruce : PennyPalette.inkSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                Capsule().fill(isActive ? PennyPalette.spruceTint : .clear)
            )
        }
        .accessibilityIdentifier("tab-\(tab.rawValue)")
    }
}
