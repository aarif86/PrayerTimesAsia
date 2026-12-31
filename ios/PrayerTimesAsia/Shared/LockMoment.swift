import Foundation

// What the Lock Screen widgets say, moment by moment. WidgetLock draws it.

/// What a Lock Screen widget counts to: the next prayer, or in Ramadan Berbuka by day and Imsak at night.
struct LockNext {
    let name: String
    let time: Date
    /// When the wait began: the prayer before it, or Imsak and Maghrib in Ramadan.
    let from: Date

    init?(_ s: WidgetSnapshot, at now: Date) {
        guard let next = s.next(after: now) else { return nil }
        if let fast = s.fastMoment(at: now) {
            (name, time) = (fast.label, fast.time)
            if fast.kind == .berbuka {
                from = s.fasts?.first { $0.berbuka > now }?.imsak ?? now
            } else {
                from = s.timeline.last { $0.prayer == .maghrib && $0.time <= now }?.time
                    ?? s.day(containing: now)?.time(.maghrib).addingTimeInterval(-86_400) ?? now
            }
        } else {
            (name, time) = (s.name(next.prayer, at: next.time), next.time)
            from = s.current(at: now)?.time ?? now
        }
    }

    /// How much of the wait is over, 0 to 1.
    func done(at now: Date) -> Double {
        let whole = time.timeIntervalSince(from)
        return whole > 0 ? min(1, max(0, now.timeIntervalSince(from) / whole)) : 1
    }

    /// The Grid: the day of the next prayer, so after Isyak these are tomorrow's times.
    static func grid(_ s: WidgetSnapshot, at now: Date) -> (day: PrayerDay, next: (prayer: Prayer, time: Date))? {
        guard let next = s.next(after: now), let day = s.day(containing: next.time) ?? s.day(containing: now) else { return nil }
        return (day, next)
    }
}

/// What the line above the clock says right now.
enum LockMoment: Equatable {
    /// The first minutes of a prayer: "Time for Asar".
    case started(name: String)
    /// Subuh is open and Syuruk ends it: "Subuh ends 7:08".
    case ends(name: String, at: Date)
    /// The rest of the day: "Asar 4:34".
    case next(name: String, at: Date)

    /// How long "Time for Asar" stays.
    static let startedFor: TimeInterval = 600

    static func at(_ now: Date, _ s: WidgetSnapshot) -> LockMoment? {
        guard let next = s.next(after: now), let count = LockNext(s, at: now) else { return nil }
        if let open = s.current(at: now), open.prayer != .sunrise {
            // Going to the second Jumaat: the first one's time is not theirs, so keep counting.
            let waiting = next.prayer == open.prayer
            if now.timeIntervalSince(open.time) < startedFor, !waiting {
                return .started(name: s.name(open.prayer, at: open.time))
            }
            if open.prayer == .fajr, next.prayer == .sunrise {
                return .ends(name: s.name(.fajr, at: open.time), at: next.time)
            }
        }
        return .next(name: count.name, at: count.time)
    }
}

/// The three lines above the clock. iPhone writes the date ("Thu 31") in front and puts nothing between,
/// so each line brings its own dot or upright line.
enum LockLine {
    case dot, bar, hijri

    var mark: String { self == .bar ? "|" : "·" }

    /// The words, longest first. iPhone uses the first that fits. `count` marks where the countdown goes.
    func words(_ s: WidgetSnapshot, at now: Date) -> (text: String, until: Date?, hijri: String?)? {
        func clock(_ d: Date) -> String { WidgetText.timeParts(s, d).time }
        if self == .hijri {
            guard let next = LockNext(s, at: now) else { return nil }
            let h = Hijri.date(now, timeZone: s.timeZone, adjustment: s.hijriAdjustment ?? 0)
            return ("\(mark) \(next.name) \(clock(next.time))", nil, "\(h.day) \(s.naming.hijriMonths[max(0, min(11, h.month - 1))])")
        }
        switch LockMoment.at(now, s) {
        case .started(let name): return ("\(mark) " + W("notify.timeFor", ["name": name]), nil, nil)
        case .ends(let name, let end): return ("\(mark) " + W("widget.endsAt", ["name": name, "time": clock(end)]), end, nil)
        case .next(let name, let time): return ("\(mark) \(name) \(clock(time))", time, nil)
        case nil: return nil
        }
    }
}
