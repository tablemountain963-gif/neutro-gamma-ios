import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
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
    static let canvas = Color.neutroCanvas
    static let elevated = Color.neutroElevated
    static let card = Color.neutroCard
    static let hair = Color.neutroHair
    static let teal = Color.neutroTeal
    static let sky = Color.neutroSky
    static let crimson = Color.neutroCrimson
    static let coral = Color.neutroCoral
    static let amber = Color.neutroAmber
    static let emerald = Color.neutroEmerald
    static let flip = Color.neutroFlip
    static let fresh = Color.neutroFresh
    static let text1 = Color.neutroText1
    static let text2 = Color.neutroText2
    static let text3 = Color.neutroText3

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }
    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

struct CardSurface: ViewModifier {
    var radius: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .background(Theme.elevated, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.hair, lineWidth: 0.5))
    }
}

extension View {
    func card(_ radius: CGFloat = 20) -> some View { modifier(CardSurface(radius: radius)) }
    /// Keeps the last row above the floating dock.
    func clearsDock() -> some View {
        contentMargins(.bottom, 120, for: .scrollContent)
    }
}
