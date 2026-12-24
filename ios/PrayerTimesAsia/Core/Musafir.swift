import Foundation

/// Traveller's concessions (rukhsah): shortening (qasar) and combining (jamak).
///
/// This is guidance, not a fatwa - the UI always says so and points to the
/// traveller's own religious authority. The thresholds below are the commonly
/// cited figures: two marhalah, ≈ 81 km in the Shafi'i school followed across
/// Southeast Asia (some authorities use ≈ 89 km), ≈ 78 km in the Hanafi school.
enum Musafir {
    struct Rules: Sendable {
        let school: AsrSchool
        let thresholdKm: Double

        /// Days of intended stay after which you are no longer a traveller.
        var maxStayDays: Int { school == .hanafi ? 15 : 3 }
        var allowsJamak: Bool { school != .hanafi }
    }

    enum Status: Equatable, Sendable {
        case home
        case nearby(distanceKm: Double)
        case traveller(distanceKm: Double)
        case settled(distanceKm: Double, days: Int)

        var isTraveller: Bool {
            if case .traveller = self { return true }
            return false
        }
    }

    /// `daysHere` counts full days since arriving at the current destination.
    /// Day 0 is the day you arrive and does not count. Days 1 to `maxStayDays` are the full days
    /// of the stay. The day you leave does not count either, so the concession still holds on
    /// day `maxStayDays + 1` (5 calendar days in all in the Shafi'i school). `stayLonger` is the
    /// traveller saying they will stay longer than that, which ends the concession at once.
    /// A new trip inside the same country (Makkah to Taif): the stay count starts again when you are the travel distance
    /// from where this stay began and the travel distance from home. Home itself never changes.
    static func startsNewStay(home: Coordinates?, stayFrom: Coordinates?, current: Coordinates, rules: Rules) -> Bool {
        guard let home, let stayFrom else { return false }
        return Geo.distanceKm(home, current) >= rules.thresholdKm && Geo.distanceKm(stayFrom, current) >= rules.thresholdKm
    }

    static func status(home: Coordinates?, current: Coordinates, daysHere: Int, rules: Rules, stayLonger: Bool = false) -> Status? {
        guard let home else { return nil }
        let km = Geo.distanceKm(home, current)
        if km < 2 { return .home }
        if km < rules.thresholdKm { return .nearby(distanceKm: km) }
        if stayLonger || daysHere > rules.maxStayDays + 1 { return .settled(distanceKm: km, days: daysHere) }
        return .traveller(distanceKm: km)
    }

    static func guidance(for status: Status, rules: Rules, naming: NamingStyle, stayLonger: Bool = false) -> (title: String, body: String) {
        switch status {
        case .home:
            return (W("journey.homeTitle"), W("journey.homeBody", ["km": Int(rules.thresholdKm)]))
        case .nearby:
            return (W("journey.nearbyTitle", ["km": Int(rules.thresholdKm)]),
                    W("journey.nearbyBody"))
        case .traveller:
            if rules.allowsJamak {
                return (W("phone.journey.youAreMusafir"),
                        W("journey.travellerBody"))
            }
            return (W("phone.journey.youAreMusafir"),
                    W("phone.journey.hanafiNote"))
        case .settled(_, let days):
            if stayLonger { return (W("journey.settledTitle"), W("journey.settledChosen", ["max": rules.maxStayDays])) }
            return (W("journey.settledTitle"),
                    W("journey.settledBody", ["n": days, "max": rules.maxStayDays]))
        }
    }

    /// One prayer's line in the traveller's plan, so nobody has to work out
    /// from a sentence which prayers are shortened and which are joined.
    struct PlanRow: Identifiable, Sendable {
        let prayer: Prayer
        let name: String
        let rakaat: String
        let change: String
        let join: String
        var id: Prayer { prayer }
    }

