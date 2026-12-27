import SwiftUI

enum PennyPalette {
    static let canvasTop = Color(red: 0.886, green: 0.949, blue: 0.918)     // #E2F2EA
    static let canvasMid = Color(red: 0.937, green: 0.965, blue: 0.949)     // #EFF6F2
    static let canvasBase = Color(red: 0.961, green: 0.965, blue: 0.973)    // #F5F6F8
    static let surface = Color.white
    static let surfaceSubtle = Color(red: 0.973, green: 0.980, blue: 0.988) // #F8FAFC
    static let hairline = Color(red: 0.902, green: 0.922, blue: 0.941)      // #E6EBF0

    static let spruce = Color(red: 0.098, green: 0.420, blue: 0.322)        // #196B52
    static let spruceDeep = Color(red: 0.071, green: 0.329, blue: 0.251)    // #125440
    static let spruceTint = Color(red: 0.922, green: 0.961, blue: 0.941)    // #EBF5F0
    static let spruceBorder = Color(red: 0.776, green: 0.890, blue: 0.843)  // #C6E3D7

    static let ink = Color(red: 0.059, green: 0.090, blue: 0.165)           // #0F172A
    static let inkSecondary = Color(red: 0.392, green: 0.455, blue: 0.545)  // #64748B
    static let inkMuted = Color(red: 0.580, green: 0.639, blue: 0.722)      // #94A3B8

    static let amberBg = Color(red: 0.996, green: 0.969, blue: 0.902)       // #FEF7E6
    static let amberBorder = Color(red: 0.957, green: 0.863, blue: 0.675)   // #F4DCAC
    static let amberInk = Color(red: 0.573, green: 0.251, blue: 0.055)      // #92400E
    static let amberAccent = Color(red: 0.706, green: 0.325, blue: 0.035)   // #B45309

    static let coralRed = Color(red: 0.863, green: 0.149, blue: 0.149)      // #DC2626
    static let copper = Color(red: 0.831, green: 0.400, blue: 0.196)        // #D46632
    static let skyBlue = Color(red: 0.055, green: 0.647, blue: 0.914)       // #0EA5E9
    static let cobalt = Color(red: 0.145, green: 0.388, blue: 0.922)        // #2563EB

    static var daylightBackground: some View {
        LinearGradient(
            stops: [
                .init(color: canvasTop, location: 0.0),
                .init(color: canvasMid, location: 0.16),
                .init(color: canvasBase, location: 0.38),
                .init(color: canvasBase, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

/// Bespoke woven coin-orbit "P" mark - exact analytical geometry (zero sparkles).
struct PennyBrandMark: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 100.0
        let ox = rect.midX - 50.0 * s
        let oy = rect.midY - 50.0 * s
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: ox + x * s, y: oy + y * s)
        }

        var p = Path()

        // 1. Outer circular coin-orbit ribbon (r=40, half-width=5 -> rOut=45, rIn=35, clean knockout around stem 128°..450°)
        let center = pt(50, 50)
        p.addArc(center: center, radius: 45 * s, startAngle: .degrees(128), endAngle: .degrees(450), clockwise: false)
        p.addLine(to: pt(50, 85))
        p.addArc(center: center, radius: 35 * s, startAngle: .degrees(450), endAngle: .degrees(128), clockwise: true)
        p.closeSubpath()

        // 2. Architectural woven "P" ribbon (stem x=37, bowl center (53.5, 40.5), r=16.5, hw=5.2)
        let bowlCenter = pt(53.5, 40.5)
        let rOut: CGFloat = 21.7 * s
        let rIn: CGFloat = 11.3 * s
        let capR: CGFloat = 5.2 * s

        p.move(to: pt(31.8, 88.5))
        p.addLine(to: pt(31.8, 40.5))
        p.addArc(center: bowlCenter, radius: rOut, startAngle: .degrees(180), endAngle: .degrees(450), clockwise: false)
        p.addLine(to: pt(53.0, 62.2))
        p.addArc(center: pt(53.0, 57.0), radius: capR, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        p.addLine(to: pt(53.5, 51.8))
        p.addArc(center: bowlCenter, radius: rIn, startAngle: .degrees(450), endAngle: .degrees(180), clockwise: true)
        p.addLine(to: pt(42.2, 88.5))
        p.addArc(center: pt(37.0, 88.5), radius: capR, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.closeSubpath()

        return p
    }
}

/// Sculptural Penny emblem with subtle top specular highlight and ambient spruce glow.
struct PennyEmblemBadge: View {
    var size: CGFloat = 56
    var cornerRadius: CGFloat = 16

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.125, green: 0.490, blue: 0.376),
                            PennyPalette.spruce,
                            PennyPalette.spruceDeep
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.35), Color.white.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: PennyPalette.spruce.opacity(0.32), radius: size * 0.28, x: 0, y: size * 0.14)

