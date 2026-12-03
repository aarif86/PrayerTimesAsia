import XCTest
@testable import PrayerTimesAsia

/// Which alerts get one of the 60 slots: the five prayers on time keep the longest stretch.
final class AlertChooseTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func alert(_ id: String, hours: Double, essential: Bool) -> NotificationScheduler.Alert {
        .init(id: id, title: id, body: "", fireDate: now.addingTimeInterval(hours * 3600), essential: essential)
    }

    /// 6 prayers a day on time, 6 early reminders a day.
    private func days(_ n: Int, extras: Bool) -> [NotificationScheduler.Alert] {
        var out: [NotificationScheduler.Alert] = []
        for d in 0..<n {
            for p in 0..<6 {
                let h = Double(d * 24 + 3 + p * 3)
                out.append(alert("p\(d)-\(p)", hours: h, essential: true))
                if extras { out.append(alert("e\(d)-\(p)", hours: h - 0.25, essential: false)) }
            }
        }
        return out
    }

    func testNoExtrasUsesAllSixtySlotsOnPrayers() {
        let chosen = NotificationScheduler.choose(days(12, extras: false), now: now)
        XCTAssertEqual(chosen.count, 60)
        XCTAssertTrue(chosen.allSatisfy { $0.essential })
    }

    func testExtrasNeverShortenThePrayersBelowSevenDays() {
        let chosen = NotificationScheduler.choose(days(12, extras: true), now: now)
        XCTAssertLessThanOrEqual(chosen.count, 60)
        let prayers = chosen.filter { $0.essential }
        XCTAssertGreaterThanOrEqual(prayers.count, 40)
        XCTAssertGreaterThanOrEqual(prayers.last!.fireDate.timeIntervalSince(now), 6 * 86_400)
    }

    func testExtrasStayInsideThePrayerStretchAndAreSorted() {
        let chosen = NotificationScheduler.choose(days(12, extras: true), now: now)
        let lastPrayer = chosen.filter { $0.essential }.last!.fireDate
        XCTAssertTrue(chosen.allSatisfy { $0.fireDate <= lastPrayer })
        XCTAssertEqual(chosen.map(\.fireDate), chosen.map(\.fireDate).sorted())
    }

    func testPastAlertsAreDropped() {
        let all = [alert("old", hours: -1, essential: true), alert("new", hours: 1, essential: true)]
        XCTAssertEqual(NotificationScheduler.choose(all, now: now).map(\.id), ["new"])
    }

    func testOnlyExtrasStillWork() {
        let all = (0..<5).map { alert("e\($0)", hours: Double($0 + 1), essential: false) }
        XCTAssertEqual(NotificationScheduler.choose(all, now: now).count, 5)
    }
}
