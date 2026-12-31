import XCTest
@testable import PrayerTimesAsia

/// In Ramadan the small widgets count down to Berbuka by day and Imsak at night;
/// outside Ramadan they show the next prayer as before.
final class WidgetFastTests: XCTestCase {
    private let tz = TimeZone(identifier: "Asia/Singapore")!

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var c = DateComponents()
        c.year = 2027; c.month = 2; c.day = day; c.hour = hour; c.minute = minute
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: c)!
    }

    private func snapshot(fasts: [WidgetSnapshot.Fast]) -> WidgetSnapshot {
        WidgetSnapshot(placeName: "Singapore", flag: "", timeZoneID: tz.identifier, naming: .malay, use24Hour: false,
                       sourceLabel: "MUIS", days: [], updated: .now, fasts: fasts,
                       fastWords: .init(imsak: "Imsak", berbuka: "Berbuka"))
    }

    /// Two fasts, 10 and 11 February, Imsak 5:40 am and Berbuka 7:20 pm.
    private var twoFasts: [WidgetSnapshot.Fast] {
        [.init(imsak: at(10, 5, 40), berbuka: at(10, 19, 20)), .init(imsak: at(11, 5, 40), berbuka: at(11, 19, 20))]
    }

    func testBerbukaThroughTheDay() {
        let m = snapshot(fasts: twoFasts).fastMoment(at: at(10, 13))
        XCTAssertEqual(m?.kind, .berbuka)
        XCTAssertEqual(m?.time, at(10, 19, 20))
        XCTAssertEqual(m?.label, "Berbuka")
    }

    func testImsakBeforeDawnAndAfterBerbuka() {
        let s = snapshot(fasts: twoFasts)
        XCTAssertEqual(s.fastMoment(at: at(10, 3))?.kind, .imsak)
        XCTAssertEqual(s.fastMoment(at: at(10, 3))?.time, at(10, 5, 40))
        // After Berbuka on the 10th, tomorrow's Imsak.
        XCTAssertEqual(s.fastMoment(at: at(10, 20))?.kind, .imsak)
        XCTAssertEqual(s.fastMoment(at: at(10, 20))?.time, at(11, 5, 40))
    }

    func testTheEveBeforeTheFirstFast() {
        let s = snapshot(fasts: twoFasts)
        // The day before Ramadan: Imsak of the first fast.
        XCTAssertEqual(s.fastMoment(at: at(9, 21))?.time, at(10, 5, 40))
        // Two days before: nothing yet.
        XCTAssertNil(s.fastMoment(at: at(8, 21)))
    }

    func testNothingAfterTheLastFastOrOutsideRamadan() {
        XCTAssertNil(snapshot(fasts: twoFasts).fastMoment(at: at(11, 20)))
        XCTAssertNil(snapshot(fasts: []).fastMoment(at: at(10, 13)))
        var old = snapshot(fasts: twoFasts)
        old.fasts = nil
        old.fastWords = nil
        XCTAssertNil(old.fastMoment(at: at(10, 13)))
    }

    func testOldSnapshotsStillLoad() throws {
        // A snapshot saved before this change has no fasts and must still decode.
        var s = snapshot(fasts: [])
        s.fasts = nil
        s.fastWords = nil
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(WidgetSnapshot.self, from: data)
        XCTAssertNil(back.fasts)
    }
}

/// What the main widgets say: the prayer, its countdown and which row is lit and dimmed.
final class WidgetNowTests: XCTestCase {
    private let tz = TimeZone(identifier: "Asia/Singapore")!

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func snapshot(fasts: [WidgetSnapshot.Fast]? = nil) -> WidgetSnapshot {
        let days = [30, 31].map { d in
            WidgetSnapshot.Day(year: 2026, month: 12, day: d, times: [
                "fajr": at(d, 5, 43), "sunrise": at(d, 7, 6), "dhuhr": at(d, 13, 9),
                "asr": at(d, 16, 33), "maghrib": at(d, 19, 10), "isha": at(d, 20, 24)])
        }
        return WidgetSnapshot(placeName: "Singapore", flag: "", timeZoneID: tz.identifier, naming: .malay, use24Hour: false,
                              sourceLabel: "MUIS", days: days, updated: .now, fasts: fasts,
                              fastWords: .init(imsak: "Imsak", berbuka: "Berbuka"))
    }

