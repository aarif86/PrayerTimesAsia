import SwiftUI

/// The five looks on the big screen. Colours follow the dark side of the phone looks (Design/Look.swift).
/// A look changes colour, corner shape and text weight only. The layout stays the same.
enum TVLook: String, CaseIterable {
    case gold, centre, sunPath, bands, simple

    var title: String {
        switch self {
        case .gold: "Calm Gold"
        case .centre: "Centre Dial"
        case .sunPath: "Sun Path"
        case .bands: "Colour Bands"
        case .simple: "Big and Simple"
        }
    }

    var accent: Color {
        switch self {
        case .gold: Color(hex: 0xE2B65A)
        case .bands: Color(hex: 0xF2A65A)
        default: Color(hex: 0xF7BD8F)
        }
    }

    var text: Color { self == .bands ? Color(hex: 0xF4F2EE) : (self == .simple ? .white : Color(hex: 0xEEF0FA)) }
    var secondary: Color { self == .bands ? Color(hex: 0xC7C7CC) : (self == .simple ? Color(hex: 0xDDE0F2) : Color(hex: 0xB9C0E2)) }

    var background: [Color] {
        switch self {
        case .gold: [Color(hex: 0x0B0F2A), Color(hex: 0x151A45)]
        case .centre: [Color(hex: 0x241F66), Color(hex: 0x4D4B9C)]
        case .sunPath: [Color(hex: 0x1A1650), Color(hex: 0x3B3A86)]
        case .bands: [Color(hex: 0x232326), Color(hex: 0x232326)]
        case .simple: [Color(hex: 0x0B0F2A), Color(hex: 0x1B2055)]
        }
    }

    /// Row highlight corner: square in Colour Bands, round everywhere else.
    var corner: CGFloat { self == .bands ? 0 : 18 }
    /// Big and Simple makes the words heavier.
    var rowWeight: Font.Weight { self == .simple ? .semibold : .regular }

    static let key = "tv.look.v1"
    static func load() -> TVLook { TVLook(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .gold }
    func save() { UserDefaults.standard.set(rawValue, forKey: Self.key) }
    var next: TVLook {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}
