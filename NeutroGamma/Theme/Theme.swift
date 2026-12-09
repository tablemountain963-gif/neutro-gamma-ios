import SwiftUI

enum Theme {
    static let canvas = Color.black
    static let elevated = Color(red: 14 / 255, green: 16 / 255, blue: 20 / 255)
    static let card = Color(red: 21 / 255, green: 24 / 255, blue: 30 / 255)
    static let hair = Color(red: 38 / 255, green: 42 / 255, blue: 52 / 255)
    static let teal = Color(red: 0x2D / 255, green: 0xD4 / 255, blue: 0xBF / 255)
    static let sky = Color(red: 0x0E / 255, green: 0xA5 / 255, blue: 0xE9 / 255)
    static let crimson = Color(red: 0xF4 / 255, green: 0x3F / 255, blue: 0x5E / 255)
    static let coral = Color(red: 0xFB / 255, green: 0x71 / 255, blue: 0x85 / 255)
    static let amber = Color(red: 0xF5 / 255, green: 0x9E / 255, blue: 0x0B / 255)
    static let emerald = Color(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255)
    static let flip = Color(red: 0xFB / 255, green: 0xBF / 255, blue: 0x24 / 255)
    static let fresh = Color(red: 0x02 / 255, green: 0x84 / 255, blue: 0xC7 / 255)
    static let text1 = Color(red: 0xF2 / 255, green: 0xF4 / 255, blue: 0xF8 / 255)
    static let text2 = Color(red: 0xA3 / 255, green: 0xA9 / 255, blue: 0xB6 / 255)
    static let text3 = Color(red: 0x6B / 255, green: 0x72 / 255, blue: 0x80 / 255)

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
}
