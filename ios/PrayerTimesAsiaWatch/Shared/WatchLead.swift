import SwiftUI

/// What leads the Watch screen and the watch face widgets: the same answer as the phone's widgets
/// (`WidgetNow`). While a prayer is open it leads with the time left, from Syuruk the next prayer leads,
/// after midnight Isyak is still open, and in Ramadan it counts to Iftar by day and Imsak at night.
struct WatchLead {
    let prayer: Prayer
    let name: String
    /// The moment the countdown runs to.
    let target: Date
    /// The words around the time: ("", " left"), ("", " to go").
    let words: (before: String, after: String)

    init?(_ snapshot: WidgetSnapshot, at date: Date) {
        guard let now = WidgetNow(snapshot, at: date) else { return nil }
        (prayer, name, target, words) = (now.prayer, now.name, now.until, now.words)
    }

    /// "left" or "to go" on its own, for the line under the number.
    var word: String { (words.before + words.after).trimmingCharacters(in: .whitespaces) }

    /// "1h 9m", "9m"; in the app the last 5 minutes read "4:59", the same as the phone's Prayer screen.
    static func short(_ seconds: TimeInterval, ticking: Bool = true) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        let uh = W("phone.unit.h"), um = W("phone.unit.m")
        if ticking && s <= 300 { return String(format: "%d:%02d", s / 60, s % 60) }
        let minutes = max(1, (s + 59) / 60)
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? "\(h)\(uh) \(m)\(um)" : "\(m)\(um)"
    }

    /// How long before the target the watch face counts live seconds. Before that it reads "1h 34m".
    static let liveWindow: TimeInterval = 3600

    /// The countdown on a watch face. A live timer in the last hour, so a late refresh never shows a wrong
    /// number when it matters most.
    func countdown(from date: Date) -> Text {
        let left = target.timeIntervalSince(date)
        guard left > 0, left <= WatchLead.liveWindow else { return Text(WatchLead.short(left, ticking: false)) }
        return Text(timerInterval: date...target, pauseTime: nil, countsDown: true, showsHours: false)
    }
}

extension PrayerDay {
    /// The start of this day where the times are for.
    func midnight(_ timeZone: TimeZone) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.startOfDay(for: time(.dhuhr))
    }
}

/// When the watch face widgets need a new picture.
enum WatchTimeline {
    /// Every minute for the next hour and a half while the number reads "1h 34m" (in the last hour it counts by
    /// itself, and only the dot needs moving), then every 5 minutes for 8 hours in case the Watch is late to
    /// ask again, and right on each prayer, each fast and midnight.
    static func dates(_ snapshot: WidgetSnapshot, from now: Date) -> [Date] {
        let end = now.addingTimeInterval(8 * 3600)
        var out = Set<Date>([now])
        let minute = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60)
        for i in 1...480 {
            let d = minute.addingTimeInterval(Double(i) * 60)
            if i % 5 == 0 { out.insert(d); continue }
            if i <= 90, let lead = WatchLead(snapshot, at: d), lead.target.timeIntervalSince(d) >= WatchLead.liveWindow { out.insert(d) }
        }
        var turns = snapshot.timeline.map(\.time) + (snapshot.fasts ?? []).flatMap { [$0.imsak, $0.berbuka] }
        turns += snapshot.days.compactMap { $0.prayerDay?.midnight(snapshot.timeZone) }
        if let second = SecondJumuah.at(now: now) { turns.append(second) }
        for t in turns {
            // The moment itself, and the moment its live count begins.
            for d in [t, t.addingTimeInterval(-WatchLead.liveWindow)] where d > now && d < end { out.insert(d) }
        }
        return out.sorted()
    }
}
