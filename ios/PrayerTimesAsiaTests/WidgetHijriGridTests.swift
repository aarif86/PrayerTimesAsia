import XCTest
@testable import PrayerTimesAsia

/// The Hijri Calendar widget's month grid (Umm al-Qura plus the user's own days).
final class WidgetHijriGridTests: XCTestCase {
    private let tz = TimeZone(identifier: "Asia/Singapore")!

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func testRamadanMonthHasDaysEidCellAndNoCountdown() {
        let g = HijriMonthGrid(date: date(2027, 2, 20), timeZone: tz)
        XCTAssertEqual(g.month, 9)
        XCTAssertEqual(g.year, 1448)
        XCTAssertTrue((29...30).contains(g.cells.count))
        XCTAssertNotNil(g.eidAfter)
        XCTAssertNil(g.daysToRamadan)
        XCTAssertEqual(g.cells.filter(\.isToday).count, 1)
        XCTAssertEqual(g.cells.first { $0.day == 17 }?.mark, .nuzul)
        XCTAssertEqual(g.cells.first { $0.day == 25 }?.mark, .lastTen)
        XCTAssertTrue((0...6).contains(g.lead))
    }

    func testBeforeRamadanCountsTheDays() {
        let g = HijriMonthGrid(date: date(2026, 11, 28), timeZone: tz)
        XCTAssertNotEqual(g.month, 9)
        XCTAssertNil(g.eidAfter)
        let days = g.daysToRamadan ?? 0
        XCTAssertTrue((60...90).contains(days), "Ramadan 1448 is about 72 days after 28 Nov 2026, got \(days)")
    }

    /// The snapshot as the app makes it for one authority.
    private func snapshot(_ authority: String?, today: CivilDay, adjustment: Int = 0, _ list: [CalendarAnnouncement]? = nil) -> WidgetSnapshot {
        let data = BundledCalendar.dataset
        let runs = Season.hijriRuns(from: today) {
            Season.communityHijri($0, adjustment: adjustment, announcements: list ?? data.announcements,
                                  authority: authority, monthStarts: data.monthStarts)
        }
        return WidgetSnapshot(placeName: "", flag: "", timeZoneID: tz.identifier, naming: .malay, use24Hour: false,
                              sourceLabel: "", days: [], updated: .now, hijriAdjustment: -1, hijriRuns: runs)
    }

    private func grid(_ s: WidgetSnapshot, _ y: Int, _ m: Int, _ d: Int) -> HijriMonthGrid {
        HijriMonthGrid(date: date(y, m, d), timeZone: tz, hijriOn: s.hijri(on:))
    }

    /// MUIS: Rejab began a day after Umm al-Qura, Ramadan begins on 8 Feb 2027. The widget said 40 days.
    func testCountsToTheAuthoritysOwnRamadan() {
        let s = snapshot("MUIS", today: CivilDay(year: 2026, month: 12, day: 31))
        XCTAssertEqual(s.hijri(on: date(2026, 12, 31)), .init(day: 21, month: 7, year: 1448))
        XCTAssertEqual(grid(s, 2026, 12, 31).daysToRamadan, 39)
        XCTAssertEqual(grid(s, 2027, 1, 7).daysToRamadan, 32)
        XCTAssertEqual(grid(s, 2026, 12, 31).cells.count, 30)   // 11 Dec to 9 Jan
    }

    /// Every day the widget can show says what the app says, for each authority, all year round.
    func testEveryDayMatchesTheApp() {
        let data = BundledCalendar.dataset
        let malaysia = CalendarAnnouncement(event: .ramadan, hijriYear: 1448, authority: "JAKIM", country: "MY", date: "2027-02-09",
                                            status: .announced, basis: "rukyah")
        for (authority, adjustment, list) in [("MUIS", 0, data.announcements), ("KEMENAG", 0, data.announcements),
                                              ("KHEU", -1, data.announcements), ("JAKIM", 0, [malaysia])] {
            for start in stride(from: 0, to: 400, by: 5) {
                let today = CivilDay(year: 2026, month: 12, day: 31).adding(start)
                let s = snapshot(authority, today: today, adjustment: adjustment, list)
                for i in 0...45 {
                    let g = today.adding(i)
                    XCTAssertEqual(s.hijri(on: g.noon(in: tz)),
                                   Season.communityHijri(g, adjustment: adjustment, announcements: list, authority: authority, monthStarts: data.monthStarts),
                                   "\(authority) \(g.key) seen on \(today.key)")
                }
            }
        }
        let s = snapshot("JAKIM", today: CivilDay(year: 2026, month: 12, day: 31), [malaysia])
        XCTAssertEqual(grid(s, 2026, 12, 31).daysToRamadan, 40)
    }

    func testOldSnapshotStillWorks() {
        var s = snapshot("MUIS", today: CivilDay(year: 2026, month: 12, day: 31))
        s.hijriRuns = nil
        XCTAssertEqual(s.hijri(on: date(2026, 12, 31)), Hijri.date(date(2026, 12, 31), timeZone: tz, adjustment: -1))
    }

    func testAdjustmentShiftsTheTodayCell() {
        let plain = HijriMonthGrid(date: date(2027, 2, 20), timeZone: tz)
        let later = HijriMonthGrid(date: date(2027, 2, 20), timeZone: tz, adjustment: 1)
        let a = plain.cells.first(where: \.isToday)?.day ?? 0
        let b = later.cells.first(where: \.isToday)?.day ?? 0
        XCTAssertEqual(b, a + 1)
    }
}
