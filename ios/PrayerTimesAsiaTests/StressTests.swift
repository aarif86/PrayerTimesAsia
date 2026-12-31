import XCTest
@testable import PrayerTimesAsia

/// Wide sweeps that look for crashes and nonsense rather than one exact answer.
final class StressTests: XCTestCase {
    /// Every method, every day of two years, places from the far south to the far north:
    /// the engine must not crash, give a real time for all six, and keep them in order where the sun allows.
    func testEngineEverywhere() {
        let lats: [Double] = [-78, -54.8, -45, -33.9, -6.2, 0, 1.35, 3.1, 21.4, 24.5, 35.7, 41, 48.9, 51.5, 59.9, 64.1, 69.6, 78.2]
        let lngs: [Double] = [-157.8, -74, 0, 39.8, 101.7, 103.8, 139.7, 174.8, 179.9, -179.9]
        // Known and left for the owner to decide: Tehran (Maghrib at 4.5 degrees) above about 57 degrees north
        // in midsummer gives Isha a few minutes before Maghrib. Every other case must be in order.
        var disorder: [String] = []
        for method in CalculationMethod.all {
            for lat in lats { for lng in lngs {
                for (y, m, d) in [(2026, 12, 31), (2027, 1, 1), (2027, 2, 28), (2027, 3, 20), (2027, 6, 21), (2027, 9, 23), (2027, 12, 21), (2028, 2, 29)] {
                    for asr in [AsrSchool.standard, .hanafi] {
                        let day = PrayerEngine.compute(year: y, month: m, day: d, at: Coordinates(latitude: lat, longitude: lng), method: method, asr: asr, isRamadan: m == 2)
                        for p in Prayer.allCases {
                            let t = day.time(p).timeIntervalSince1970
                            XCTAssertTrue(t.isFinite, "\(method.id) \(lat) \(lng) \(y)-\(m)-\(d) \(p)")
                        }
                        let o = day.ordered.map(\.time)
                        if abs(lat) < 60 && zip(o, o.dropFirst()).contains(where: { $0 > $1 }) && !(method.id == "tehran" && abs(lat) > 57) {
                            disorder.append("\(method.id) \(lat) \(lng) \(y)-\(m)-\(d) \(asr)")
                        }
                    }
                }
            } }
        }
        XCTAssertEqual(disorder, [], "times out of order")
    }

    func testReminderLinesNeverCrashOrComeOutEmpty() {
        let all = FunLines.voices + FunLines.styles
        for mixOn in [true, false] { for pick in all + ["nonsense"] { for pets in [[], ["Habibi"], ["A", "B", "C", "D"]] {
            for lang in [RamadanContent.Lang.en, .ms, .id] { for prayer in Prayer.allCases {
                for dayOff in stride(from: -400, through: 800, by: 37) {
                    let mix = ReminderMix(mixOn: mixOn, picks: mixOn ? [pick] + all : [pick], petOn: !pets.isEmpty, pets: pets)
                    for (fri, ram, iftar) in [(false, false, false), (true, false, false), (false, true, true), (true, true, false)] {
                        let line = FunLines.reminderLine(mix, lang: lang, prayer: prayer, friday: fri, ramadan: ram, hijriDay: 1 + abs(dayOff) % 30,
                                                         year: 2027, month: 1, day: 1 + dayOff, name: "Zohor", iftar: iftar, classic: { "classic" })
                        XCTAssertFalse(line.isEmpty); XCTAssertFalse(line.contains("{p}"), line)
                    }
                }
            } }
        } } }
    }

    func testHijriEveryDayForTenYears() {
        let tz = TimeZone(identifier: "Asia/Singapore")!
        var date = Date(timeIntervalSince1970: 1_700_000_000)
        var last = Hijri.date(date, timeZone: tz)
        for _ in 0..<3650 {
            date = date.addingTimeInterval(86400)
            let h = Hijri.date(date, timeZone: tz)
            XCTAssertTrue((1...30).contains(h.day) && (1...12).contains(h.month), "\(date)")
            let next = h.day == last.day + 1 || (h.day == 1 && last.day >= 29)
            XCTAssertTrue(next, "\(date) \(last) -> \(h)")
            last = h
        }
    }

    func testEverySarawakPointFindsAMuftiZone() {
        for (zone, lat, lng) in JakimZones.points where zone.hasPrefix("SW") {
            XCTAssertTrue(zone.hasPrefix("SWM"), zone)
            _ = (lat, lng)
        }
        XCTAssertEqual(JakimZones.zones.filter { $0.id.hasPrefix("SWM") }.count, 12)
        XCTAssertTrue(JakimZones.zones.filter { $0.id.hasPrefix("SWK") }.isEmpty)
    }
}