    func testAnOpenPrayerCountsWhatIsLeft() {
        let s = snapshot(), now = at(30, 17, 36)
        let w = WidgetNow(s, at: now)
        XCTAssertEqual(w?.prayer, .asr)
        XCTAssertEqual(w?.until, at(30, 19, 10))
        XCTAssertEqual(w?.isNext, false)
        let day = s.day(containing: now)!
        XCTAssertEqual(Prayer.allCases.filter { w!.isPast($0, day: day, at: now) }, [.fajr, .sunrise, .dhuhr])
    }

    func testAfterSyurukTheNextPrayerLeads() {
        let w = WidgetNow(snapshot(), at: at(30, 10, 53))
        XCTAssertEqual(w?.prayer, .dhuhr)
        XCTAssertEqual(w?.isNext, true)
    }

    /// The bug: the snapshot starts today, so after midnight nothing had begun and the rings were blank.
    func testAfterMidnightIsyakIsStillOpenAndNothingIsDimmed() {
        let s = snapshot(), now = at(30, 1, 0)
        let w = WidgetNow(s, at: now)
        XCTAssertEqual(w?.prayer, .isha)
        XCTAssertEqual(w?.until, at(30, 5, 43))
        XCTAssertEqual(w?.isNext, false)
        let day = s.day(containing: now)!
        XCTAssertTrue(Prayer.allCases.allSatisfy { !w!.isPast($0, day: day, at: now) })
    }

    /// A northern summer: Isyak is at 1:05 AM, so at 12:20 AM the open prayer is still Maghrib.
    func testBeforeALateIsyakMaghribIsStillOpen() {
        var s = snapshot()
        s.days = s.days.map { d in
            var d = d
            d.times["maghrib"] = d.times["fajr"]!.addingTimeInterval(57_600)
            d.times["isha"] = d.times["fajr"]!.addingTimeInterval(69_720)
            return d
        }
        let w = WidgetNow(s, at: at(30, 0, 20))
        XCTAssertEqual(w?.prayer, .maghrib)
        XCTAssertEqual(w?.until, at(30, 1, 5))
    }

    func testRamadanLightsWhatItCountsTo() {
        let s = snapshot(fasts: [.init(imsak: at(30, 5, 33), berbuka: at(30, 19, 10)), .init(imsak: at(31, 5, 33), berbuka: at(31, 19, 10))])
        XCTAssertEqual(WidgetNow(s, at: at(30, 14))?.prayer, .maghrib)
        XCTAssertEqual(WidgetNow(s, at: at(30, 14))?.name, "Berbuka")
        XCTAssertEqual(WidgetNow(s, at: at(30, 21))?.prayer, .fajr)
        XCTAssertEqual(WidgetNow(s, at: at(30, 21))?.until, at(31, 5, 33))
    }

    /// The day before Ramadan: the prayers as always, and Imsak only once Isyak has begun.
    func testTheDayBeforeRamadanKeepsItsPrayers() {
        let s = snapshot(fasts: [.init(imsak: at(31, 5, 33), berbuka: at(31, 19, 10))])
        XCTAssertEqual(WidgetNow(s, at: at(30, 2))?.until, at(30, 5, 43))   // that morning's Subuh, not tomorrow's Imsak
        XCTAssertEqual(WidgetNow(s, at: at(30, 14))?.prayer, .dhuhr)
        XCTAssertEqual(WidgetNow(s, at: at(30, 14))?.until, at(30, 16, 33))
        XCTAssertEqual(WidgetNow(s, at: at(30, 19, 30))?.prayer, .maghrib)
        XCTAssertEqual(WidgetNow(s, at: at(30, 21))?.name, "Imsak")
        XCTAssertEqual(WidgetNow(s, at: at(31, 2))?.until, at(31, 5, 33))
    }

    func testTheSunStaysOnItsCurve() {
        let day = snapshot().day(containing: at(30, 12))!
        XCTAssertEqual(WidgetSunCurve.sun(day: day, now: at(30, 13, 9), timeZone: tz).x, WidgetSunCurve.column(2), accuracy: 0.5)
        for hour in 0..<24 {
            let p = WidgetSunCurve.sun(day: day, now: at(30, hour), timeZone: tz)
            XCTAssertTrue((0...WidgetSunCurve.width).contains(p.x) && (0...WidgetSunCurve.height).contains(p.y), "hour \(hour)")
        }
    }
}

