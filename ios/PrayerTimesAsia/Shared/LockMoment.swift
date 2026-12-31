import Foundation

// What the Lock Screen widgets say, moment by moment. WidgetLock draws it.

/// What a Lock Screen widget counts to: the next prayer. In Ramadan it is Berbuka from Subuh to Maghrib, and
/// Imsak once only Subuh is left. Isyak keeps its turn, and so does Subuh in the minutes after Imsak.
struct LockNext {
    let name: String
    let time: Date
    /// When the wait began: the prayer before it, or Imsak and Maghrib in Ramadan.
    let from: Date

    init?(_ s: WidgetSnapshot, at now: Date) {
        guard let next = s.next(after: now) else { return nil }
        let open = s.current(at: now)
        // Imsak only when it comes first: two nights before Ramadan there is still a Subuh in between.
        if let fast = s.fastMoment(at: now), fast.kind == .imsak ? fast.time < next.time : next.prayer != .fajr {
            (name, time) = (fast.label, fast.time)
            from = (fast.kind == .berbuka ? s.fasts?.first { $0.berbuka > now }?.imsak : open?.time) ?? now
        } else {
            (name, time) = (s.name(next.prayer, at: next.time), next.time)
            // Waiting for the second Jumaat: the wait began at Syuruk, not at the first Jumaat.
            let second = next.prayer == open?.prayer
            from = (second ? s.timeline.last { $0.prayer == .sunrise && $0.time <= now }?.time : open?.time) ?? now
        }
    }

    /// How much of the wait is over, 0 to 1.
    func done(at now: Date) -> Double {
        let whole = time.timeIntervalSince(from)
        return whole > 0 ? min(1, max(0, now.timeIntervalSince(from) / whole)) : 1
    }

    /// The Grid: the day of the next prayer, so after Isyak these are tomorrow's times.
    static func grid(_ s: WidgetSnapshot, at now: Date) -> (day: PrayerDay, next: (prayer: Prayer, time: Date))? {
        guard let next = s.next(after: now) else { return nil }
        // By its own times, because in a northern summer Isyak can be after midnight.
        guard let day = s.days.compactMap(\.prayerDay).first(where: { $0.time(next.prayer) == next.time }) ?? s.day(containing: now) else { return nil }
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
        // The second Jumaat has just begun.
        if let second = SecondJumuah.chosen, (0..<startedFor).contains(now.timeIntervalSince(second)) {
            return .started(name: s.name(.dhuhr, at: second))
        }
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
        // Keeps an Arabic or Urdu name from pulling the numbers beside it out of order.
        func own(_ word: String) -> String { s.naming.isRightToLeft ? "\u{2068}\(word)\u{2069}" : word }
        if self == .hijri {
            guard let next = LockNext(s, at: now) else { return nil }
            let h = Hijri.date(now, timeZone: s.timeZone, adjustment: s.hijriAdjustment ?? 0)
            return ("\(mark) \(own(next.name)) \(clock(next.time))", nil, "\(h.day) \(own(s.naming.hijriMonths[max(0, min(11, h.month - 1))]))")
        }
        switch LockMoment.at(now, s) {
        case .started(let name): return ("\(mark) " + W("notify.timeFor", ["name": own(name)]), nil, nil)
        case .ends(let name, let end): return ("\(mark) " + W("widget.endsAt", ["name": own(name), "time": clock(end)]), end, nil)
        case .next(let name, let time): return ("\(mark) \(own(name)) \(clock(time))", time, nil)
        case nil: return nil
        }
    }
}
