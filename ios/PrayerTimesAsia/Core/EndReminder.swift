import Foundation

/// "Before time ends": one quiet reminder shortly before a prayer's time runs out.
/// Optional, Off for every prayer until the person picks a time. Same rules as web
/// core/endReminder.ts and android core EndReminder.kt.
///
/// It only says when the time ends by the chosen timetable. Isyak runs through the
/// night, so its one choice is 30 minutes before Subuh.
enum EndReminder {
    static let choices = [10, 15, 20, 30]
    /// What a prayer switches to the first time the person turns this on.
    static let defaultMinutes = 20
    /// Isyak's only choice, in minutes before Subuh.
    static let ishaMinutes = 30
    static let prayers: [Prayer] = Prayer.obligatory
    static let off: [String: Int] = ["fajr": 0, "dhuhr": 0, "asr": 0, "maghrib": 0, "isha": 0]

    static func choices(for prayer: Prayer) -> [Int] { prayer == .isha ? [ishaMinutes] : choices }

    /// Keep only the five prayers, each with Off or one of its own choices.
    static func clean(_ raw: [String: Int]?) -> [String: Int] {
        var out = off
        for p in prayers {
            if let v = raw?[p.rawValue], choices(for: p).contains(v) { out[p.rawValue] = v }
        }
        return out
    }

    /// The prayer a window runs until, for "Asar is open until Maghrib at 5:17 pm".
    static func next(_ prayer: Prayer) -> Prayer {
        switch prayer {
        case .fajr: return .sunrise
        case .dhuhr: return .asr
        case .asr: return .maghrib
        case .maghrib: return .isha
        default: return .fajr
        }
    }

    /// Minutes left when the reminder fires, or nil for none. A short window (Maghrib can be
    /// just over an hour) never gets a reminder earlier than a third of the way through it.
    static func left(_ w: PrayerWindow, minutes: Int) -> Int? {
        guard minutes > 0 else { return nil }
        let third = Int(w.end.timeIntervalSince(w.start) / 3 / 60)
        let left = w.prayer == .isha ? minutes : min(minutes, third)
        return left >= 1 ? left : nil
    }
}
