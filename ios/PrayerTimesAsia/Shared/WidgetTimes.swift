import Foundation

/// When a widget's picture changes. iPhone draws every one of these up front before it shows a new widget, so
/// a long list means grey bars: 230 big cards once took 16 s of CPU, and on 31 Dec 2026 Day strip stood grey
/// for up to a minute with about 300. Keep the list short, and ask again every few hours instead.
enum WidgetTimes {
    private static let hour: TimeInterval = 3600

    /// The pictures for the next 12 hours, and when to ask for the next list. The first hours are the exact ones;
    /// the rest are only there in case iPhone is late asking again.
    ///
    /// In the last hour before a prayer the countdown ticks by itself, so a picture every 15 minutes is enough
    /// (the ring's dot moves on). `everyMinute` is for the Large widgets, whose countdown is plain text.
    /// `hourly` is for the Hijri calendar, which has no countdown: only its backdrop and its day change.
    /// `countsItself`: iPhone's clock counts the minutes (WidgetText.countsItself), so a picture is only needed when the
    /// prayer changes and to move the dot on the ring.
    static func plan(_ snapshot: WidgetSnapshot?, from now: Date = .now, everyMinute asked: Bool = false,
                     hourly: Bool = false, countsItself: Bool = false) -> (dates: [Date], reload: Date) {
        let everyMinute = asked && !countsItself
        let end = now.addingTimeInterval(12 * hour)
        // Every moment a countdown can run to.
        var changes = ((snapshot?.lastNight ?? []) + (snapshot?.timeline ?? [])).map(\.time) + (snapshot?.fasts ?? []).flatMap { [$0.imsak, $0.berbuka] }
        if let second = SecondJumuah.at(now: now) { changes.append(second) }
        changes = changes.filter { $0 > now && $0 < end.addingTimeInterval(hour) }

        var dates = Set<Date>([now])
        // Right at each change, and an hour before it, when the countdown starts to tick.
        for change in changes { dates.formUnion([change, change.addingTimeInterval(-hour)].filter { $0 > now && $0 < end }) }
        // The new day's times and dates, right at midnight.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = snapshot?.timeZone ?? .current
        if let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)), midnight < end { dates.insert(midnight) }

        // Whether the countdown on show ticks by itself. In Ramadan one widget may count to Berbuka and another
        // to the next prayer, so both must be inside their last hour.
        func ticks(_ t: Date) -> Bool {
            guard !everyMinute, let next = snapshot?.next(after: t)?.time, next.timeIntervalSince(t) <= hour else { return false }
            guard let fast = snapshot?.fastMoment(at: t)?.time else { return true }
            return fast.timeIntervalSince(t) <= hour
        }
        let start = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.up) * 60)
        let stops = everyMinute ? changes + changes.map { $0.addingTimeInterval(-hour) } : changes
        var t = start
        while t < end {
            dates.insert(t)
            let age = t.timeIntervalSince(now)
            // Large has no ticking countdown to fall back on when iPhone is late asking again.
            let plainLastHour = everyMinute && changes.contains { $0 > t && $0.timeIntervalSince(t) <= hour }
            let step = t.addingTimeInterval(hourly ? hour : countsItself ? (age >= 3 * hour ? 1800 : 900) : age >= 3 * hour && plainLastHour ? 600 : age >= 6 * hour ? 1800 : age >= 3 * hour || ticks(t) ? 900 : 300)
            // Never step over a change (or, for Large, the start of a last hour): new steps begin there.
            t = stops.filter { $0 > t && $0 < step }.min() ?? step
        }

        var reload = now.addingTimeInterval(3 * hour)
        if everyMinute {
            // The first half hour of minutes that fall in a last hour, then a new list.
            var minute = start, count = 0
            while minute < reload, count < 30 {
                if changes.contains(where: { $0 > minute && $0.timeIntervalSince(minute) <= hour }) {
                    dates.insert(minute)
                    count += 1
                }
                minute += 60
            }
            if count == 30 { reload = minute }
        }
        return (dates.sorted(), reload)
    }

    /// The pictures for the Lock Screen: a minute apart in a last hour, because the countdown there reads "17 min",
    /// and one more when "Time for Asar" is over. `ticks` marks a picture that has to stand longer than a minute,
    /// so it uses the live timer in a last hour instead of words that would fall behind.
    static func lock(_ snapshot: WidgetSnapshot?, from now: Date = .now) -> (pictures: [(date: Date, ticks: Bool)], reload: Date) {
        let base = Self.plan(snapshot, from: now, everyMinute: true)
        let begins = ((snapshot?.lastNight ?? []) + (snapshot?.timeline ?? [])).filter { $0.prayer != .sunrise }.map(\.time)
        let over = (begins + [SecondJumuah.chosen].compactMap { $0 }).map { $0.addingTimeInterval(LockMoment.startedFor) }
        let dates = Set(base.dates + over.filter { $0 > now && $0 < now.addingTimeInterval(12 * hour) }).sorted()
        let pictures = dates.indices.map { i in
            (date: dates[i], ticks: i + 1 == dates.count || dates[i + 1].timeIntervalSince(dates[i]) > 61)
        }
        return (pictures, base.reload)
    }
}
