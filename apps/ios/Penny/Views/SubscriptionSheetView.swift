import SafariServices
import SwiftUI

struct CallSheetTarget: Identifiable {
    let id = UUID()
    let merchant: String
    let logoAsset: String
    let mode: Mode

    enum Mode { case cancel, negotiate }
}

struct SubscriptionSheetView: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var callTarget: CallSheetTarget?
    @State private var showSafariCancel = false

    var body: some View {
        @Bindable var bindable = store
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Hero
                    VStack(spacing: 8) {
                        BrandLogoView(kind: .asset("hulu"), size: 54, cornerRadius: 14)
                        Text("Hulu (No Ads)")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                            .foregroundStyle(PennyPalette.ink)
                        Text("$18.99/mo · Unused 48 days · $228/yr")
                            .font(.system(size: 13.5))
                            .foregroundStyle(PennyPalette.inkSecondary)
                    }
                    .padding(.top, 4)

                    // Price Creep Sparkline Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("PRICE HISTORY")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(PennyPalette.inkMuted)
                            Spacer()
                            Text("+$4/mo since Sep")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(PennyPalette.amberAccent)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(PennyPalette.amberBg))
                        }

                        Canvas { ctx, size in
                            let pts: [CGPoint] = [
                                CGPoint(x: 16, y: 40),
                                CGPoint(x: size.width * 0.28, y: 40),
                                CGPoint(x: size.width * 0.52, y: 26),
                                CGPoint(x: size.width * 0.74, y: 18)
                            ]
                            let forecastEnd = CGPoint(x: size.width - 16, y: 18)

                            var solid = Path()
                            solid.move(to: pts[0])
                            for p in pts.dropFirst() { solid.addLine(to: p) }
                            ctx.stroke(solid, with: .color(PennyPalette.coralRed), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                            var dashed = Path()
                            dashed.move(to: pts.last!)
                            dashed.addLine(to: forecastEnd)
                            ctx.stroke(dashed, with: .color(PennyPalette.inkMuted), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))

                            for p in pts {
                                let r = CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)
                                ctx.fill(Path(ellipseIn: r), with: .color(.white))
                                ctx.stroke(Path(ellipseIn: r), with: .color(PennyPalette.coralRed), lineWidth: 2.2)
                            }
                            let fr = CGRect(x: forecastEnd.x - 4.5, y: forecastEnd.y - 4.5, width: 9, height: 9)
                            ctx.fill(Path(ellipseIn: fr), with: .color(.white))
                            ctx.stroke(Path(ellipseIn: fr), with: .color(PennyPalette.inkMuted), lineWidth: 2)
                        }
                        .frame(height: 52)

                        HStack {
                            Text("SEP · $14.99")
                            Spacer()
                            Text("DEC · $18.99")
                                .fontWeight(.semibold)
                                .foregroundStyle(PennyPalette.coralRed)
                            Spacer()
                            Text("JAN")
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(PennyPalette.inkMuted)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(PennyPalette.surfaceSubtle))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                    // Safe to cancel + Native iOS Amex Block Toggle
                    VStack(spacing: 12) {
                        HStack(spacing: 11) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(PennyPalette.spruceTint)
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.system(size: 16))
                                    .foregroundStyle(PennyPalette.spruce)
                            }
                            .frame(width: 34, height: 34)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Safe to cancel or block")
                                    .font(.system(size: 14.5, weight: .semibold))
                                Text("No utilities or school bills share this charge.")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(PennyPalette.inkSecondary)
                            }
                            Spacer()
                        }

                        Divider()

                        Toggle(isOn: $bindable.huluBlocked) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Block on Amex ···4018")
                                    .font(.system(size: 14.5, weight: .semibold))
                                Text("Auto-decline after Dec 31")
                                    .font(.system(size: 12))
                                    .foregroundStyle(PennyPalette.inkSecondary)
                            }
                        }
                        .tint(PennyPalette.spruce)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(PennyPalette.surfaceSubtle))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 0.75))

                    // Action Stack
                    VStack(spacing: 10) {
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                callTarget = CallSheetTarget(merchant: "Hulu (No Ads)", logoAsset: "hulu", mode: .cancel)
                            }
                        } label: {
                            Label("Have Penny Call to Cancel", systemImage: "phone.arrow.up.right")
                        }
                        .buttonStyle(PennyPrimaryButtonStyle())

                        Text("Penny dials, waits on hold & asks before finishing")
                            .font(.system(size: 12))
                            .foregroundStyle(PennyPalette.inkSecondary)

                        HStack(spacing: 10) {
                            Button {
                                showSafariCancel = true
                            } label: {
                                Label("Cancel Page", systemImage: "arrow.up.right.square")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(PennyPalette.ink)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.white))
                                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 1))
                            }

                            Button {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    callTarget = CallSheetTarget(merchant: "Hulu (No Ads)", logoAsset: "hulu", mode: .negotiate)
                                }
                            } label: {
                                Label("Negotiate Rate", systemImage: "phone")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(PennyPalette.spruce)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.white))
                                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(PennyPalette.hairline, lineWidth: 1))
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(PennyPalette.inkMuted)
                    }
                }
            }
        }
        .sheet(isPresented: $showSafariCancel) {
            SafariView(url: URL(string: "https://secure.hulu.com/account")!)
                .ignoresSafeArea()
        }
    }
}

