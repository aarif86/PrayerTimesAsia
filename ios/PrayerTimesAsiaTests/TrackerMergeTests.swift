import XCTest
@testable import PrayerTimesAsia

/// Two devices share the tracker by adding to it, never by taking from it.
final class TrackerMergeTests: XCTestCase {
    func testTicksFromBothDevicesAreKept() {
        var a = TrackerRecord(); a.prayedLog["2026-12-01"] = [.fajr, .dhuhr]
        var b = TrackerRecord(); b.prayedLog["2026-12-01"] = [.asr]; b.prayedLog["2026-12-02"] = [.fajr]
        let m = a.merged(with: b)
        XCTAssertEqual(m.prayedLog["2026-12-01"], [.fajr, .dhuhr, .asr])
        XCTAssertEqual(m.prayedLog["2026-12-02"], [.fajr])
        XCTAssertEqual(m, b.merged(with: a))
    }

    func testMergingTwiceChangesNothing() {
        var a = TrackerRecord(); a.prayedLog["2026-12-01"] = [.fajr]; a.rugArchived = 3
        let m = a.merged(with: a)
        XCTAssertEqual(m, a)
        XCTAssertEqual(m.merged(with: a), m)
    }

    func testThreadsAlreadyWovenNeverGoDown() {
        var a = TrackerRecord(); a.rugArchived = 12
        var b = TrackerRecord(); b.rugArchived = 7.5
        XCTAssertEqual(a.merged(with: b).rugArchived, 12)
        XCTAssertEqual(b.merged(with: a).rugArchived, 12)
    }

    func testMadeUpStaysInsidePrayed() {
        var a = TrackerRecord(); a.prayedLog["2026-12-01"] = [.fajr]; a.madeUpLog["2026-12-01"] = [.fajr]
        var b = TrackerRecord(); b.madeUpLog["2026-12-03"] = [.isha]
        let m = a.merged(with: b)
        XCTAssertEqual(m.madeUpLog["2026-12-01"], [.fajr])
        XCTAssertNil(m.madeUpLog["2026-12-03"])
    }

    func testRamadanRugClashPicksTheSameOnBothSides() {
        var a = TrackerRecord(); a.ramadanEarned["1448"] = "rawdah"
        var b = TrackerRecord(); b.ramadanEarned["1448"] = "makkah"
        XCTAssertEqual(a.merged(with: b).ramadanEarned, b.merged(with: a).ramadanEarned)
    }

    func testOnlyTheTrackerIsApplied() {
        var prefs = Preferences()
        prefs.followTravel = true
        var r = TrackerRecord(); r.prayedLog["2026-12-01"] = [.maghrib]; r.rugArchived = 2
        prefs.apply(r)
        XCTAssertEqual(prefs.prayedLog["2026-12-01"], [.maghrib])
        XCTAssertEqual(prefs.rugArchived, 2)
        XCTAssertTrue(prefs.followTravel)
        XCTAssertEqual(prefs.trackerRecord, r)
    }

    func testOldDaysAreIgnoredSoThreadsAreNotCountedTwice() {
        var r = TrackerRecord()
        r.prayedLog["2025-01-01"] = [.fajr]; r.madeUpLog["2025-01-01"] = [.fajr]; r.sunnahLog["2025-01-01"] = [.fajrBefore]
        r.prayedLog["2026-12-01"] = [.fajr]
        let cut = r.dropping(prayedBefore: "2025-06-01", sunnahBefore: "2025-06-01")
        XCTAssertEqual(Array(cut.prayedLog.keys), ["2026-12-01"])
        XCTAssertTrue(cut.madeUpLog.isEmpty)
        XCTAssertTrue(cut.sunnahLog.isEmpty)
        XCTAssertEqual(r.dropping(prayedBefore: nil, sunnahBefore: nil), r)
    }

    func testRestDaysAreNeverShared() {
        var prefs = Preferences()
        prefs.excusedDays = ["2026-12-01"]
        XCTAssertEqual(prefs.trackerRecord, TrackerRecord())
    }
}
