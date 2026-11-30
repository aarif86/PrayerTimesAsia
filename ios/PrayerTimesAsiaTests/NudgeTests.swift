import XCTest
@testable import PrayerTimesAsia

/// "Match my masjid". Same cases as web tests/nudge.test.ts.
final class NudgeTests: XCTestCase {
    private func day() -> PrayerDay {
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        var t: [Prayer: Date] = [:]
        for (i, p) in Prayer.allCases.enumerated() { t[p] = base.addingTimeInterval(Double(i) * 3600) }
        return PrayerDay(year: 2026, month: 11, day: 30, times: t)
    }

    func testOnlyTimesWorkedOutOnThePhoneMayBeNudged() {
        XCTAssertTrue(Nudge.allowed(.calculated))
        XCTAssertTrue(Nudge.allowed(.formula))
        XCTAssertFalse(Nudge.allowed(.published))
        XCTAssertFalse(Nudge.allowed(.masjid))
    }

    func testKeepsTenMinutesAndDropsZerosAndSunrise() {
        XCTAssertEqual(Nudge.clean(["maghrib": 99, "asr": 0, "sunrise": 5, "isha": -99]), ["maghrib": 10, "isha": -10])
    }

    func testMovesOnlyTheChosenPrayerAndNeverSunrise() {
        let d = day()
        let moved = Nudge.apply(d, ["maghrib": 2, "fajr": -3, "sunrise": 5])
        XCTAssertEqual(moved.time(.maghrib).timeIntervalSince(d.time(.maghrib)), 120)
        XCTAssertEqual(moved.time(.fajr).timeIntervalSince(d.time(.fajr)), -180)
        XCTAssertEqual(moved.time(.sunrise), d.time(.sunrise))
        XCTAssertEqual(moved.time(.dhuhr), d.time(.dhuhr))
        XCTAssertEqual(moved.nudged, [.maghrib: 2, .fajr: -3])
    }

    func testImsakStaysWhereItWasWhenSubuhMoves() {
        let d = day()
        let moved = Nudge.apply(d, ["fajr": 4])
        XCTAssertEqual(moved.fajrAsCalculated, d.time(.fajr))
    }

    func testNothingNudgedGivesTheSameDay() {
        let d = day()
        XCTAssertEqual(Nudge.apply(d, [:]), d)
    }
}