/// How many pictures a widget asks iPhone to draw. Too many and a new widget stands grey for up to a minute.
final class WidgetTimesTests: XCTestCase {
    private let tz = TimeZone(identifier: "Asia/Singapore")!

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func snapshot(fasts: Bool = false) -> WidgetSnapshot {
        let days = [29, 30, 31].map { d in
            WidgetSnapshot.Day(year: 2026, month: 12, day: d, times: [
                "fajr": at(d, 5, 43), "sunrise": at(d, 7, 6), "dhuhr": at(d, 13, 9),
                "asr": at(d, 16, 33), "maghrib": at(d, 19, 10), "isha": at(d, 20, 24)])
        }
        return WidgetSnapshot(placeName: "Singapore", flag: "", timeZoneID: tz.identifier, naming: .malay, use24Hour: false,
                              sourceLabel: "MUIS", days: days, updated: .now,
                              fasts: fasts ? [29, 30, 31].map { .init(imsak: at($0, 5, 33), berbuka: at($0, 19, 10)) } : nil,
                              fastWords: .init(imsak: "Imsak", berbuka: "Berbuka"))
    }

    /// Start times through a whole day, 37 minutes apart so they fall on all kinds of minutes.
    private var starts: [Date] { (0..<39).map { at(29, 0).addingTimeInterval(Double($0) * 2220 + 20) } }

    func testTheListStaysShortAllDay() {
        for fasts in [false, true] {
            let s = snapshot(fasts: fasts)
            for now in starts {
                XCTAssertTrue(WidgetTimes.plan(s, from: now).dates.count <= 75)
                XCTAssertTrue(WidgetTimes.plan(s, from: now, everyMinute: true).dates.count <= 110)
                XCTAssertTrue(WidgetTimes.plan(s, from: now, hourly: true).dates.count <= 35)
            }
        }
    }

    /// iPhone counts the minutes by itself: fewer pictures, and still one right at each change.
    /// iPhone writes the counting text in the phone's language, so it is only used when the app speaks the same one.
    func testIPhoneCountsOnlyInTheAppsLanguage() {
        func same(_ app: String, _ phone: String) -> Bool {
            WidgetText.sameWords(app: Locale(identifier: app), phone: Locale(identifier: phone))
        }
        XCTAssertTrue(same("en_SG", "en-GB"))
        XCTAssertTrue(same("ms_MY", "ms-MY"))
        XCTAssertFalse(same("ms_MY", "en-SG"))
        XCTAssertFalse(same("en_SG", "ms-MY"))
        XCTAssertFalse(same("ur", "ur-PK"))
        XCTAssertFalse(same("ar@numbers=latn", "ar-SA"))
    }

    func testFewerPicturesWhenIPhoneCounts() {
        for fasts in [false, true] {
            let s = snapshot(fasts: fasts)
            for now in starts {
                for large in [false, true] {
                    let plan = WidgetTimes.plan(s, from: now, everyMinute: large, countsItself: true)
                    XCTAssertTrue(plan.dates.count <= 50)
                    for (drawn, after) in zip(plan.dates, plan.dates.dropFirst()) {
                        // The count never runs past its prayer.
                        XCTAssertTrue(WidgetNow(s, at: drawn)!.until >= after)
                        if drawn < plan.reload { XCTAssertTrue(after.timeIntervalSince(drawn) <= 900) }
                    }
                }
            }
        }
    }

    /// Until the next list is due, no countdown on show is ever more than five minutes behind, and Large never
    /// more than one minute in the last hour. Looks just before each new picture, when the old one is oldest.
    func testTheCountdownStaysTrue() {
        for fasts in [false, true] {
            let s = snapshot(fasts: fasts)
            for now in starts {
                for large in [false, true] {
                    let plan = WidgetTimes.plan(s, from: now, everyMinute: large)
                    XCTAssertTrue(plan.reload > now && plan.reload <= now.addingTimeInterval(3 * 3600))
                    for (drawn, after) in zip(plan.dates, plan.dates.dropFirst()) where drawn < plan.reload {
                        let until = WidgetNow(s, at: drawn)!.until, last = min(after, plan.reload)
                        // Never a prayer that is already over.
                        XCTAssertTrue(until >= last)
                        let ticking = !large && until.timeIntervalSince(drawn) <= 3600
                        let lastHour = until.timeIntervalSince(drawn) <= 3600
                        if !ticking { XCTAssertTrue(last.timeIntervalSince(drawn) <= (lastHour ? 60 : 300)) }
                    }
                }
            }
        }
    }

