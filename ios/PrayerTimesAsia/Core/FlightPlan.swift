import Foundation

/// Which prayers fall before, during and after a flight, so a traveller can plan them.
/// Pure maths on the typed flight times and the two places. Nothing is read from tickets.
/// This is guidance, not a fatwa.
enum FlightPlan {
    enum Advice: Sendable {
        /// The window is open before take off and runs into the flight.
        case beforeOrAir
        /// The whole window is while flying (at the departure city's clock).
        case inTheAir
        /// The window opens in the air and is still open after landing.
        case airOrLanding
        /// The window opens after landing.
        case afterLanding
    }

    struct Row: Identifiable, Sendable {
        let prayer: Prayer
        let place: Place
        let start: Date
        let end: Date
        let advice: Advice
        var id: String { "\(place.id)-\(prayer.rawValue)-\(Int(start.timeIntervalSince1970))" }
    }

    private static let five: [Prayer] = [.fajr, .dhuhr, .asr, .maghrib, .isha]

    /// Each prayer's window (start and end) at a place, for the local day of `date` and the day after.
    private static func windows(at place: Place, around date: Date) -> [(Prayer, Date, Date)] {
        let tz = place.timeZone
        let method = place.profile.method, asr = place.profile.asr
        var out: [(Prayer, Date, Date)] = []
        for offset in -1...1 {
            let day = date.addingTimeInterval(Double(offset) * 86_400)
            let d = PrayerEngine.compute(for: day, in: tz, at: place.coordinates, method: method, asr: asr)
            let next = PrayerEngine.compute(for: day.addingTimeInterval(86_400), in: tz, at: place.coordinates, method: method, asr: asr)
            func t(_ p: Prayer) -> Date? { d.times[p] }
            if let f = t(.fajr), let s = t(.sunrise) { out.append((.fajr, f, s)) }
            if let a = t(.dhuhr), let b = t(.asr) { out.append((.dhuhr, a, b)) }
            if let a = t(.asr), let b = t(.maghrib) { out.append((.asr, a, b)) }
            if let a = t(.maghrib), let b = t(.isha) { out.append((.maghrib, a, b)) }
            if let a = t(.isha), let b = next.times[.fajr] { out.append((.isha, a, b)) }
        }
        return out
    }

    /// Rows in time order. `departs` and `arrives` are exact moments (the person types each in the local time of its city).
    static func rows(from: Place, to: Place, departs: Date, arrives: Date) -> [Row] {
        guard arrives > departs else { return [] }
        var rows: [Row] = []
        var seen = Set<String>()
        for (prayer, start, end) in windows(at: from, around: departs) where five.contains(prayer) {
            // Still open at take off or opens during the flight, and begins before we land.
            guard end > departs, start < arrives else { continue }
            let advice: Advice = start < departs ? .beforeOrAir : .inTheAir
            let row = Row(prayer: prayer, place: from, start: start, end: end, advice: advice)
            if seen.insert(row.id).inserted { rows.append(row) }
        }
        for (prayer, start, end) in windows(at: to, around: arrives) where five.contains(prayer) {
            // Still open when we land, and opens no later than 10 hours after landing.
            guard end > arrives, start < arrives.addingTimeInterval(10 * 3600), end > departs else { continue }
            // A window that was already over at take off belongs to the other city.
            guard start >= departs.addingTimeInterval(-1) || end > arrives else { continue }
            let advice: Advice = start < arrives ? .airOrLanding : .afterLanding
            let row = Row(prayer: prayer, place: to, start: start, end: end, advice: advice)
            if seen.insert(row.id).inserted { rows.append(row) }
        }
        return rows.sorted { $0.start < $1.start }
    }

    // MARK: Qibla on the plane

    /// A point `fraction` of the way along the great circle from `a` to `b`.
    static func intermediate(_ a: Coordinates, _ b: Coordinates, fraction f: Double) -> Coordinates {
        let φ1 = a.latitude * .pi / 180, λ1 = a.longitude * .pi / 180
        let φ2 = b.latitude * .pi / 180, λ2 = b.longitude * .pi / 180
        let δ = Geo.distanceKm(a, b) / Geo.earthRadiusKm
        if δ < 1e-9 { return a }
        let A = sin((1 - f) * δ) / sin(δ), B = sin(f * δ) / sin(δ)
        let x = A * cos(φ1) * cos(λ1) + B * cos(φ2) * cos(λ2)
        let y = A * cos(φ1) * sin(λ1) + B * cos(φ2) * sin(λ2)
        let z = A * sin(φ1) + B * sin(φ2)
        return Coordinates(latitude: atan2(z, sqrt(x * x + y * y)) * 180 / .pi, longitude: atan2(y, x) * 180 / .pi)
    }

    /// Where the plane probably is and which way it is heading, from the typed flight times.
    static func estimate(from: Coordinates, to: Coordinates, departs: Date, arrives: Date, now: Date) -> (position: Coordinates, course: Double)? {
        guard arrives > departs, now >= departs, now <= arrives else { return nil }
        let total = arrives.timeIntervalSince(departs)
        let f = min(0.999, max(0.0, now.timeIntervalSince(departs) / total))
        let here = intermediate(from, to, fraction: f)
        let ahead = intermediate(from, to, fraction: min(1, f + 0.01))
        return (here, Geo.bearing(from: here, to: ahead))
    }

    /// The Qibla as an hour on a clock face, 12 being the front of the plane.
    static func clockHour(position: Coordinates, course: Double) -> Int {
        let rel = Astro.fix(Geo.qiblaBearing(from: position) - course, 360)
        let hour = Int((rel / 30).rounded()) % 12
        return hour == 0 ? 12 : hour
    }

    /// The Qibla's angle from the front of the plane, degrees clockwise.
    static func relativeAngle(position: Coordinates, course: Double) -> Double {
        Astro.fix(Geo.qiblaBearing(from: position) - course, 360)
    }
}
