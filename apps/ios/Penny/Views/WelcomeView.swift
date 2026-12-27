import SwiftUI

struct WelcomeView: View {
    @Environment(HouseholdStore.self) private var store
    @State private var showOtherApps = false
    @State private var showBuildBudget = false

    var body: some View {
        ZStack {
            PennyPalette.daylightBackground

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Demo") {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                            store.hasCompletedOnboarding = true
                        }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(PennyPalette.spruce)
                }
                .padding(.top, 8)

                Spacer()

                // Sculptural brand hero — calm, iconic, zero clutter
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(PennyPalette.spruce.opacity(0.09))
                            .frame(width: 118, height: 118)
                            .blur(radius: 14)
                        PennyEmblemBadge(size: 76, cornerRadius: 22)
                    }

                    VStack(spacing: 8) {
                        Text("Your family CFO.")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .tracking(-0.8)
                            .foregroundStyle(PennyPalette.ink)

                        Text("Don't track budgets or fill out spreadsheets.\nLet AI manage it — privately on your iPhone.")
                            .font(.system(size: 15.5, weight: .regular))
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                            .foregroundStyle(PennyPalette.inkSecondary)
                    }
                }
                .padding(.horizontal, 12)

                Spacer()

                // Single clean primary connection card (Quicken Simplifi MCP)
                VStack(spacing: 14) {
                    Button {
                        Task { await store.connectFinancialProvider(.quickenSimplifi) }
                    } label: {
                        HStack(spacing: 12) {
                            BrandLogoView(kind: .asset("quicken-simplifi"), size: 28, cornerRadius: 8)
                            Text(store.isConnectingOAuth ? "Connecting Quicken Simplifi…" : "Connect Quicken Simplifi")
                            Spacer(minLength: 0)
                            if store.isConnectingOAuth {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 14, weight: .bold))
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                    .buttonStyle(PennyPrimaryButtonStyle())
                    .disabled(store.isConnectingOAuth)

                    if let err = store.oauthErrorMessage {
                        Text(err)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(PennyPalette.coralRed)
                            .multilineTextAlignment(.center)
                    }

                    HStack(spacing: 12) {
                        Button("Build a Budget") {
                            showBuildBudget = true
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(PennyPalette.spruce)
                        .accessibilityIdentifier("welcome-build-budget")

                        Text("·")
                            .foregroundStyle(PennyPalette.inkMuted)

                        Button("Other Apps & Vault") {
                            showOtherApps = true
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(PennyPalette.ink)
                        .accessibilityIdentifier("welcome-other-apps")
                    }
                    .padding(.top, 2)

                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10.5))
                        Text("Official OAuth · On-device voice · Zero email required")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(PennyPalette.inkMuted)
                    .padding(.top, 8)
                }
                .padding(.bottom, 18)
            }
            .padding(.horizontal, 22)
        }
        .task {
            await store.probeQuickenLive()
        }
        .sheet(isPresented: $showOtherApps) {
            OtherFinanceAppsSheet()
                .presentationDetents([.large])
                .presentationCornerRadius(30)
        }
        .sheet(isPresented: $showBuildBudget) {
            BuildBudgetSheetView()
                .presentationDetents([.large])
                .presentationCornerRadius(30)
        }
    }
}

private struct OtherFinanceAppsSheet: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var vaultURL = HouseholdVaultClient.savedConfig()?.baseURL.absoluteString ?? "http://127.0.0.1:8484"
    @State private var vaultEmail = ""
    @State private var vaultPassword = ""
    @State private var previewToken = ""

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Sign in directly with your finance app's official MCP connector, or connect your self-hosted Household Vault for live electric & gas bills.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(PennyPalette.inkSecondary)

                    VStack(spacing: 0) {
                        providerRow(.quickenSimplifi, subtitle: "Read-only · \(store.quickenProbeStatus)")
                        Divider().padding(.leading, 56)
                        providerRow(.monarchMoney, subtitle: "Read + Write · Official OAuth")
                    }
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(PennyPalette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                    // Private Household Vault Bridge (live electricity, gas, water, runway & Penny bot)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            PennyEmblemBadge(size: 26, cornerRadius: 7)
                            Text("Private Household Vault")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(PennyPalette.ink)
                            Spacer()
                            if store.vaultConnected {
                                Text("Connected")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(PennyPalette.spruce)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(PennyPalette.spruceTint))
                            }
                        }

                        Text("Pull live PGE/electricity, gas, water bills, and your family runway from your encrypted vault.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(PennyPalette.inkSecondary)

                        TextField("Vault URL (https://… or http://127.0.0.1:8484)", text: $vaultURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))

                        TextField("Vault email", text: $vaultEmail)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.emailAddress)
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))

                        SecureField("Vault password", text: $vaultPassword)
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))

                        SecureField("Preview token (optional, for remote vaults)", text: $previewToken)
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))

                        if let err = store.vaultErrorMessage {
                            Text(err)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(PennyPalette.coralRed)
                        }

                        Button {
                            Task {
                                let ok = await store.connectPrivateVault(
                                    baseURL: vaultURL,
                                    email: vaultEmail,
                                    password: vaultPassword,
                                    previewToken: previewToken
                                )
                                if ok { dismiss() }
                            }
                        } label: {
                            if store.isSyncingVault {
                                ProgressView().tint(.white)
                            } else {
                                Text("Sign In & Sync Vault")
                            }
                        }
                        .buttonStyle(PennyPrimaryButtonStyle())
                        .disabled(vaultURL.isEmpty || vaultEmail.isEmpty || vaultPassword.isEmpty || store.isSyncingVault)
                    }
                    .padding(15)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(PennyPalette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                }
                .padding(20)
            }
            .background(PennyPalette.canvasBase.ignoresSafeArea())
            .navigationTitle("Connect Accounts")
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

    private func providerRow(_ provider: FinancialProvider, subtitle: String) -> some View {
        Button {
            dismiss()
            Task { await store.connectFinancialProvider(provider) }
        } label: {
            HStack(spacing: 12) {
                BrandLogoView(kind: .asset(provider.logoAsset), size: 36, cornerRadius: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(provider.displayName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PennyPalette.ink)
                    Text(subtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PennyPalette.inkMuted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
        }
    }
}
