import SwiftUI

struct BudgetView: View {
    @Environment(HouseholdStore.self) private var store
    @State private var editingCategory: BudgetCategory?

    private var mult: Double { store.budgetPeriodIsQuarterly ? 3.0 : 1.0 }
    private var spendMult: Double {
        store.budgetPeriodIsQuarterly ? 3.0 : (store.monthOffset == -1 ? 1.18 : store.monthOffset == 1 ? 0.65 : 1.0)
    }

    var body: some View {
        @Bindable var bindable = store
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                HStack {
                    Text("Budget")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(PennyPalette.ink)
                    Spacer()
                    Picker("Period", selection: $bindable.budgetPeriodIsQuarterly) {
                        Text("Monthly").tag(false)
                        Text("Quarterly").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 174)
                }

                // Month switcher
                HStack {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            store.monthOffset = max(-1, store.monthOffset - 1)
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(PennyPalette.inkSecondary)
                            .frame(width: 34, height: 34)
                    }
                    Spacer()
                    Text(store.monthTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PennyPalette.ink)
                    Spacer()
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            store.monthOffset = min(1, store.monthOffset + 1)
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(PennyPalette.inkSecondary)
                            .frame(width: 34, height: 34)
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: 42)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                // Donut Summary
                PennyCard(padding: 18) {
                    let spent = store.totalBudgetSpent
                    let cap = store.totalBudgetCap
                    let pct = Int((spent / max(1, cap) * 100).rounded())

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("$\(Int(spent).formatted())")
                                .font(.system(size: 23, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PennyPalette.ink)
                            Text("spent")
                                .font(.system(size: 12.5))
                                .foregroundStyle(PennyPalette.inkSecondary)
                        }

                        Spacer()

                        ZStack {
                            BudgetRingView(categories: store.categories, spentMultiplier: spendMult, totalCap: cap)
                                .frame(width: 96, height: 96)
                            VStack(spacing: 0) {
                                Text("\(pct)%")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(PennyPalette.ink)
                                Text("used")
                                    .font(.system(size: 11))
                                    .foregroundStyle(PennyPalette.inkSecondary)
                            }
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text("$\(Int(cap).formatted())")
                                .font(.system(size: 23, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(PennyPalette.ink)
                            Text("budget")
                                .font(.system(size: 12.5))
                                .foregroundStyle(PennyPalette.inkSecondary)
                        }
                    }
                }

                // Category List
                PennyCard(padding: 0) {
                    VStack(spacing: 0) {
                        HStack {
                            Text("CATEGORY")
                            Spacer()
                            Text("SPENT").frame(width: 52, alignment: .trailing)
                            Spacer().frame(width: 48)
                            Text("LIMIT").frame(width: 48, alignment: .trailing)
                        }
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(PennyPalette.inkMuted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)

                        ForEach(store.categories) { cat in
                            let s = cat.spent * spendMult
                            let c = cat.cap * mult
                            let over = s > c
                            Divider().padding(.leading, 52)
                            Button {
                                editingCategory = cat
                            } label: {
                                HStack(spacing: 8) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(cat.tint)
                                        Image(systemName: cat.symbol)
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundStyle(cat.color)
                                    }
                                    .frame(width: 28, height: 28)

                                    Text(cat.name)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundStyle(PennyPalette.ink)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.9)

                                    Spacer(minLength: 4)

                                    Text("$\(Int(s).formatted())")
                                        .font(.system(size: 13, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(over ? PennyPalette.coralRed : PennyPalette.ink)
                                        .frame(width: 50, alignment: .trailing)

                                    GeometryReader { g in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(PennyPalette.hairline)
                                            Capsule()
                                                .fill(cat.color)
                                                .frame(width: g.size.width * min(1, CGFloat(s / max(1, c))))
                                        }
                                    }
                                    .frame(width: 40, height: 6)

                                    Text("$\(Int(c).formatted())")
                                        .font(.system(size: 12.5))
                                        .monospacedDigit()
                                        .foregroundStyle(PennyPalette.inkSecondary)
                                        .frame(width: 48, alignment: .trailing)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 118)
        }
        .sheet(item: $editingCategory) { cat in
            CategoryLimitSheet(category: cat)
                .presentationDetents([.height(310)])
                .presentationCornerRadius(30)
        }
    }
}

private struct BudgetRingView: View {
    let categories: [BudgetCategory]
    let spentMultiplier: Double
    let totalCap: Double

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 7
            let track = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            ctx.stroke(track, with: .color(PennyPalette.hairline), lineWidth: 11)

            var startDeg = -90.0
            for cat in categories {
                let frac = min(1.0, (cat.spent * spentMultiplier) / max(1.0, totalCap))
                let sweep = max(0, frac * 360.0 - 3.0)
                if sweep > 1 {
                    var seg = Path()
                    seg.addArc(center: center, radius: radius, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + sweep), clockwise: false)
                    ctx.stroke(seg, with: .color(cat.color), style: StrokeStyle(lineWidth: 11, lineCap: .butt))
                }
                startDeg += frac * 360.0
            }
        }
    }
}

private struct CategoryLimitSheet: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let category: BudgetCategory
    @State private var chatNote = ""

    var body: some View {
        let current = store.categories.first(where: { $0.id == category.id }) ?? category
        let over = current.spent > current.cap
        let suggestedCap = over ? ceil((current.spent + 80) / 50) * 50 : max(100, current.cap - 50)

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(current.tint)
                    Image(systemName: current.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(current.color)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 1) {
                    Text(current.name)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                    Text("Spent $\(Int(current.spent).formatted()) of $\(Int(current.cap).formatted()) / mo")
                        .font(.system(size: 13))
                        .foregroundStyle(over ? PennyPalette.coralRed : PennyPalette.inkSecondary)
                }
                Spacer()
            }
            .padding(.top, 16)

            // Penny AI's recommendation instead of manual +/- steppers
            HStack(alignment: .top, spacing: 8) {
                PennyEmblemBadge(size: 22, cornerRadius: 6)
                Text(over
                     ? "Penny AI: You're $\(Int(current.spent - current.cap)) over pace. I can hold $\(Int(current.cap).formatted()) and alert you before dining out, or raise it to $\(Int(suggestedCap).formatted())."
                     : "Penny AI: You're tracking well under $\(Int(current.cap).formatted())/mo. Want me to tighten this by $50/mo to grow your cushion faster?")
                    .font(.system(size: 13))
                    .foregroundStyle(PennyPalette.ink)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(PennyPalette.spruceTint))

            HStack(spacing: 9) {
                Button {
                    store.adjustCategoryCap(id: current.id, delta: suggestedCap - current.cap)
                    dismiss()
                } label: {
                    Text(over ? "Raise to $\(Int(suggestedCap).formatted())" : "Trim to $\(Int(suggestedCap).formatted())")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(PennyPalette.spruce))
                }

                Button("Ask Penny") {
                    dismiss()
                    store.activeTab = .penny
                }
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(PennyPalette.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(PennyPalette.surfaceSubtle))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 1))
            }

            Button("Done") { dismiss() }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(PennyPalette.inkSecondary)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
        .foregroundStyle(PennyPalette.ink)
    }
}