struct PennyCallApprovalSheet: View {
    @Environment(HouseholdStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let target: CallSheetTarget

    @State private var stage: Stage = .approve
    @State private var visibleLines = 0

    enum Stage { case approve, calling, confirm }

    private var isXfinity: Bool { target.merchant.contains("Xfinity") }

    private var transcriptLines: [(String, String, Bool)] {
        if isXfinity {
            return [
                ("Penny · 0:12", "Dialed Xfinity Retention & navigated menu.", false),
                ("Hold · 1:44", "Waiting on hold — no action needed.", false),
                ("Xfinity · 3:18", "Offered $55/mo locked 12 mo, same 800 Mbps.", false),
                ("Offer Ready", "Saves $30/mo ($360/yr). Lock in $55/mo?", true)
            ]
        } else if target.mode == .cancel {
            return [
                ("Penny · 0:18", "Connected to Hulu Support (Amex ···4018).", false),
                ("Hulu · 1:52", "Cancellation ready for Dec 31 (#HL-94821).", false),
                ("Confirm", "Saves $18.99/mo ($228/yr). Finish canceling?", true)
            ]
        } else {
            return [
                ("Penny · 0:20", "Connected to Hulu Retention.", false),
                ("Hulu · 2:04", "Offered $9.99/mo for 6 months.", false),
                ("Offer Ready", "Accept $9.99/mo or cancel instead?", true)
            ]
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                BrandLogoView(kind: .asset(target.logoAsset), size: 52, cornerRadius: 14)

                Text(target.mode == .cancel ? "Cancel \(target.merchant)" : "Negotiate \(target.merchant)")
                    .font(.system(size: 23, weight: .bold, design: .rounded))

                if stage == .approve {
                    VStack(alignment: .leading, spacing: 10) {
                        guardrailRow("phone.badge.checkmark", "Handles hold time & automated menus")
                        guardrailRow("hand.raised.fill", "Pauses for your OK before confirming")
                        guardrailRow("waveform.circle.fill", "Full audio & transcript saved on iPhone")
                    }
                    .padding(15)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(PennyPalette.surfaceSubtle))

                    Text(store.vaultConnected ? "Connected to Private Family Vault · Parent approval logged." : "Penny AI waits on hold and pauses for your approval before confirming any change.")
                        .font(.system(size: 12))
                        .foregroundStyle(PennyPalette.inkSecondary)
                        .multilineTextAlignment(.center)

                    Spacer()

                    Button {
                        startPreviewCall()
                    } label: {
                        Label("Approve & Start Call", systemImage: "phone.arrow.up.right")
                    }
                    .buttonStyle(PennyPrimaryButtonStyle())
                } else {
                    VStack(spacing: 8) {
                        ForEach(0..<min(visibleLines, transcriptLines.count), id: \.self) { i in
                            let line = transcriptLines[i]
                            VStack(alignment: .leading, spacing: 2) {
                                Text(line.0.uppercased())
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(PennyPalette.spruce)
                                Text(line.1)
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(PennyPalette.ink)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(11)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(line.2 ? PennyPalette.spruceTint : PennyPalette.surfaceSubtle))
                        }
                    }

                    Spacer()

                    if stage == .confirm {
                        Button {
                            if isXfinity {
                                store.submitCallApproval(merchant: target.merchant, mode: .negotiate, currentMonthly: 85.0, targetMonthly: 55.0)
                            } else if target.mode == .cancel {
                                store.submitCallApproval(merchant: target.merchant, mode: .cancel, currentMonthly: 18.99, targetMonthly: 0.0)
                            } else {
                                store.submitCallApproval(merchant: target.merchant, mode: .negotiate, currentMonthly: 18.99, targetMonthly: 9.99)
                            }
                            dismiss()
                        } label: {
                            Label(isXfinity ? "Approve $55/mo (-$30/mo)" : "Confirm & Finish", systemImage: "checkmark")
                        }
                        .buttonStyle(PennyPrimaryButtonStyle())
                    } else {
                        ProgressView("Penny is on the line…")
                            .tint(PennyPalette.spruce)
                    }
                }
            }
            .padding(20)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(PennyPalette.inkSecondary)
                }
            }
        }
    }

    private func guardrailRow(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(PennyPalette.spruce)
                .frame(width: 22)
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(PennyPalette.ink)
            Spacer()
        }
    }

    private func startPreviewCall() {
        stage = .calling
        visibleLines = 1
        Task {
            for step in 2...transcriptLines.count {
                try? await Task.sleep(for: .milliseconds(850))
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    visibleLines = step
                    if step == transcriptLines.count { stage = .confirm }
                }
            }
        }
    }
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
