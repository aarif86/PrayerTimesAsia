import SwiftUI

/// The five looks' colours on the Watch, the same calm colours as the phone's widgets. The Watch is
/// always dark, but Sun Path and Big and Simple keep their bright sky and white page, as on the phone.
struct WatchLook {
    var background: LinearGradient
    var fg: Color
    var fg2: Color
    var accent: Color
    var rowHighlight: Color
    var isBands = false

    /// Colour Bands paints the page in the prayer's own band colour, as the phone does.
    func pageBackground(_ lead: WatchLead) -> LinearGradient {
        isBands ? WatchLook.page(lead.prayer.calmBand, lead.prayer.calmBand) : background
    }

    private static func page(_ top: Color, _ bottom: Color) -> LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }

    static func of(_ style: TodayStyle?) -> WatchLook {
        switch (style ?? .centre).look {
        case .sunPath:
            WatchLook(background: page(Color(hex6: 0xAFCEE9), Color(hex6: 0xE5EFEE)),
                      fg: Color(hex6: 0x151A45), fg2: Color(hex6: 0x454B78), accent: Color(hex6: 0x7A4B28),
                      rowHighlight: Color(hex6: 0x151A45, 0.12))
        case .bands:
            WatchLook(background: page(Color(hex6: 0x232326), Color(hex6: 0x1B1B1D)),
                      fg: Color(hex6: 0xF4F2EE), fg2: Color(hex6: 0xC7C7CC), accent: .white,
                      rowHighlight: Color.white.opacity(0.14), isBands: true)
        case .simple:
            WatchLook(background: page(.white, Color(hex6: 0xF1F0FA)),
                      fg: Color(hex6: 0x0E1236), fg2: Color(hex6: 0x2E345E), accent: Color(hex6: 0x4B3CBF),
                      rowHighlight: Color(hex6: 0x4B3CBF, 0.12))
        case .gold:
            WatchLook(background: page(Color(hex6: 0x0B0F2A), Color(hex6: 0x151A45)),
                      fg: Color(hex6: 0xEEF0FA), fg2: Color(hex6: 0xA9B2D6), accent: Color(hex6: 0xD4B25A),
                      rowHighlight: Color(hex6: 0xD4B25A, 0.18))
        default:
            WatchLook(background: page(Color(hex6: 0x1E5391), Color(hex6: 0x3770A8)),
                      fg: .white, fg2: Color.white.opacity(0.86), accent: .white,
                      rowHighlight: Color.white.opacity(0.2))
        }
    }
}
