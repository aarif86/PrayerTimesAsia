import Foundation

/// What leads the Watch screen and the complications, using the same rule as the phone:
/// while a prayer's time is open that prayer leads with the time left (NOW); from Syuruk
/// to Zohor the next prayer leads (NEXT), never "Sunrise".
struct WatchLead {
    let prayer: Prayer
    let name: String
    /// True for NEXT, false for NOW.
    let isNext: Bool
    /// The moment the countdown runs to: the prayer itself (NEXT) or the end of its time (NOW).
    let target: Date
    /// The clock time to show beside it.
    let targetText: String

    init?(_ snapshot: WidgetSnapshot, at date: Date) {
        guard let next = snapshot.next(after: date),
              let lead = PrayerLead(current: snapshot.current(at: date), next: next) else { return nil }
        prayer = lead.prayer
        isNext = lead.isNext
        name = snapshot.name(lead.prayer, at: lead.time)
        target = lead.isNext ? lead.time : next.time
        targetText = snapshot.format(target)
    }

    /// A shorter name for the small round complication.
    var shortName: String { name.count > 7 ? String(name.prefix(6)) + "." : name }
}
