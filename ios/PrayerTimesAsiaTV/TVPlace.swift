import Foundation

/// The place the TV shows. A simple default until pairing from the phone is built.
struct TVPlace {
    let name: String
    let coordinates: Coordinates
    let timeZone: TimeZone
    let method: CalculationMethod
    let asr: AsrSchool

    static let singapore = TVPlace(
        name: "Singapore",
        coordinates: Coordinates(latitude: 1.3521, longitude: 103.8198),
        timeZone: TimeZone(identifier: "Asia/Singapore") ?? .current,
        method: .muis,
        asr: .standard)

    /// Today's day and the next Fajr (so the countdown works after Isha).
    func days(at date: Date) -> (today: PrayerDay, tomorrow: PrayerDay) {
        let tomorrow = date.addingTimeInterval(86_400)
        return (PrayerEngine.compute(for: date, in: timeZone, at: coordinates, method: method, asr: asr),
                PrayerEngine.compute(for: tomorrow, in: timeZone, at: coordinates, method: method, asr: asr))
    }
}

/// What the big countdown shows at one moment.
struct TVLead {
    let prayer: Prayer
    let time: Date

    /// The next obligatory prayer after `date` (Fajr tomorrow after Isha).
    init(_ days: (today: PrayerDay, tomorrow: PrayerDay), at date: Date) {
        let next = days.today.ordered.first { $0.prayer.isObligatory && $0.time > date }
        if let next {
            (prayer, time) = (next.prayer, next.time)
        } else {
            (prayer, time) = (.fajr, days.tomorrow.time(.fajr))
        }
    }
}
