import SwiftUI

struct BillsView: View {
    @Environment(HouseholdStore.self) private var store
    @Binding var showHuluSheet: Bool
    @Binding var callTarget: CallSheetTarget?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack {
                    Text("Bills")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(PennyPalette.ink)
                    Spacer()
                    Button {
                        if store.vaultConnected {
                            Task { await store.refreshVaultIfConnected() }
                        } else {
                            store.showToast("Auto-synced · Electric, gas & cards")
                        }
                    } label: {
                        Image(systemName: store.vaultConnected ? "arrow.clockwise" : "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(PennyPalette.ink)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(.white))
                            .overlay(Circle().strokeBorder(PennyPalette.hairline, lineWidth: 0.75))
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

                // Compact Savings Callout Banner
                Button {
                    if store.xfinityNegotiated {
                        showHuluSheet = true
                    } else {
                        callTarget = CallSheetTarget(merchant: "Xfinity Fiber", logoAsset: "xfinity", mode: .negotiate)
                    }
                } label: {
                    HStack(spacing: 11) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white)
                            Image(systemName: "phone.arrow.up.right")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(PennyPalette.amberAccent)
                        }
                        .frame(width: 34, height: 34)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(store.potentialMonthlySavings > 22 ? "Save ~$\(store.potentialMonthlySavings)/mo" : "Xfinity & Hulu handled ✓")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(PennyPalette.amberInk)
                            Text(store.xfinityNegotiated ? "Tap to cancel Hulu" : "Xfinity (-$30) · Hulu · ClassPass")
                                .font(.system(size: 12))
                                .foregroundStyle(PennyPalette.amberAccent)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(PennyPalette.amberAccent)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(PennyPalette.amberBg))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(PennyPalette.amberBorder, lineWidth: 1))
                }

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
