import XCTest
@testable import PrayerTimesAsia

final class EventLogTests: XCTestCase {
    private func fresh() -> UserDefaults {
        let d = UserDefaults(suiteName: "test.eventLog")!
        d.removePersistentDomain(forName: "test.eventLog")
        return d
    }

    func testKeepsOnlyTheLast50() {
        let d = fresh()
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        for i in 0..<80 { EventLog.record(i % 2 == 0 ? .appOpened : .alertTapped, at: start.addingTimeInterval(Double(i) * 60), defaults: d) }
        XCTAssertEqual(EventLog.lines(now: start.addingTimeInterval(80 * 60), defaults: d).count, 50)
    }

    func testDropsLinesOlderThanSevenDays() {
        let d = fresh()
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        EventLog.record(.appOpened, at: start, defaults: d)
        XCTAssertEqual(EventLog.lines(now: start.addingTimeInterval(8 * 86_400), defaults: d).count, 0)
    }

    func testSameEventTwiceInHalfAMinuteIsOneLine() {
        let d = fresh()
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        EventLog.record(.alertTapped, at: t, defaults: d)
        EventLog.record(.alertTapped, at: t.addingTimeInterval(10), defaults: d)
        XCTAssertEqual(EventLog.lines(now: t, defaults: d).count, 1)
    }

    func testClearEmptiesTheLog() {
        let d = fresh()
        EventLog.record(.appOpened, defaults: d)
        EventLog.clear(defaults: d)
        XCTAssertEqual(EventLog.count(defaults: d), 0)
    }
}
