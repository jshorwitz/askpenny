import SwiftUI

struct BillsView: View {
    @Environment(HouseholdStore.self) private var store
    @Binding var showHuluSheet: Bool
    @Binding var callTarget: CallSheetTarget?
    @State private var showAddBillSheet = false
    @State private var showShareWinSheet = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack {
                    Text("Bills")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(PennyPalette.ink)
                    Spacer()
                    HStack(spacing: 8) {
                        if store.vaultConnected {
                            Button {
                                Task { await store.refreshVaultIfConnected() }
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(PennyPalette.ink)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(.white))
                                    .overlay(Circle().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                            }
                        }

                        Button {
                            showAddBillSheet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(PennyPalette.ink)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(.white))
                                .overlay(Circle().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
                        }
                        .accessibilityIdentifier("bills-add-button")
                    }
                }

                // Filter pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(HouseholdStore.BillsFilter.allCases) { f in
                            let active = store.billsFilter == f
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    store.billsFilter = f
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    if f == .watchlist {
                                        Circle()
                                            .fill(active ? Color.yellow : PennyPalette.amberAccent)
                                            .frame(width: 6, height: 6)
                                    }
                                    Text(f.rawValue)
                                        .font(.system(size: 13, weight: .semibold))
                                }
                                .foregroundStyle(active ? .white : PennyPalette.inkSecondary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(active ? PennyPalette.spruce : .white))
                                .overlay(Capsule().strokeBorder(active ? PennyPalette.spruce : PennyPalette.hairline, lineWidth: 0.75))
                            }
                        }
                    }
                }

                // Paid Progress Card
                PennyCard(padding: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("$\(Int(store.billsRemainingTotal.rounded()).formatted())")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text("left to pay")
                                .font(.system(size: 12.5))
                                .foregroundStyle(PennyPalette.inkSecondary)
                        }
                        Spacer()
                        ZStack {
                            Circle().stroke(PennyPalette.hairline, lineWidth: 9)
                            Circle()
                                .trim(from: 0, to: CGFloat(store.billsPaidPercent) / 100.0)
                                .stroke(PennyPalette.spruce, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            VStack(spacing: 0) {
                                Text("\(store.billsPaidPercent)%")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                Text("paid")
                                    .font(.system(size: 11))
                                    .foregroundStyle(PennyPalette.inkSecondary)
                            }
                        }
                        .frame(width: 82, height: 82)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("$\(Int(store.billsPaidTotal.rounded()).formatted())")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .monospacedDigit()
                            Text("paid so far")
                                .font(.system(size: 12.5))
                                .foregroundStyle(PennyPalette.inkSecondary)
                        }
                    }
                }

                // Compact Savings Callout Banner (switches to Spruce viral Share Win once both are handled)
                let allHandled = store.xfinityNegotiated && store.huluCanceled
                Button {
                    if allHandled {
                        showShareWinSheet = true
                    } else if store.xfinityNegotiated {
                        showHuluSheet = true
                    } else {
                        callTarget = CallSheetTarget(merchant: "Xfinity Fiber", logoAsset: "xfinity", mode: .negotiate)
                    }
                } label: {
                    HStack(spacing: 11) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white)
                            Image(systemName: allHandled ? "square.and.arrow.up" : "phone.arrow.up.right")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(allHandled ? PennyPalette.spruce : PennyPalette.amberAccent)
                        }
                        .frame(width: 34, height: 34)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(allHandled ? "Saved $\(store.annualizedSavingsWin)/yr · Share Win" : (store.potentialMonthlySavings > 22 ? "Save ~$\(store.potentialMonthlySavings)/mo" : "Xfinity & Hulu handled ✓"))
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(allHandled ? PennyPalette.spruceDeep : PennyPalette.amberInk)
                            Text(allHandled ? "Xfinity & Hulu handled · Invite partner or friend" : (store.xfinityNegotiated ? "Tap to cancel Hulu (-$228/yr)" : "Xfinity (-$30) · Hulu · Watchlist"))
                                .font(.system(size: 12))
                                .foregroundStyle(allHandled ? PennyPalette.spruce : PennyPalette.amberAccent)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(allHandled ? PennyPalette.spruce : PennyPalette.amberAccent)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(allHandled ? PennyPalette.spruceTint : PennyPalette.amberBg))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(allHandled ? PennyPalette.spruceBorder : PennyPalette.amberBorder, lineWidth: 1))
                }
                .accessibilityIdentifier("bills-savings-banner")

                // Schedule List
                HStack {
                    Text(store.billsFilter == .utilities ? "ELECTRICITY, GAS & UTILITIES" : "DECEMBER")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(PennyPalette.inkSecondary)
                    Spacer()
                    Text("$\(Int(store.billsMonthlyTotal.rounded()).formatted()) / mo")
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
                .padding(.horizontal, 4)

                PennyCard(padding: 4) {
                    VStack(spacing: 2) {
                        ForEach(Array(store.filteredBills.enumerated()), id: \.element.id) { idx, bill in
                            if idx > 0 && !bill.isFlagged { Divider().padding(.leading, 56) }
                            billRow(bill)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 118)
        }
        .sheet(isPresented: $showAddBillSheet) {
            AddBillSheetView()
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(30)
        }
        .sheet(isPresented: $showShareWinSheet) {
            PartnerShareView()
                .presentationDetents([.large])
                .presentationCornerRadius(32)
        }
    }

    private func billRow(_ bill: RecurringBill) -> some View {
        Button {
            if bill.id == "hulu" {
                showHuluSheet = true
            } else if bill.id == "xfinity" {
                callTarget = CallSheetTarget(merchant: "Xfinity Fiber", logoAsset: "xfinity", mode: .negotiate)
            } else {
                store.showToast("\(bill.merchant) · Auto-pay healthy")
            }
        } label: {
            HStack(spacing: 11) {
                BrandLogoView(kind: bill.logo, size: 34, cornerRadius: 9)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(bill.merchant)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(PennyPalette.ink)
                        if bill.id == "xfinity" && store.xfinityNegotiated {
                            Text("-$30")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(PennyPalette.spruce)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(PennyPalette.spruceTint))
                        }
                    }
                    Text([bill.dueLabel, bill.statusNote ?? bill.accountLabel].joined(separator: " · "))
                        .font(.system(size: 12))
                        .foregroundStyle(bill.isFlagged ? PennyPalette.amberAccent : PennyPalette.inkSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                HStack(spacing: 7) {
                    if let orig = bill.originalAmount {
                        Text(String(format: "$%.0f", orig))
                            .font(.system(size: 12.5))
                            .strikethrough()
                            .foregroundStyle(PennyPalette.inkMuted)
                    }
                    Text(String(format: "$%.2f", bill.amount))
                        .font(.system(size: 14.5, weight: .bold))
                        .monospacedDigit()
                        .strikethrough(bill.isCanceled)
                        .foregroundStyle(bill.isCanceled ? PennyPalette.inkMuted : PennyPalette.ink)

                    if bill.isFlagged {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(PennyPalette.amberAccent)
                    } else if bill.isPaid {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(PennyPalette.spruce)
                    } else {
                        Image(systemName: "clock")
                            .font(.system(size: 14))
                            .foregroundStyle(PennyPalette.inkMuted)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(bill.isFlagged ? PennyPalette.amberBg : .clear)
            )
        }
    }
}

private struct AddBillSheetView: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var dueLabel = "Jan 5"
    @State private var category = "water"
    @State private var enableAlert = true

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                TextField("Bill or utility name (e.g. City Water)", text: $name)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
                    .accessibilityIdentifier("add-bill-name")

                HStack(spacing: 10) {
                    TextField("Amount ($)", text: $amountText)
                        .keyboardType(.decimalPad)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
                        .accessibilityIdentifier("add-bill-amount")

                    TextField("Due date", text: $dueLabel)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PennyPalette.surfaceSubtle))
                }

                Picker("Type", selection: $category) {
                    Text("Electric").tag("electricity")
                    Text("Gas").tag("gas")
                    Text("Water").tag("water")
                    Text("Other").tag("other")
                }
                .pickerStyle(.segmented)

                Toggle("Alert me 3 days before due date", isOn: $enableAlert)
                    .tint(PennyPalette.spruce)
                    .padding(.top, 4)

                Spacer()

                Button("Save Bill & Alert") {
                    let amt = Double(amountText.filter { $0.isNumber || $0 == "." }) ?? 64.0
                    store.addCustomBill(
                        name: name.isEmpty ? "City Water" : name,
                        amount: amt,
                        dueLabel: dueLabel,
                        utilityCategory: category == "other" ? nil : category,
                        enableAlert: enableAlert
                    )
                    dismiss()
                }
                .buttonStyle(PennyPrimaryButtonStyle())
                .accessibilityIdentifier("add-bill-save")
            }
            .padding(20)
            .navigationTitle("Add Bill")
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
