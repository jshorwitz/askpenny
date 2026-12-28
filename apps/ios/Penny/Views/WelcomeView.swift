import SwiftUI
import UniformTypeIdentifiers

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
                        Button("Let Penny Build It") {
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
                        Text("Bank-grade encryption · On-device voice · Zero email required")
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

    @State private var vaultUsername = FamilyVaultCrypto.loadLocalCredentials()?.username ?? ""
    @State private var vaultPassword = ""
    @State private var showImportVaultPicker = false
    @State private var showAdvancedServer = false
    @State private var serverURL = HouseholdVaultClient.savedConfig()?.baseURL.absoluteString ?? ""
    @State private var serverToken = ""
    @State private var copiedKey = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Link a budgeting app you already use, or set up a Private Family Vault right on your iPhone. Penny AI never sees your bank passwords.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(PennyPalette.inkSecondary)

                    // Supported Budgeting Apps (plain English, zero OAuth/MCP jargon)
                    VStack(spacing: 0) {
                        providerRow(.quickenSimplifi, subtitle: "Auto-sync checking, credit cards & bills")
                        Divider().padding(.leading, 56)
                        providerRow(.monarchMoney, subtitle: "Popular Mint alternative · sync accounts & budgets")
                    }
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(PennyPalette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                    // Consumer Private Family Vault (Username + Password + Downloadable Recovery Keys)
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(spacing: 8) {
                            PennyEmblemBadge(size: 26, cornerRadius: 7)
                            Text("Private Family Vault")
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundStyle(PennyPalette.ink)
                            Spacer()
                            if store.localVaultRecoveryKey != nil || store.vaultConnected {
                                Text("Encrypted")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(PennyPalette.spruce)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(PennyPalette.spruceTint))
                            }
                        }

                        Text("Lock your budget, electricity & gas bills, and family settings with your own username, password, and downloadable recovery key.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(PennyPalette.inkSecondary)

                        TextField("Username or email", text: $vaultUsername)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.emailAddress)
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
                            .accessibilityIdentifier("vault-username-field")

                        SecureField("Vault password (6+ characters)", text: $vaultPassword)
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
                            .accessibilityIdentifier("vault-password-field")

                        if let err = store.vaultErrorMessage {
                            Text(err)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(PennyPalette.coralRed)
                        }

                        Button {
                            let ok = store.createOrUnlockLocalVault(username: vaultUsername, password: vaultPassword)
                            if ok {
                                copiedKey = false
                            }
                        } label: {
                            Label(
                                store.localVaultRecoveryKey == nil ? "Create Vault & Generate Key" : "Unlock & Refresh Keys",
                                systemImage: "lock.shield.fill"
                            )
                        }
                        .buttonStyle(PennyPrimaryButtonStyle())
                        .disabled(vaultUsername.trimmingCharacters(in: .whitespaces).isEmpty || vaultPassword.isEmpty)
                        .accessibilityIdentifier("vault-create-button")

                        // Recovery Key & Downloadable Backup Keys
                        if let recoveryKey = store.localVaultRecoveryKey {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("YOUR RECOVERY KEY")
                                        .font(.system(size: 10, weight: .bold))
                                        .tracking(0.6)
                                        .foregroundStyle(PennyPalette.spruceDeep)
                                    Spacer()
                                    Button(copiedKey ? "Copied ✓" : "Copy") {
                                        UIPasteboard.general.string = recoveryKey
                                        copiedKey = true
                                        store.showToast("Recovery key copied")
                                    }
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(PennyPalette.spruce)
                                }

                                Text(recoveryKey)
                                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                                    .foregroundStyle(PennyPalette.ink)
                                    .textSelection(.enabled)
                                    .accessibilityIdentifier("vault-recovery-key")

                                HStack(spacing: 8) {
                                    if let kitURL = store.localRecoveryKitURL {
                                        ShareLink(item: kitURL) {
                                            Label("Download Key", systemImage: "key.fill")
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundStyle(.white)
                                                .frame(maxWidth: .infinity)
                                                .frame(height: 38)
                                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(PennyPalette.spruce))
                                        }
                                        .accessibilityIdentifier("vault-download-key")
                                    }

                                    if let vaultURL = store.localVaultFileURL {
                                        ShareLink(item: vaultURL) {
                                            Label("Backup Vault", systemImage: "arrow.down.doc.fill")
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundStyle(PennyPalette.spruce)
                                                .frame(maxWidth: .infinity)
                                                .frame(height: 38)
                                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.white))
                                                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(PennyPalette.spruceBorder, lineWidth: 1))
                                        }
                                        .accessibilityIdentifier("vault-download-backup")
                                    }
                                }

                                Button("Continue into Penny AI") {
                                    store.hasCompletedOnboarding = true
                                    dismiss()
                                }
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(PennyPalette.spruce)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 2)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(PennyPalette.spruceTint))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(PennyPalette.spruceBorder, lineWidth: 1))
                        }

                        Button {
                            showImportVaultPicker = true
                        } label: {
                            Label("Restore from Saved .pennyvault File", systemImage: "folder")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(PennyPalette.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 2)
                        }
                    }
                    .padding(15)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(PennyPalette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                    // Collapsed Advanced option — hides server URLs & tokens completely from non-technical parents
                    DisclosureGroup("Self-hosted server (advanced)", isExpanded: $showAdvancedServer) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Optional: connect to a self-hosted Penny AI home server using the username & password above.")
                                .font(.system(size: 12))
                                .foregroundStyle(PennyPalette.inkSecondary)

                            TextField("Server address (https://…)", text: $serverURL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(PennyPalette.surfaceSubtle))

                            SecureField("Access token (optional)", text: $serverToken)
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(PennyPalette.surfaceSubtle))

                            Button {
                                Task {
                                    let ok = await store.connectPrivateVault(
                                        baseURL: serverURL,
                                        email: vaultUsername,
                                        password: vaultPassword,
                                        previewToken: serverToken
                                    )
                                    if ok { dismiss() }
                                }
                            } label: {
                                if store.isSyncingVault {
                                    ProgressView().tint(PennyPalette.spruce)
                                } else {
                                    Text("Connect Self-Hosted Server")
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundStyle(PennyPalette.spruce)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 40)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.spruceTint))
                                }
                            }
                            .disabled(serverURL.isEmpty || vaultUsername.isEmpty || vaultPassword.isEmpty || store.isSyncingVault)
                        }
                        .padding(.top, 8)
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PennyPalette.inkSecondary)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(PennyPalette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                }
                .padding(20)
            }
            .background(PennyPalette.canvasBase.ignoresSafeArea())
            .navigationTitle("Connect & Vault")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(PennyPalette.spruce)
                }
            }
            .fileImporter(
                isPresented: $showImportVaultPicker,
                allowedContentTypes: [.data, .json],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let first = urls.first {
                    let ok = store.restoreLocalVault(from: first, username: vaultUsername, password: vaultPassword)
                    if ok { dismiss() }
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
