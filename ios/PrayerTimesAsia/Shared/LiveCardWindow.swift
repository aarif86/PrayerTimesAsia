import Foundation

/// When the Lock Screen prayer card shows: from one hour before a prayer until that
/// prayer ends (the next time in the list begins). Syuruk starts no prayer, so there is
/// no card for it, and the card is gone between Syuruk and the hour before Zohor.
/// Isha ends at local midnight, or at Subuh if that comes sooner.
struct LiveCardWindow: Equatable, Sendable {
    /// How long before the prayer the card appears.
    static let lead: TimeInterval = 3600

    let prayer: Prayer
    let startsAt: Date
    let endsAt: Date

    var opensAt: Date { startsAt.addingTimeInterval(-Self.lead) }

    /// Every window the snapshot covers, in order.
    static func all(_ snapshot: WidgetSnapshot) -> [LiveCardWindow] {
        let times = snapshot.timeline
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = snapshot.timeZone
        var windows: [LiveCardWindow] = []
        for (index, entry) in times.enumerated() where entry.prayer.isObligatory && index + 1 < times.count {
            var end = times[index + 1].time
            if entry.prayer == .isha,
               let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: entry.time)) {
                end = min(end, midnight)
            }
            windows.append(LiveCardWindow(prayer: entry.prayer, startsAt: entry.time, endsAt: end))
        }
        return windows
    }

    /// The window that is open at `now`, if any.
    static func current(_ snapshot: WidgetSnapshot, at now: Date) -> LiveCardWindow? {
        all(snapshot).first { $0.opensAt <= now && now < $0.endsAt }
    }
}
