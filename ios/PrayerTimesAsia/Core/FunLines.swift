import Foundation

/// The choice in Settings, Fun reminders. Surprise me is the default.
enum FunMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case surprise, plain, rhyme, bulletin, sun, barakah, arabic
    var id: String { rawValue }
}

/// Fun prayer reminders, approved by Ustaz Aarif Raziff on 5 Dec 2026. Lines live
/// in data/fun-reminder-lines.json (English only for now, Malay and Indonesian
/// keep the plain lines until native writers have done their own).
///
/// One theme for the whole day, picked from the date alone so it works offline
/// and every platform agrees. In Surprise me the day rotates Rhyme, Daily bulletin,
/// Sun talks, Barakah day and Arabic and English, never the same theme two days
/// running, and a line comes back only after about 120 days. Fridays use the Friday set at Jumaat, and Ramadan
/// uses the Ramadan rhyme set, one line per day of the month. A chosen favourite
/// theme is used every day. Plain classic gives back the older lines.
/// Same rule as web/src/core/funLines.ts and android core FunLines.kt.
enum FunLines {
    private static let themeOrder = ["rhyme", "bulletin", "sun", "barakah", "arabic"]

    private static func mod(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
    private static func floorDiv(_ a: Int, _ n: Int) -> Int { a >= 0 ? a / n : -((-a + n - 1) / n) }

    /// The theme in Surprise me on this day (1970-01-01 is day 0). Never the same on two days in a row.
    static func surpriseTheme(day: Int) -> String { themeOrder[mod(day + floorDiv(day, themeOrder.count), themeOrder.count)] }

    /// The fun line for this prayer on this date, or nil when the plain line should be used
    /// (Plain classic, sunrise, or any language but English).
    static func line(_ mode: FunMode, lang: RamadanContent.Lang, prayer: Prayer, friday: Bool, ramadan: Bool, hijriDay: Int,
                     year: Int, month: Int, day: Int, name: String) -> String? {
        guard mode != .plain, lang == .en, prayer != .sunrise else { return nil }
        let d = AlertLines.dayNumber(year: year, month: month, day: day)
        let key = prayer.rawValue
        let line: String
        if mode == .surprise {
            if prayer == .dhuhr && friday {
                line = fridayLine(d)
            } else if ramadan, let pool = ramadanPool(key) {
                line = pool[mod(hijriDay - 1, pool.count)]
            } else {
                guard let pool = themes[surpriseTheme(day: d)]?[key] else { return nil }
                line = pool[mod(floorDiv(d, themeOrder.count), pool.count)]
            }
        } else {
            guard let pool = themes[mode.rawValue]?[key] else { return nil }
            line = pool[mod(d, pool.count)]
        }
        return line.replacingOccurrences(of: "{p}", with: name)
    }

    private static func fridayLine(_ d: Int) -> String { friday[mod(floorDiv(d, 7), friday.count)] }
    private static func ramadanPool(_ key: String) -> [String]? { ramadan[key] }
}
