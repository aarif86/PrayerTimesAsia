import Foundation

extension WidgetSnapshot {
    /// Singapore, calculated live. Shown in the Simulator with `-demo`, and in the
    /// complication gallery before the phone has sent anything.
    static func watchSample(style: TodayStyle? = nil, ramadan: Bool = false) -> WidgetSnapshot {
        let tz = TimeZone(identifier: "Asia/Singapore")!
        var days: [Day] = []
        for offset in 0..<2 {
            let d = PrayerEngine.compute(for: DayStep.noon(.now, plus: offset, in: tz), in: tz,
                                         at: Coordinates(latitude: 1.3521, longitude: 103.8198), method: .muis, asr: .standard)
            var times: [String: Date] = [:]
            for p in Prayer.allCases { times[p.rawValue] = d.time(p) }
            days.append(Day(year: d.year, month: d.month, day: d.day, times: times))
        }
        var sample = WidgetSnapshot(placeName: "Singapore", flag: "🇸🇬", timeZoneID: tz.identifier, naming: .malay,
                                    use24Hour: false, sourceLabel: "MUIS", days: days, updated: .now)
        sample.style = style
        if ramadan {
            sample.fasts = days.compactMap(\.prayerDay).map { Fast(imsak: $0.time(.fajr).addingTimeInterval(-600), berbuka: $0.time(.maghrib)) }
            sample.fastWords = FastWords(imsak: "Imsak", berbuka: "Iftar")
        }
        return sample
    }
}
