import Charts
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

enum NG2 {
    static let canvas = Color(hex: 0x050507), l1 = Color(hex: 0x0B0C10), l2 = Color(hex: 0x111218), l3 = Color(hex: 0x17181F)
    static let hair = Color.white.opacity(0.07), hair2 = Color.white.opacity(0.12)
    static let hairGold = Color(hex: 0xE9CF7A, opacity: 0.22)
    static let t1 = Color(hex: 0xF5F1E8), t2 = Color(hex: 0xC9C3B5), t3 = Color(hex: 0x8E8A80), t4 = Color(hex: 0x6E6A62)
    static let gold = Color(hex: 0xD4AF37), goldPale = Color(hex: 0xE9CF7A), goldDeep = Color(hex: 0xA88424), goldInk = Color(hex: 0x1A1408)
    static let brushed = LinearGradient(stops: [
        .init(color: Color(hex: 0xF0DC9A), location: 0),
        .init(color: Color(hex: 0xE9CF7A), location: 0.18),
        .init(color: Color(hex: 0xD4AF37), location: 0.52),
        .init(color: Color(hex: 0xA88424), location: 1)
    ], startPoint: .top, endPoint: .bottom)
    static let gPos = Color(hex: 0x2DD4BF), gPosBar = Color(hex: 0x0EA5E9)
    static let gNeg = Color(hex: 0xF43F5E), gNegText = Color(hex: 0xFB7185)
    static let posNum = Color(hex: 0x9FE7DD), negNum = Color(hex: 0xF3B4BF)
    static let callWall = Color(hex: 0x38BDF8), flipAmber = Color(hex: 0xFBBF24)
    static let amber = Color(hex: 0xF59E0B), live = Color(hex: 0x10B981)
}

enum NG {
    static let canvas = Color(hex: 0x000000), s1 = Color(hex: 0x0E1014), s2 = Color(hex: 0x15181E)
    static let hair = Color(hex: 0x262A34), hair2 = Color(hex: 0x3A4152)
    static let t1 = Color(hex: 0xF2F4F8), t2 = Color(hex: 0xA3A9B6), t3 = Color(hex: 0x6B7280)
    static let sky = Color(hex: 0x0EA5E9), teal = Color(hex: 0x2DD4BF), emerald = Color(hex: 0x10B981)
    static let crimson = Color(hex: 0xF43F5E), coral = Color(hex: 0xFB7185), amber = Color(hex: 0xF59E0B), flipAmber = Color(hex: 0xFBBF24)
    static let newBlue = Color(hex: 0x0284C7), newText = Color(hex: 0x38BDF8)
    static let posNum = Color(hex: 0x9FE7DD), negNum = Color(hex: 0xF3B4BF), flipPill = Color(hex: 0x1F2430)
    static let em = Color(hex: 0xA78BFA)
    static let hairline: CGFloat = 0.5
}

extension Font {
    static func ui(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w) }
    static func mono(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w, design: .monospaced).monospacedDigit() }
}

extension Color {
    static let neutroCanvas = Color.black
    static let neutroElevated = Color(red: 14 / 255, green: 16 / 255, blue: 20 / 255)
    static let neutroCard = Color(red: 21 / 255, green: 24 / 255, blue: 30 / 255)
    static let neutroHair = Color(red: 38 / 255, green: 42 / 255, blue: 52 / 255)
    static let neutroTeal = Color(red: 0x2D / 255, green: 0xD4 / 255, blue: 0xBF / 255)
    static let neutroSky = Color(red: 0x0E / 255, green: 0xA5 / 255, blue: 0xE9 / 255)
    static let neutroCrimson = Color(red: 0xF4 / 255, green: 0x3F / 255, blue: 0x5E / 255)
    static let neutroCoral = Color(red: 0xFB / 255, green: 0x71 / 255, blue: 0x85 / 255)
    static let neutroAmber = Color(red: 0xF5 / 255, green: 0x9E / 255, blue: 0x0B / 255)
    static let neutroEmerald = Color(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255)
    static let neutroFlip = Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
    static let neutroFresh = Color(red: 0x02 / 255, green: 0x84 / 255, blue: 0xC7 / 255)
    static let neutroText1 = Color(red: 0xF2 / 255, green: 0xF4 / 255, blue: 0xF8 / 255)
    static let neutroText2 = Color(red: 0xA3 / 255, green: 0xA9 / 255, blue: 0xB6 / 255)
    static let neutroText3 = Color(red: 0x6B / 255, green: 0x72 / 255, blue: 0x80 / 255)
}

enum Theme {
    static let canvas = NG2.canvas
    static let elevated = NG2.l1
    static let card = NG2.l2
    static let hair = NG2.hair
    static let teal = NG2.gPos
    static let sky = NG2.gPosBar
    static let crimson = NG2.gNeg
    static let coral = NG2.gNegText
    static let amber = NG2.amber
    static let emerald = NG2.live
    static let flip = NG2.flipAmber
    static let fresh = NG2.callWall
    static let text1 = NG2.t1
    static let text2 = NG2.t2
    static let text3 = NG2.t3
    static let gold = NG2.gold
    static let goldPale = NG2.goldPale

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }
    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

struct CardSurface: ViewModifier {
    var radius: CGFloat = 20
    var premium: Bool = false
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x101116), Color(hex: 0x0B0C10)], startPoint: .top, endPoint: .bottom))
            }
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.hair, lineWidth: 0.5))
            .overlay(alignment: .top) {
                if premium {
                    LinearGradient(colors: [.clear, NG2.goldPale.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(height: 1)
                        .padding(.horizontal, 18)
                }
            }
    }
}

extension View {
    func card(_ radius: CGFloat = 20, premium: Bool = false) -> some View { modifier(CardSurface(radius: radius, premium: premium)) }

    /// v2 section caption: 11 pt semibold, +0.14 em, gold.
    func sectionCaption() -> some View {
        font(Theme.sans(11, .semibold)).tracking(1.54).foregroundStyle(NG2.goldPale.opacity(0.9))
    }

    /// Chart scrubbing swallows the page drag. UI tests need that drag to scroll.
    @ViewBuilder func chartScrubX<T: Plottable>(_ value: Binding<T?>) -> some View {
        if ProcessInfo.processInfo.arguments.contains("-uitest") {
            self
        } else {
            self.chartXSelection(value: value)
        }
    }

    @ViewBuilder func chartScrubY<T: Plottable>(_ value: Binding<T?>) -> some View {
        if ProcessInfo.processInfo.arguments.contains("-uitest") {
            self
        } else {
            self.chartYSelection(value: value)
        }
    }
    /// Keeps the last row above the floating dock.
    func clearsDock() -> some View {
        contentMargins(.bottom, 140, for: .scrollContent)
    }
}

/// A one-point marker the UI test can measure against the tab bar, plus room so that marker clears the dock.
struct ScreenTail: View {
    var id: String
    var body: some View {
        VStack(spacing: 0) {
            Text(id)
                .font(Theme.sans(9))
                .foregroundStyle(Theme.canvas)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(id)
                .accessibilityLabel(id)
            Color.clear.frame(height: 120)
        }
    }
}
