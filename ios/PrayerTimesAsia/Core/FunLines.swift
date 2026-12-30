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

/// How should we remind you (30 Dec 2026): a voice or style for each day, with optional pet names.
/// Same rule as web/src/core/funLines.ts and android core FunLines.kt.
struct ReminderMix: Equatable, Sendable {
    var mixOn = false
    var picks: [String] = ["classic"]
    var petOn = false
    var pets: [String] = []
}

extension FunLines {
    static let voices = ["classic", "gentle", "encouraging", "mindful", "loving", "caring"]
    static var styles: [String] { themeOrder }
    static let maxPetNames = 3
    static let maxPetLength = 20
    private static let prayerIndex = ["fajr": 0, "dhuhr": 1, "asr": 2, "maghrib": 3, "isha": 4]

    /// Carry the older single choice over to the new settings.
    static func mix(from mode: FunMode) -> ReminderMix {
        switch mode {
        case .surprise: return ReminderMix(mixOn: true, picks: styles)
        case .plain: return ReminderMix()
        default: return ReminderMix(picks: [mode.rawValue])
        }
    }

    /// Only known picks, no repeats. Mix off keeps one. Never empty.
    static func cleanPicks(_ picks: [String], mixOn: Bool) -> [String] {
        let known = Set(voices + styles)
        var out: [String] = []
        for p in picks where known.contains(p) && !out.contains(p) { out.append(p) }
        if out.isEmpty { return ["classic"] }
        return mixOn ? out : [out[0]]
    }

    /// Up to 3 names, trimmed, 20 characters at most, no repeats (any case).
    static func cleanPets(_ pets: [String]) -> [String] {
        var out: [String] = []
        for raw in pets {
            let flat = raw.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
            let t = String(flat.prefix(maxPetLength)).trimmingCharacters(in: .whitespaces)
            if !t.isEmpty && !out.contains(where: { $0.lowercased() == t.lowercased() }) { out.append(t) }
            if out.count == maxPetNames { break }
        }
        return out
    }

    /// Today's pick: one of the ticks, a different one each day.
    static func dayPick(_ picks: [String], day: Int) -> String { picks[mod(day, picks.count)] }

    /// The name goes first, so the first letter drops to lower case, except for the prayer name and "I".
    static func withPetName(_ pet: String, _ line: String, prayerName: String) -> String {
        let keep = line.hasPrefix(prayerName) || line.hasPrefix("I ") || line.hasPrefix("I'")
        guard !keep, let first = line.first else { return "\(pet), \(line)" }
        return "\(pet), " + String(first).lowercased() + line.dropFirst()
    }

    /// The text of one reminder. classic() gives the older plain line.
    static func reminderLine(_ mix: ReminderMix, lang: RamadanContent.Lang, prayer: Prayer, friday: Bool, ramadan: Bool, hijriDay: Int,
                             year: Int, month: Int, day: Int, name: String, iftar: Bool = false, classic: () -> String) -> String {
        let picks = cleanPicks(mix.picks, mixOn: mix.mixOn)
        let d = AlertLines.dayNumber(year: year, month: month, day: day)
        let pick = dayPick(picks, day: d)
        let key = prayer.rawValue
        let idx = prayerIndex[key]
        var line: String?
        var styled = false
        if lang == .en, idx != nil {
            let slot = floorDiv(d, picks.count)
            if styles.contains(pick) && iftar && !(mix.mixOn && ramadan) {
                // The Iftar alert keeps its own words unless the Ramadan set applies.
            } else if styles.contains(pick) {
                styled = true
                if mix.mixOn && prayer == .dhuhr && friday {
                    line = fridayLine(d)
                } else if mix.mixOn && ramadan, let pool = ramadanPool(key) {
                    line = pool[mod(hijriDay - 1, pool.count)]
                } else if let pool = themes[pick]?[key] {
                    line = pool[mod(slot, pool.count)]
                }
            } else if pick != "classic", let pool = tones[pick]?[key] {
                line = pool[mod(slot, pool.count)]
            }
        }
        let text = line.map { $0.replacingOccurrences(of: "{p}", with: name) } ?? classic()
        if (styled && line != nil) || !mix.petOn { return text }
        let pets = cleanPets(mix.pets)
        guard let idx, !pets.isEmpty else { return text }
        return withPetName(pets[mod(d * 5 + idx, pets.count)], text, prayerName: name)
    }
}

extension FunLines {
    /// Does the mix include at least one style (rhyme, bulletin, sun, barakah, arabic)?
    static func mixHasStyle(_ mix: ReminderMix) -> Bool {
        mix.mixOn && cleanPicks(mix.picks, mixOn: true).contains { styles.contains($0) }
    }
}
