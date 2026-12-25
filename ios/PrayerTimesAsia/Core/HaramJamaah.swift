import Foundation

/// The wait between the azan and the start of jamaah at Masjidil Haram (Makkah) and
/// Masjid Nabawi (Madinah), so a pilgrim knows roughly how many minutes are left to
/// catch the congregation. Shown only when the phone is in one of the two Harams, or
/// at Masjid Quba, which has its own card and its own iqamah times.
///
/// These gaps are ESTIMATES gathered from reports. No official table for the two
/// Harams was found, and the sources disagree, so each prayer is a range and the
/// words always say "about". See docs/iqamah-haram.md. Same rules in
/// web/src/core/haramJamaah.ts. Android follows.
enum HaramJamaah {
    enum Site: Equatable, Sendable { case makkah, madinah, quba }

    static let madinahCentre = Coordinates(latitude: 24.46727, longitude: 39.61098)
    /// How far from the middle of each Haram still counts as "in the Haram area".
    static let radiusKm = 4.0
    /// Masjid Quba is about 3 km from Masjid Nabawi, inside its circle, so it is checked first and its own circle is small.
    static let qubaCentre = Coordinates(latitude: 24.43917, longitude: 39.61722)
    static let qubaRadiusKm = 1.0

    static func site(at c: Coordinates) -> Site? {
        if Geo.distanceKm(Geo.kaaba, c) <= radiusKm { return .makkah }
        if Geo.distanceKm(qubaCentre, c) <= qubaRadiusKm { return .quba }
        if Geo.distanceKm(madinahCentre, c) <= radiusKm { return .madinah }
        return nil
    }

    struct Gap: Equatable, Sendable {
        let low: Int, high: Int
        /// One usual time (Masjid Quba), not a range.
        var single: Bool { low == high }
    }

    /// Minutes after the azan. Ranges from reports, not an official table.
    /// Masjid Quba uses the Saudi ministry times for all mosques (Subuh 25, Maghrib 10, others 20; Subuh and Isyak 10 in Ramadan).
    static func gap(_ prayer: Prayer, at site: Site, ramadan: Bool = false) -> Gap? {
        if site == .quba {
            switch prayer {
            case .fajr: return ramadan ? Gap(low: 10, high: 10) : Gap(low: 25, high: 25)
            case .dhuhr, .asr: return Gap(low: 20, high: 20)
            case .maghrib: return Gap(low: 10, high: 10)
            case .isha: return ramadan ? Gap(low: 10, high: 10) : Gap(low: 20, high: 20)
            case .sunrise: return nil
            }
        }
        return switch prayer {
        case .fajr: Gap(low: 14, high: 20)
        case .dhuhr: Gap(low: 8, high: 13)
        case .asr: Gap(low: 8, high: 15)
        case .maghrib: Gap(low: 5, high: 8)
        case .isha: Gap(low: 8, high: 13)
        case .sunrise: nil
        }
    }

    /// How early the card appears before the azan. Subuh starts earlier, so the
    /// first call before dawn is covered. No first call is known for Masjid Quba.
    static func lead(_ prayer: Prayer, at site: Site) -> TimeInterval { prayer == .fajr && site != .quba ? 75 * 60 : 20 * 60 }
    /// How long the card stays after the usual latest time.
    static let afterGrace: TimeInterval = 15 * 60
    /// Ramadan Isyak: the card stays this long after the usual latest time (Janazah, then the start of Taraweeh).
    static let taraweehStay: TimeInterval = 45 * 60
    /// Imsak is 10 minutes before Subuh, as the app shows it everywhere else.
    static let imsakBefore: TimeInterval = 10 * 60
    /// Friday: no iqamah wait, the khutbah starts at the azan. The card stays this long after it.
    static let fridayStay: TimeInterval = 45 * 60
    /// Friday: about how long the azan lasts. After this the card says the khutbah is on.
    static let fridayAzan: TimeInterval = 5 * 60

    enum Phase: Equatable, Sendable {
        /// Before the azan. `firstCall` is true before Subuh, when the early wake up call is heard.
        case beforeAzan(prayer: Prayer, azan: Date, firstCall: Bool)
        /// Azan called, jamaah not yet expected (`nearly` in the last 3 minutes).
        case waiting(prayer: Prayer, azan: Date, earliest: Date, latest: Date, nearly: Bool)
        /// The usual time has passed.
        case passed(prayer: Prayer, azan: Date, latest: Date)
        /// Friday Zohor: the khutbah comes right after the azan, no iqamah wait.
        case friday(azan: Date, part: FridayPart)
    }

    enum FridayPart: Equatable, Sendable { case before, azan, khutbah }

    static let prayers: [Prayer] = [.fajr, .dhuhr, .asr, .maghrib, .isha]

    /// What to show right now, or nil when it is not a time to catch jamaah.
    static func phase(now: Date, times: [Prayer: Date], site: Site, isFriday: Bool, ramadan: Bool = false) -> Phase? {
        for p in prayers {
            guard let azan = times[p], let g = gap(p, at: site, ramadan: ramadan) else { continue }
            let earliest = azan.addingTimeInterval(Double(g.low) * 60)
            let latest = azan.addingTimeInterval(Double(g.high) * 60)
            if isFriday && p == .dhuhr {
                if now >= azan.addingTimeInterval(-lead(p, at: site)) && now < azan { return .friday(azan: azan, part: .before) }
                if now >= azan && now < azan.addingTimeInterval(fridayStay) {
                    return .friday(azan: azan, part: now < azan.addingTimeInterval(fridayAzan) ? .azan : .khutbah)
                }
                continue
            }
            if now >= azan.addingTimeInterval(-lead(p, at: site)) && now < azan {
                return .beforeAzan(prayer: p, azan: azan, firstCall: p == .fajr && site != .quba)
            }
            if now >= azan && now <= latest {
                return .waiting(prayer: p, azan: azan, earliest: earliest, latest: latest,
                                nearly: now >= latest.addingTimeInterval(-3 * 60))
            }
            if now > latest && now <= latest.addingTimeInterval(ramadan && p == .isha ? taraweehStay : afterGrace) {
                return .passed(prayer: p, azan: azan, latest: latest)
            }
        }
        return nil
    }

