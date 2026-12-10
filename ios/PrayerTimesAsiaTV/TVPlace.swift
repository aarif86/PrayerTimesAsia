import Foundation

/// The place the TV shows. Singapore until the TV is paired with a phone.
struct TVPlace {
    let name: String
    let coordinates: Coordinates
    let timeZone: TimeZone
    let method: CalculationMethod
    let asr: AsrSchool
    let countryCode: String?
    /// Who sets the times here, in plain words, when the country has one.
    let authority: String?
    /// The phone's "shift Hijri day" setting (sighting differences), so Iftar is announced on the same days.
    var hijriAdjust = 0

    /// The country's own method and Asr rule, same table the phone app uses. Unknown country: international method.
    init(name: String, lat: Double, lng: Double, timeZone: TimeZone, countryCode: String?) {
        let profile = AsiaRegions.profile(for: countryCode) ?? AsiaRegions.fallback
        self.name = name
        self.coordinates = Coordinates(latitude: lat, longitude: lng)
        self.timeZone = timeZone
        self.method = profile.method
        self.asr = profile.asr
        self.countryCode = countryCode
        self.authority = profile.authority
    }

    static let singapore = TVPlace(name: "Singapore", lat: 1.3521, lng: 103.8198,
                                   timeZone: TimeZone(identifier: "Asia/Singapore") ?? .current, countryCode: "SG")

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