    /// Subuh and Maghrib keep their rakaat; Zohor, Asar and Isyak go from 4 to 2.
    /// Zohor joins with Asar and Maghrib with Isyak (not in the Hanafi school).
    static func plan(rules: Rules, naming: NamingStyle) -> [PlanRow] {
        let n = (naming.isRightToLeft ? NamingStyle.international : naming).names
        func join(_ p: Prayer) -> String {
            guard rules.allowsJamak else { return W("journey.notJoined") }
            switch p {
            case .dhuhr: return W("journey.canJoin", ["name": n[.asr]!])
            case .asr: return W("journey.canJoin", ["name": n[.dhuhr]!])
            case .maghrib: return W("journey.canJoin", ["name": n[.isha]!])
            case .isha: return W("journey.canJoin", ["name": n[.maghrib]!])
            default: return W("journey.neverJoinedShort")
            }
        }
        return [
            PlanRow(prayer: .fajr, name: n[.fajr]!, rakaat: W("phone.journey.rakaat2"), change: W("journey.noChange"), join: rules.allowsJamak ? W("journey.neverJoinedShort") : W("journey.notJoined")),
            PlanRow(prayer: .dhuhr, name: n[.dhuhr]!, rakaat: W("phone.journey.rakaat2"), change: W("journey.shortened"), join: join(.dhuhr)),
            PlanRow(prayer: .asr, name: n[.asr]!, rakaat: W("phone.journey.rakaat2"), change: W("journey.shortened"), join: join(.asr)),
            PlanRow(prayer: .maghrib, name: n[.maghrib]!, rakaat: W("phone.journey.rakaat3"), change: W("journey.noChange"), join: join(.maghrib)),
            PlanRow(prayer: .isha, name: n[.isha]!, rakaat: W("phone.journey.rakaat2"), change: W("journey.shortened"), join: join(.isha)),
        ]
    }

    /// "Arrival day", "Day 2 of 3" or "Leaving day", for the day count shown on the page.
    static func dayLine(daysHere: Int, rules: Rules, place: String) -> String {
        if daysHere <= 0 { return W("journey.arrivalDayIn", ["place": place]) }
        if daysHere > rules.maxStayDays { return W("journey.leavingDayIn", ["place": place]) }
        return W("journey.dayOfIn", ["n": daysHere, "max": rules.maxStayDays, "place": place])
    }

    /// The last day the concession can hold: the day after the last full day, when you may be leaving.
    static func lastDay(arrivedAt: Date, rules: Rules) -> Date? {
        let cal = Calendar.current
        return cal.date(byAdding: .day, value: rules.maxStayDays + 1, to: cal.startOfDay(for: arrivedAt))
    }

    /// One short line added to a Zohor, Asar or Isyak alert while someone is a traveller.
    /// Subuh and Maghrib keep their usual alert.
    static func alertLine(for prayer: Prayer, rules: Rules, naming: NamingStyle) -> String? {
        let n = (naming.isRightToLeft ? NamingStyle.international : naming).names
        switch prayer {
        case .dhuhr:
            return rules.allowsJamak ? W("journey.alertShortenJoin", ["name": n[.asr]!]) : W("journey.alertShorten")
        case .isha:
            return rules.allowsJamak ? W("journey.alertShortenJoin", ["name": n[.maghrib]!]) : W("journey.alertShorten")
        case .asr:
            return rules.allowsJamak ? W("journey.alertAsrJoined", ["name": n[.dhuhr]!]) : W("journey.alertShorten")
        default: return nil
        }
    }

    /// Plain words on how the chosen travel distance decides the result,
    /// so changing 81 km and 89 km visibly does something.
    static func distanceCheck(for status: Status, rules: Rules) -> (counts: Bool, text: String)? {
        let limit = Int(rules.thresholdKm)
        switch status {
        case .home:
            return nil
        case .nearby(let km):
            return (false, W("journey.notTravel", ["km": Int(km.rounded(.down)).formatted(), "limit": limit]))
        case .traveller(let km), .settled(let km, _):
            return (true, W("journey.isTravel", ["km": Int(km.rounded()).formatted(), "limit": limit]))
        }
    }
}