    // MARK: The timeline

    enum Step: Equatable, Sendable { case lead, azan, iqamah, janazah, taraweeh, khutbah, jumaat }

    /// The parts of the line in order, with one more mark than steps: where each part starts, then the end.
    struct Line: Equatable, Sendable {
        let steps: [Step]
        let marks: [Date]

        /// Which part `now` is in, and how far along the whole line (0 to 1). All parts are drawn the same width.
        func position(_ now: Date) -> (seg: Int, pos: Double) {
            let seg = steps.indices.first { now < marks[$0 + 1] } ?? steps.count - 1
            let length = max(marks[seg + 1].timeIntervalSince(marks[seg]), 1)
            let frac = min(max(now.timeIntervalSince(marks[seg]) / length, 0), 1)
            return (seg, (Double(seg) + frac) / Double(steps.count))
        }
    }

    /// Lead up, azan, iqamah, Janazah. Ramadan Isyak ends with Taraweeh. No Janazah prayer at Masjid Quba, it is taken to Masjid Nabawi.
    static func line(_ prayer: Prayer, azan: Date, at site: Site, ramadan: Bool = false) -> Line {
        let g = gap(prayer, at: site, ramadan: ramadan) ?? Gap(low: 14, high: 20)
        let earliest = azan.addingTimeInterval(Double(g.low) * 60)
        let latest = azan.addingTimeInterval(Double(g.high) * 60)
        let after = latest.addingTimeInterval(afterGrace)
        let quba = site == .quba
        if ramadan && prayer == .isha {
            let end = latest.addingTimeInterval(taraweehStay)
            return quba ? Line(steps: [.azan, .iqamah, .taraweeh], marks: [azan, earliest, after, end])
                        : Line(steps: [.azan, .iqamah, .janazah, .taraweeh], marks: [azan, earliest, latest, after, end])
        }
        let start = azan.addingTimeInterval(-lead(prayer, at: site))
        return quba ? Line(steps: [.lead, .azan, .iqamah], marks: [start, azan, earliest, after])
                    : Line(steps: [.lead, .azan, .iqamah, .janazah], marks: [start, azan, earliest, latest, after])
    }

    /// Friday: azan, khutbah, the prayer, Janazah. No time is known for the end of the khutbah, so the line never moves past it.
    static func fridayLine(azan: Date, at site: Site) -> Line {
        let end = azan.addingTimeInterval(fridayStay)
        let steps: [Step] = site == .quba ? [.azan, .khutbah, .jumaat] : [.azan, .khutbah, .jumaat, .janazah]
        return Line(steps: steps, marks: [azan, azan.addingTimeInterval(fridayAzan)] + Array(repeating: end, count: steps.count - 1))
    }

    /// Whole minutes left until `date`, rounded up, never below 0.
    static func minutesLeft(_ date: Date, from now: Date) -> Int {
        max(0, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
    }
}

// MARK: Words, shared by the card and the Lock Screen

extension HaramJamaah.Site {
    var titleKey: String {
        switch self {
        case .makkah: "haram.titleMakkah"
        case .madinah: "haram.titleMadinah"
        case .quba: "haram.titleQuba"
        }
    }
}

extension HaramJamaah {
    /// The words once the usual iqamah time has passed. Ramadan Isyak goes on to Janazah (not at Masjid Quba) and Taraweeh.
    static func passedKeys(_ prayer: Prayer, latest: Date, now: Date, at site: Site, ramadan: Bool) -> (title: String, body: String) {
        let early = now <= latest.addingTimeInterval(afterGrace)
        if !(ramadan && prayer == .isha) || (site == .quba && early) { return ("haram.passed", "haram.passedBody") }
        return early ? ("haram.janazahThenTaraweeh", "haram.janazahThenTaraweehBody") : ("haram.taraweehNow", "haram.taraweehBody")
    }
}

extension HaramJamaah.Line {
    /// The name and the small note under each part of the line.
    func labels(_ prayer: Prayer, at site: HaramJamaah.Site, ramadan: Bool, friday: String, clock: (Date) -> String) -> [(name: String, note: String)] {
        let quba = site == .quba
        return steps.indices.map { i in
            switch steps[i] {
            case .lead:
                let key = prayer != .fajr ? "haram.nodeReady" : ramadan ? "haram.nodeSahur" : quba ? "haram.nodeReady" : "haram.nodeTahajjud"
                return (W(key), clock(marks[i]))
            case .azan: return (W("haram.nodeAzanName"), clock(marks[i]))
            case .iqamah:
                return (W("haram.nodeJamaahName"), quba ? W("haram.oneAt", ["time": clock(marks[i])])
                                                        : W("haram.nodeRange", ["from": clock(marks[i]), "to": clock(marks[i + 1])]))
            case .janazah: return (W("haram.nodeJanazah"), W("haram.nodeJanazahNote"))
            case .taraweeh: return (W("haram.nodeTaraweeh"), quba ? "" : W("haram.nodeAfterJanazah"))
            case .khutbah: return (W("haram.nodeKhutbah"), W("haram.nodeAfterAzan"))
            case .jumaat: return (friday, W("haram.nodeAfterKhutbah"))
            }
        }
    }
}
