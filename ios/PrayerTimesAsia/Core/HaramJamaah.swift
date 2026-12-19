import Foundation

/// The wait between the azan and the start of jamaah at Masjidil Haram (Makkah) and
/// Masjid Nabawi (Madinah), so a pilgrim knows roughly how many minutes are left to
/// catch the congregation. Shown only when the phone is in one of the two Harams.
///
/// These gaps are ESTIMATES gathered from reports. No official table for the two
/// Harams was found, and the sources disagree, so each prayer is a range and the
/// words always say "about". See docs/iqamah-haram.md. Same rules in
/// web/src/core/haramJamaah.ts. Android follows.
enum HaramJamaah {
    enum Site: Equatable, Sendable { case makkah, madinah }

    static let madinahCentre = Coordinates(latitude: 24.46727, longitude: 39.61098)
    /// How far from the middle of each Haram still counts as "in the Haram area".
    static let radiusKm = 4.0

    static func site(at c: Coordinates) -> Site? {
        if Geo.distanceKm(Geo.kaaba, c) <= radiusKm { return .makkah }
        if Geo.distanceKm(madinahCentre, c) <= radiusKm { return .madinah }
        return nil
    }

    struct Gap: Equatable, Sendable { let low: Int, high: Int }

    /// Minutes after the azan. Ranges from reports, not an official table.
    static func gap(_ prayer: Prayer) -> Gap? {
        switch prayer {
        case .fajr: Gap(low: 15, high: 20)
        case .dhuhr: Gap(low: 8, high: 13)
        case .asr: Gap(low: 8, high: 13)
        case .maghrib: Gap(low: 5, high: 10)
        case .isha: Gap(low: 8, high: 13)
        case .sunrise: nil
        }
    }

    /// How early the card appears before the azan. Subuh starts earlier, so the
    /// first call before dawn is covered.
    static func lead(_ prayer: Prayer) -> TimeInterval { prayer == .fajr ? 75 * 60 : 20 * 60 }
    /// How long the card stays after the usual latest time.
    static let afterGrace: TimeInterval = 15 * 60
    /// Ramadan Isyak: the card stays this long after the usual latest time (Janazah, then the start of Taraweeh).
    static let taraweehStay: TimeInterval = 45 * 60
    /// Imsak is 10 minutes before Subuh, as the app shows it everywhere else.
    static let imsakBefore: TimeInterval = 10 * 60
    /// Friday: no iqamah wait, the khutbah starts at the azan. The card stays this long after it.
    static let fridayStay: TimeInterval = 45 * 60

    enum Phase: Equatable, Sendable {
        /// Before the azan. `firstCall` is true before Subuh, when the early wake up call is heard.
        case beforeAzan(prayer: Prayer, azan: Date, firstCall: Bool)
        /// Azan called, jamaah not yet expected (`nearly` in the last 3 minutes).
        case waiting(prayer: Prayer, azan: Date, earliest: Date, latest: Date, nearly: Bool)
        /// The usual time has passed.
        case passed(prayer: Prayer, azan: Date, latest: Date)
        /// Friday Zohor: khutbah at the azan, no iqamah wait.
        case friday(azan: Date, started: Bool)
    }

    static let prayers: [Prayer] = [.fajr, .dhuhr, .asr, .maghrib, .isha]

    /// What to show right now, or nil when it is not a time to catch jamaah.
    static func phase(now: Date, times: [Prayer: Date], isFriday: Bool, ramadan: Bool = false) -> Phase? {
        for p in prayers {
            guard let azan = times[p], let g = gap(p) else { continue }
            let earliest = azan.addingTimeInterval(Double(g.low) * 60)
            let latest = azan.addingTimeInterval(Double(g.high) * 60)
            if isFriday && p == .dhuhr {
                if now >= azan.addingTimeInterval(-lead(p)) && now < azan { return .friday(azan: azan, started: false) }
                if now >= azan && now < azan.addingTimeInterval(fridayStay) { return .friday(azan: azan, started: true) }
                continue
            }
            if now >= azan.addingTimeInterval(-lead(p)) && now < azan {
                return .beforeAzan(prayer: p, azan: azan, firstCall: p == .fajr)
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

    /// Whole minutes left until `date`, rounded up, never below 0.
    static func minutesLeft(_ date: Date, from now: Date) -> Int {
        max(0, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
    }
}
