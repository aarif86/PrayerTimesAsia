import Foundation

/// What leads the Watch screen and the complications, using the same rule as the phone:
/// while a prayer's time is open that prayer leads with the time left; from Syuruk to
/// Zohor the next prayer leads ("Next prayer, 1h 9m, until Zohor"), never "Sunrise".
struct WatchLead {
    /// The prayer in the lead.
    let prayer: Prayer
    let name: String
    /// True while a prayer's time is open (counting down what is left to pray it).
    let inWindow: Bool
    /// The next prayer, whose start the countdown runs to.
    let nextName: String
    /// The moment the countdown runs to: the end of this prayer's time, or the next prayer's start.
    let target: Date
    /// The clock time to show beside it.
    let targetText: String

    init?(_ snapshot: WidgetSnapshot, at date: Date) {
        guard let next = snapshot.next(after: date),
              let lead = PrayerLead(current: snapshot.current(at: date), next: next) else { return nil }
        prayer = lead.prayer
        inWindow = !lead.isNext
        name = snapshot.name(lead.prayer, at: lead.time)
        nextName = snapshot.name(next.prayer, at: next.time)
        target = next.time
        targetText = snapshot.format(next.time)
    }

    /// A shorter name for the small round complication.
    var shortName: String { name.count > 7 ? String(name.prefix(6)) + "." : name }

    /// The three lines in the middle of the dial, worded as on the phone's Prayer screen.
    func lines(at now: Date) -> (kicker: String, count: String, label: String) {
        let count = WatchLead.short(target.timeIntervalSince(now))
        if inWindow { return (name, count, W("today.leftLabel")) }
        return (W("today.nextPrayer"), count, W("today.untilName", ["name": nextName]))
    }

    /// "1h 9m", "9m"; the last 5 minutes "4:59", the same as the phone's Prayer screen.
    static func short(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        let uh = W("phone.unit.h"), um = W("phone.unit.m")
        if s <= 300 { return String(format: "%d:%02d", s / 60, s % 60) }
        let minutes = (s + 59) / 60
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? "\(h)\(uh) \(m)\(um)" : "\(m)\(um)"
    }
}

extension WidgetSnapshot {
    /// Tomorrow's Subuh, so Isyak's stretch of the ring runs through the night.
    func nextFajr(after day: PrayerDay) -> Date {
        let after = day.time(.isha)
        return timeline.first { $0.prayer == .fajr && $0.time > after }?.time ?? day.time(.fajr).addingTimeInterval(86_400)
    }
}