    /// When iPhone is late asking for a new list, Large is still at most ten minutes behind in a last hour.
    func testLargeStaysCloseWhenTheNextListIsLate() {
        for fasts in [false, true] {
            let s = snapshot(fasts: fasts)
            for now in starts {
                let dates = WidgetTimes.plan(s, from: now, everyMinute: true).dates
                for (drawn, after) in zip(dates, dates.dropFirst()) where WidgetNow(s, at: drawn)!.until.timeIntervalSince(drawn) <= 3600 {
                    XCTAssertTrue(after.timeIntervalSince(drawn) <= 600)
                }
            }
        }
    }

    func testAPictureRightAtEachPrayerAndAtMidnight() {
        let dates = WidgetTimes.plan(snapshot(), from: at(29, 15, 2)).dates
        for moment in [at(29, 15, 33), at(29, 16, 33), at(29, 18, 10), at(29, 19, 10), at(29, 20, 24), at(30, 0)] {
            XCTAssertTrue(dates.contains(moment))
        }
    }
}

/// The Lock Screen: what the line above the clock says through the day, and how often it is drawn.
final class LockScreenTests: XCTestCase {
    private let tz = TimeZone(identifier: "Asia/Singapore")!

    /// Friday 1 and Saturday 2 January 2027, the real MUIS times.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
    }

    private func snapshot(fasts: Bool = false) -> WidgetSnapshot {
        let days = [1, 2, 3].map { d in
            WidgetSnapshot.Day(year: 2027, month: 1, day: d, times: [
                "fajr": at(d, 5, 44), "sunrise": at(d, 7, 8), "dhuhr": at(d, 13, 10),
                "asr": at(d, 16, 34), "maghrib": at(d, 19, 10), "isha": at(d, 20, 25)])
        }
        return WidgetSnapshot(placeName: "Singapore", flag: "", timeZoneID: tz.identifier, naming: .malay, use24Hour: false,
                              sourceLabel: "MUIS", days: days, updated: .now,
                              fasts: fasts ? [1, 2, 3].map { .init(imsak: at($0, 5, 34), berbuka: at($0, 19, 10)) } : nil,
                              fastWords: .init(imsak: "Imsak", berbuka: "Berbuka"))
    }

    func testTheLineFollowsTheDay() {
        let s = snapshot()
        let day: [(Date, LockMoment)] = [
            (at(1, 1), .next(name: "Subuh", at: at(1, 5, 44))),
            (at(1, 5, 44), .started(name: "Subuh")),
            (at(1, 5, 53), .started(name: "Subuh")),
            (at(1, 5, 54), .ends(name: "Subuh", at: at(1, 7, 8))),
            (at(1, 6, 28), .ends(name: "Subuh", at: at(1, 7, 8))),
            // Syuruk starts no prayer, and Friday says Jumaat.
            (at(1, 7, 8), .next(name: "Jumaat", at: at(1, 13, 10))),
            (at(1, 13, 10), .started(name: "Jumaat")),
            (at(1, 14, 30), .next(name: "Asar", at: at(1, 16, 34))),
            (at(1, 16, 36), .started(name: "Asar")),
            (at(1, 21, 45), .next(name: "Subuh", at: at(2, 5, 44))),
            (at(2, 12), .next(name: "Zohor", at: at(2, 13, 10))),
        ]
        for (now, says) in day { XCTAssertEqual(LockMoment.at(now, s), says) }
    }

    func testRamadanCountsToBerbukaAndImsak() {
        let s = snapshot(fasts: true)
        XCTAssertEqual(LockMoment.at(at(1, 3), s), .next(name: "Imsak", at: at(1, 5, 34)))
        XCTAssertEqual(LockMoment.at(at(1, 6, 28), s), .ends(name: "Subuh", at: at(1, 7, 8)))
        XCTAssertEqual(LockMoment.at(at(1, 17), s), .next(name: "Berbuka", at: at(1, 19, 10)))
        XCTAssertEqual(LockMoment.at(at(1, 19, 12), s), .started(name: "Maghrib"))
        XCTAssertEqual(LockMoment.at(at(1, 21), s), .next(name: "Imsak", at: at(2, 5, 34)))
        // Subuh in the minutes after Imsak, and Isyak after Maghrib, keep their turn.
        XCTAssertEqual(LockMoment.at(at(1, 5, 40), s), .next(name: "Subuh", at: at(1, 5, 44)))
        XCTAssertEqual(LockMoment.at(at(1, 19, 30), s), .next(name: "Isyak", at: at(1, 20, 25)))
        // The day before Ramadan is an ordinary day until the night.
        var eve = s
        eve.fasts = [.init(imsak: at(2, 5, 34), berbuka: at(2, 19, 10))]
        XCTAssertEqual(LockMoment.at(at(1, 14, 30), eve), .next(name: "Asar", at: at(1, 16, 34)))
        XCTAssertEqual(LockMoment.at(at(1, 22), eve), .next(name: "Imsak", at: at(2, 5, 34)))
        // The night before that, today's Subuh comes first, not tomorrow's Imsak.
        XCTAssertEqual(LockMoment.at(at(1, 1), eve), .next(name: "Subuh", at: at(1, 5, 44)))
    }

    func testTheSecondJumaat() {
        SecondJumuah.set(second: at(1, 14), day: "2027-01-01")
        defer { SecondJumuah.set(second: nil, day: "") }
        let s = snapshot()
        XCTAssertEqual(LockMoment.at(at(1, 13, 12), s), .next(name: "Jumaat", at: at(1, 14)))
        XCTAssertEqual(LockNext(s, at: at(1, 13, 12))?.from, at(1, 7, 8))
        XCTAssertEqual(LockMoment.at(at(1, 14, 5), s), .started(name: "Jumaat"))
        XCTAssertEqual(LockMoment.at(at(1, 14, 10), s), .next(name: "Asar", at: at(1, 16, 34)))
        XCTAssertTrue(WidgetTimes.lock(s, from: at(1, 14, 3)).pictures.contains { $0.date == at(1, 14, 10) })
    }

    /// A northern summer: Isyak is at 12:20 AM.
    func testIsyakAfterMidnight() {
        var s = snapshot()
        s.days = s.days.map { d in
            var d = d
            d.times["isha"] = d.times["fajr"]!.addingTimeInterval(66_960)
            return d
        }
        XCTAssertEqual(LockNext.grid(s, at: at(1, 22))?.day.day, 1)
        XCTAssertEqual(LockMoment.at(at(1, 0, 10), s), .next(name: "Isyak", at: at(1, 0, 20)))
        let dates = WidgetTimes.lock(s, from: at(1, 0, 3)).pictures.map(\.date)
        XCTAssertTrue(dates.contains(at(1, 0, 20)) && dates.contains(at(1, 0, 30)))
    }

    func testArabicNamesKeepTheirPlace() {
        var s = snapshot()
        s.naming = .arabicScript
        XCTAssertEqual(LockLine.dot.words(s, at: at(1, 14, 30))?.text, "· \u{2068}العصر\u{2069} 4:34")
    }

    func testTheRingFillsAndNeverRunsOver() {
        for s in [snapshot(), snapshot(fasts: true)] {
            for minute in stride(from: 0, to: 1440, by: 7) {
                let now = at(1, 0, minute), next = LockNext(s, at: now)!
                XCTAssertTrue(next.from <= now && next.time > now, "minute \(minute)")
                XCTAssertTrue((0...1).contains(next.done(at: now)))
            }
        }
        // Asar, 17 minutes away, after 3 hours 24 minutes of waiting.
        XCTAssertEqual(LockNext(snapshot(), at: at(1, 16, 17))!.done(at: at(1, 16, 17)), 187.0 / 204, accuracy: 0.001)
    }

    func testAfterIsyakTheGridShowsTomorrow() {
        XCTAssertEqual(LockNext.grid(snapshot(), at: at(1, 16))?.day.day, 1)
        XCTAssertEqual(LockNext.grid(snapshot(), at: at(1, 21))?.day.day, 2)
        XCTAssertEqual(LockNext.grid(snapshot(), at: at(1, 21))?.next.prayer, .fajr)
    }

    /// No picture may say something that stopped being true: not a moment that is over, nor minutes that moved on.
    func testEveryPictureStaysTrueUntilTheNext() {
        for fasts in [false, true] {
            let s = snapshot(fasts: fasts)
            for start in 0..<39 {
                let now = at(1, 0).addingTimeInterval(Double(start) * 2220 + 20)
                let plan = WidgetTimes.lock(s, from: now)
                XCTAssertTrue(plan.pictures.count <= 120)
                for (drawn, after) in zip(plan.pictures, plan.pictures.dropFirst()) {
                    let last = after.date.addingTimeInterval(-1)
                    XCTAssertEqual(LockMoment.at(drawn.date, s), LockMoment.at(last, s))
                    let left = LockNext(s, at: drawn.date)!.time.timeIntervalSince(drawn.date)
                    if left <= 3600, !drawn.ticks { XCTAssertTrue(after.date.timeIntervalSince(drawn.date) <= 61) }
                }
            }
        }
    }
}
