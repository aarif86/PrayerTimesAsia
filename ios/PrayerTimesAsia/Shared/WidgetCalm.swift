import SwiftUI

// Shared by the iPhone widgets, the Apple Watch app and its watch face widgets, so they always say the
// same thing in the same colours. Android and Wear OS use the same values.

/// What a widget says, worked out once for every size and look: the prayer that is open and the time
/// left, or from Syuruk the coming one. In Ramadan it counts to Berbuka by day and Imsak at night.
/// The list lights the same prayer the countdown is about.
struct WidgetNow {
    let prayer: Prayer
    let name: String
    let until: Date
    /// True when the countdown runs to this prayer ("to go"), false when it is open ("left").
    let isNext: Bool
    /// Where the day stands on the list: the open prayer, or the coming one.
    private let base: Int

    init?(_ s: WidgetSnapshot, at date: Date) {
        guard let next = s.next(after: date), let lead = PrayerLead(current: s.current(at: date), next: next) else { return nil }
        base = Prayer.allCases.firstIndex(of: lead.prayer) ?? 0
        if let fast = s.fastMoment(at: date) {
            prayer = fast.kind == .berbuka ? .maghrib : .fajr
            (name, until, isNext) = (fast.label, fast.time, true)
        } else {
            prayer = lead.prayer
            (name, until) = (s.name(lead.prayer, at: lead.time), next.time)
            // Waiting for the second Jumaat: Zohor is open, but the countdown runs to Jumaat, so it is "to go".
            isNext = lead.isNext || next.prayer == lead.prayer
        }
    }

    /// Dimmed on the list: over, and not the one the countdown is about.
    func isPast(_ p: Prayer, day: PrayerDay, at date: Date) -> Bool {
        p != prayer && (Prayer.allCases.firstIndex(of: p) ?? 0) < base && day.time(p) <= date
    }

    /// The words around the time: ("", " left"), ("", " to go").
    var words: (before: String, after: String) { Wsplit(isNext ? "widget.timeToGo" : "widget.timeLeft") }
}

extension Prayer {
    /// The prayer's colour on the widgets: the same hues, softer, with no bright orange.
    var calm: Color {
        switch self {
        case .fajr: Color(hex6: 0x809BE0)
        case .sunrise: Color(hex6: 0xECC778)
        case .dhuhr: Color(hex6: 0xDBA960)
        case .asr: Color(hex6: 0xCD8F66)
        case .maghrib: Color(hex6: 0xCF6B66)
        case .isha: Color(hex6: 0x7568CC)
        }
    }

    /// Its colour in Colour Bands, deep enough for white words.
    var calmBand: Color {
        switch self {
        case .fajr: Color(hex6: 0x336B5E)
        case .sunrise: Color(hex6: 0x7F8F47)
        case .dhuhr: Color(hex6: 0xA18431)
        case .asr: Color(hex6: 0xBD7237)
        case .maghrib: Color(hex6: 0xC9674F)
        case .isha: Color(hex6: 0xC04F59)
        }
    }
}

extension Color {
    init(hex6 hex: UInt32, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}
