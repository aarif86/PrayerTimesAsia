import Foundation

/// "Share your rug": when a rug is finished the Prayer screen offers one soft card, then at most two
/// gentle reminders, then stops. Pure rules only. Nothing here is ever tied to a reward and no feature
/// waits on a share. Same moments and timing as web/src/core/shareNudge.ts, rug moments only on iPhone
/// (no streak or day count cards, and the Ramadan sanctuary rugs are held back).
struct ShareNudge: Codable, Equatable, Sendable {
    /// "rug:3" (third rug finished). Kept for good so a moment is never offered twice.
    var id: String
    var rugId: String?
    var created: TimeInterval
    /// Times the card has been put in front of the person (the first ask and the reminders).
    var shown: Int
    /// Earliest time to show it again.
    var nextAt: TimeInterval
    /// Shared, closed with the cross, or all three asks used up.
    var done: Bool
}

enum ShareNudges {
    static let hour: TimeInterval = 3600
    static let day: TimeInterval = 24 * 3600
    /// The first ask plus two reminders.
    static let maxShows = 3
    /// Wait after the first ask, then after the second.
    static let remindAfter: [TimeInterval] = [day, 3 * day]
    /// Never two cards within this time.
    static let minGap: TimeInterval = 20 * hour
    /// Keep the card away from the minutes before the next prayer.
    static let quietBeforePrayer: TimeInterval = 15 * 60

    static func make(id: String, rugId: String?, now: TimeInterval) -> ShareNudge {
        ShareNudge(id: id, rugId: rugId, created: now, shown: 0, nextAt: now, done: false)
    }

    /// A moment already in the past: kept so it is never offered.
    static func quiet(id: String, now: TimeInterval) -> ShareNudge {
        var n = make(id: id, rugId: nil, now: now)
        n.done = true
        return n
    }

    /// The card to show now, or nil. Respects the switch in Settings and the gap between cards.
    static func due(_ nudges: [String: ShareNudge], now: TimeInterval, lastPromptAt: TimeInterval, enabled: Bool) -> ShareNudge? {
        guard enabled, now - lastPromptAt >= minGap else { return nil }
        return nudges.values
            .filter { !$0.done && $0.shown < maxShows && $0.nextAt <= now }
            .min { $0.created != $1.created ? $0.created < $1.created : $0.id < $1.id }
    }

    /// The card was put in front of the person: count it and set the next reminder (or finish).
    static func afterShown(_ n: ShareNudge, now: TimeInterval) -> ShareNudge {
        var m = n
        m.shown += 1
        m.nextAt = now + (m.shown - 1 < remindAfter.count ? remindAfter[m.shown - 1] : day)
        m.done = m.shown >= maxShows
        return m
    }

    /// The person shared it, or said no more for this moment.
    static func finished(_ n: ShareNudge) -> ShareNudge { var m = n; m.done = true; return m }

    /// The reminder lines are softer than the first ask.
    static func isReminder(_ n: ShareNudge) -> Bool { n.shown > 1 }

    /// The moments to record when the finished rug count changes. First run sets every earlier rug aside
    /// quietly. Later, only the newest finished rug is offered and any older one is set aside.
    /// `rugAt(n)` gives the rug id of the n-th finished rug (1 based).
    static func record(_ nudges: [String: ShareNudge], finished: Int, baselined: Bool, now: TimeInterval,
                       rugAt: (Int) -> String?) -> [String: ShareNudge] {
        var out = nudges
        if finished < 1 { return out }
        for n in 1...finished where out["rug:\(n)"] == nil {
            let id = "rug:\(n)"
            out[id] = (baselined && n == finished) ? make(id: id, rugId: rugAt(n), now: now) : quiet(id: id, now: now)
        }
        return out
    }
}

/// The words on one share card: a headline and a question picked at random, never the same pair twice in a row.
struct SharePair: Equatable, Sendable {
    var head: Int
    var ask: Int
    var key: String { "\(head)-\(ask)" }

    static let heads = 6
    static let asks = 4

    /// A random pair that differs from the last one. `pick(n)` returns 0..<n.
    static func next(after last: String?, pick: (Int) -> Int) -> SharePair {
        for _ in 0..<50 {
            let p = SharePair(head: pick(heads) + 1, ask: pick(asks) + 1)
            if p.key != last { return p }
        }
        return SharePair(head: 1, ask: last == "1-1" ? 2 : 1)
    }
}
