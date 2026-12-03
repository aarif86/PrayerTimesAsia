import XCTest
@testable import PrayerTimesAsia

/// "Before time ends". Same cases as web tests/endReminder.test.ts.
final class EndReminderTests: XCTestCase {
    private func win(_ p: Prayer, hours: Double) -> PrayerWindow {
        PrayerWindow(prayer: p, start: Date(timeIntervalSince1970: 0), end: Date(timeIntervalSince1970: hours * 3600))
    }

    func testOffForEveryPrayerToStartWith() {
        XCTAssertTrue(EndReminder.off.values.allSatisfy { $0 == 0 })
        XCTAssertEqual(EndReminder.clean(nil), EndReminder.off)
    }

    func testKeepsOnlyValidChoicesAndIsyakGetsOnly30() {
        var want = EndReminder.off
        want["asr"] = 20; want["fajr"] = 30
        XCTAssertEqual(EndReminder.clean(["asr": 20, "dhuhr": 7, "isha": 20, "fajr": 30, "bogus": 10]), want)
        XCTAssertEqual(EndReminder.clean(["isha": 30])["isha"], 30)
    }

    func testFiresChosenMinutesBeforeTheEnd() {
        XCTAssertEqual(EndReminder.left(win(.asr, hours: 2.5), minutes: 20), 20)
    }

    func testShortWindowNeverFiresEarlierThanAThird() {
        XCTAssertEqual(EndReminder.left(win(.maghrib, hours: 1 + 5.0 / 60), minutes: 30), 21)
    }

    func testOffAndIsya() {
        XCTAssertNil(EndReminder.left(win(.asr, hours: 2), minutes: 0))
        XCTAssertEqual(EndReminder.left(win(.isha, hours: 9), minutes: 30), 30)
    }
}
