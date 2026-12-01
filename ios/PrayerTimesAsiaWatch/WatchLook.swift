import SwiftUI

/// The five looks' colours on the Watch, taken from the phone's widgets (WidgetLook.swift).
/// The Watch is always dark, but Sun Path and Big and Simple keep their bright sky and
/// white page, as on the phone. The sundial ring keeps its own sky colours in every look.
struct WatchLook {
    var background: LinearGradient
    var fg: Color
    var fg2: Color
    var accent: Color
    var rowHighlight: Color

    /// Colour Bands paints the page in the prayer's own band colour, as the phone does.
    func pageBackground(_ lead: WatchLead) -> LinearGradient {
        guard isBands else { return background }
        let c = WatchLook.band(lead.prayer)
        return LinearGradient(colors: [c, c], startPoint: .top, endPoint: .bottom)
    }

    var isBands = false

    static func band(_ prayer: Prayer) -> Color {
        switch prayer {
        case .fajr: Color(red: 0.13, green: 0.43, blue: 0.36)
        case .sunrise: Color(red: 0.51, green: 0.60, blue: 0.29)
        case .dhuhr: Color(red: 0.70, green: 0.55, blue: 0.11)
        case .asr: Color(red: 0.86, green: 0.47, blue: 0.14)
        case .maghrib: Color(red: 0.88, green: 0.43, blue: 0.33)
        case .isha: Color(red: 0.86, green: 0.31, blue: 0.35)
        }
    }

    static func of(_ style: TodayStyle?) -> WatchLook {
        switch (style ?? .centre).look {
        case .sunPath:
            WatchLook(background: .init(colors: [Color(hex: 0xAFCEE9), Color(hex: 0xE5EFEE)], startPoint: .top, endPoint: .bottom),
                      fg: Color(hex: 0x151A45), fg2: Color(hex: 0x4A5080), accent: Color(hex: 0xB2541F),
                      rowHighlight: Color(hex: 0x151A45, 0.12))
        case .bands:
            WatchLook(background: .init(colors: [Color(hex: 0x232326), Color(hex: 0x1B1B1D)], startPoint: .top, endPoint: .bottom),
                      fg: Color(hex: 0xF4F2EE), fg2: Color(hex: 0xC7C7CC), accent: Color(hex: 0xF2A65A),
                      rowHighlight: Color.white.opacity(0.14), isBands: true)
        case .simple:
            WatchLook(background: .init(colors: [.white, Color(hex: 0xF1F0FA)], startPoint: .top, endPoint: .bottom),
                      fg: Color(hex: 0x0E1236), fg2: Color(hex: 0x2E345E), accent: Color(hex: 0x4B3CBF),
                      rowHighlight: Color(hex: 0x4B3CBF, 0.12))
        case .gold:
            WatchLook(background: .init(colors: [Color(hex: 0x0B0F2A), Color(hex: 0x151A45)], startPoint: .top, endPoint: .bottom),
                      fg: Color(hex: 0xEEF0FA), fg2: Color(hex: 0xA9B2D6), accent: Color(hex: 0xD4B25A),
                      rowHighlight: Color(hex: 0xD4B25A, 0.18))
        default:
            WatchLook(background: .init(colors: [Color(hex: 0x184D7B), Color(hex: 0x3F6479)], startPoint: .top, endPoint: .bottom),
                      fg: .white, fg2: Color.white.opacity(0.75), accent: Color(hex: 0xF7BD8F),
                      rowHighlight: Color.white.opacity(0.18))
        }
    }
}

extension Color {
    init(hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}
