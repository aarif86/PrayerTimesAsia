import Foundation

/// "Match my masjid": a few minutes earlier or later for one prayer, only where
/// the times are worked out on the phone (formula or calculated). Where the app
/// copies an authority's published timetable, or a masjid's own timetable, the
/// times are never edited. Imsak and sunrise are never moved.
///
/// Same rules as web/src/core/nudge.ts and android core Nudge.kt. Stored as
/// minutes by prayer name, so the saved settings read the same everywhere.
enum Nudge {
    static let maxMinutes = 10
    static let prayers: [Prayer] = Prayer.obligatory

    static func allowed(_ kind: TimeKind) -> Bool { kind == .formula || kind == .calculated }

    static func clamp(_ n: Int) -> Int { max(-maxMinutes, min(maxMinutes, n)) }

    /// Only the prayers with a non-zero nudge, clamped; anything else is dropped.
    static func clean(_ n: [String: Int]) -> [String: Int] {
        var out: [String: Int] = [:]
        for p in prayers {
            let v = clamp(n[p.rawValue] ?? 0)
            if v != 0 { out[p.rawValue] = v }
        }
        return out
    }

    /// "+2" or "−3" for the screen.
    static func label(_ m: Int) -> String { (m > 0 ? "+" : "\u{2212}") + String(abs(m)) }

    /// The day with each nudged prayer moved; the same day when there is nothing to move.
    static func apply(_ day: PrayerDay, _ nudges: [String: Int]) -> PrayerDay {
        let moved = clean(nudges)
        if moved.isEmpty { return day }
        var times = day.times
        var minutes: [Prayer: Int] = [:]
        for p in prayers {
            guard let m = moved[p.rawValue], let t = times[p] else { continue }
            times[p] = t.addingTimeInterval(Double(m) * 60)
            minutes[p] = m
        }
        var out = day
        out.times = times
        out.nudged = minutes
        return out
    }
}
