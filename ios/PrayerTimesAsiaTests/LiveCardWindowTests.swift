import XCTest
@testable import PrayerTimesAsia

/// The Lock Screen card shows from an hour before a prayer until it ends.
final class LiveCardWindowTests: XCTestCase {
    private let tz = TimeZone(identifier: "Asia/Singapore")!

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = day; c.hour = hour; c.minute = minute
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.date(from: c)!
    }

    private func day(_ d: Int) -> WidgetSnapshot.Day {
        let t: [Prayer: (Int, Int)] = [.fajr: (5, 29), .sunrise: (6, 50), .dhuhr: (12, 53), .asr: (16, 17), .maghrib: (18, 54), .isha: (20, 8)]
        var times: [String: Date] = [:]
        for (p, hm) in t { times[p.rawValue] = at(d, hm.0, hm.1) }
        return .init(year: 2026, month: 11, day: d, times: times)
    }

    private var snapshot: WidgetSnapshot {
        WidgetSnapshot(placeName: "Singapore", flag: "", timeZoneID: tz.identifier, naming: .malay, use24Hour: false,
                       sourceLabel: "MUIS", days: [day(25), day(26)], updated: .now)
    }

    func testHiddenBetweenSyurukAndAnHourBeforeZohor() {
        XCTAssertNil(LiveCardWindow.current(snapshot, at: at(25, 8)))
        XCTAssertNil(LiveCardWindow.current(snapshot, at: at(25, 11, 52)))
    }

    func testOpensAnHourBeforeZohorAndRunsUntilAsr() {
        let w = LiveCardWindow.current(snapshot, at: at(25, 11, 53))
        XCTAssertEqual(w?.prayer, .dhuhr)
        XCTAssertEqual(w?.endsAt, at(25, 16, 17))
        XCTAssertEqual(LiveCardWindow.current(snapshot, at: at(25, 14))?.prayer, .dhuhr)
        XCTAssertEqual(LiveCardWindow.current(snapshot, at: at(25, 16, 17))?.prayer, .asr)
    }

    func testSubuhCardEndsAtSyuruk() {
        XCTAssertEqual(LiveCardWindow.current(snapshot, at: at(26, 4, 30))?.prayer, .fajr)
        XCTAssertEqual(LiveCardWindow.current(snapshot, at: at(26, 6, 49))?.endsAt, at(26, 6, 50))
    }

    func testIshaEndsAtMidnight() {
        let w = LiveCardWindow.current(snapshot, at: at(25, 22))
        XCTAssertEqual(w?.prayer, .isha)
        XCTAssertEqual(w?.endsAt, at(26, 0))
        XCTAssertNil(LiveCardWindow.current(snapshot, at: at(26, 0, 1)))
    }

    func testCardPayloadStaysUnderFourKilobytes() throws {
        let data = try JSONEncoder().encode(snapshot)
        let state = PrayerActivityAttributes.ContentState(prayerName: "Zohor", symbol: "sun.max", time: at(25, 12, 53),
                                                          timeText: "12:53 PM", endsAt: at(25, 16, 17), snapshot: data, updated: .now)
        XCTAssertLessThan(try JSONEncoder().encode(state).count, 4096)
    }
}