            PennyBrandMark()
                .fill(Color.white)
                .frame(width: size * 0.64, height: size * 0.64)
        }
        .frame(width: size, height: size)
    }
}

/// Official brand logo container with crisp squircle mask and hairline inner edge.
struct BrandLogoView: View {
    enum Kind {
        case asset(String)
        case iCloud
        case appleCalendar
        case utility(String)
    }

    let kind: Kind
    var size: CGFloat = 34
    var cornerRadius: CGFloat = 9

    var body: some View {
        Group {
            switch kind {
            case .asset(let name):
                Image("logo-\(name)")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5)
                    )
            case .iCloud:
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color(red: 0.937, green: 0.965, blue: 1.0))
                    Image(systemName: "icloud.fill")
                        .font(.system(size: size * 0.48, weight: .semibold))
                        .foregroundStyle(PennyPalette.skyBlue)
                }
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color(red: 0.859, green: 0.918, blue: 0.996), lineWidth: 0.75)
                )
            case .appleCalendar:
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.white)
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(PennyPalette.coralRed)
                            .frame(height: size * 0.30)
                        Spacer(minLength: 0)
                        Text("26")
                            .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
                            .foregroundStyle(PennyPalette.ink)
                        Spacer(minLength: 0)
                    }
                }
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5)
                )
            case .utility(let category):
                let style = Self.utilityBadgeStyle(for: category)
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(style.bg)
                    Image(systemName: style.symbol)
                        .font(.system(size: size * 0.46, weight: .semibold))
                        .foregroundStyle(style.fg)
                }
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(style.fg.opacity(0.18), lineWidth: 0.75)
                )
            }
        }
    }

    private static func utilityBadgeStyle(for category: String) -> (symbol: String, fg: Color, bg: Color) {
        switch category.lowercased() {
        case "electricity":
            return ("bolt.fill", Color(red: 0.851, green: 0.467, blue: 0.024), PennyPalette.amberBg)
        case "gas":
            return ("flame.fill", Color(red: 0.918, green: 0.345, blue: 0.047), Color(red: 1.0, green: 0.953, blue: 0.918))
        case "water":
            return ("drop.fill", PennyPalette.skyBlue, Color(red: 0.929, green: 0.976, blue: 1.0))
        case "waste":
            return ("leaf.fill", PennyPalette.spruce, PennyPalette.spruceTint)
        case "internet":
            return ("wifi", PennyPalette.cobalt, Color(red: 0.937, green: 0.965, blue: 1.0))
        default:
            return ("house.fill", PennyPalette.spruce, PennyPalette.spruceTint)
        }
    }
}

/// Layered Apple-grade card surface with subtle elevation and hairline specular rim.
struct PennyCard<Content: View>: View {
    var padding: CGFloat = 16
    var tintBorder: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(PennyPalette.surface)
                    .shadow(color: Color.black.opacity(0.045), radius: 14, x: 0, y: 6)
                    .shadow(color: Color.black.opacity(0.02), radius: 2, x: 0, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(tintBorder ? PennyPalette.spruceBorder : PennyPalette.hairline, lineWidth: tintBorder ? 1 : 0.75)
            )
    }
}

struct PennyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.118, green: 0.471, blue: 0.361),
                                PennyPalette.spruce
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                    )
                    .shadow(color: PennyPalette.spruce.opacity(configuration.isPressed ? 0.14 : 0.28), radius: 14, x: 0, y: 7)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: configuration.isPressed)
    }
}
