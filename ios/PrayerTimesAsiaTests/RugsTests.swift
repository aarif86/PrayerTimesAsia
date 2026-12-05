import XCTest
@testable import PrayerTimesAsia

/// The prayer rug rules. Same cases as web/tests/rugs.test.ts.
final class RugsTests: XCTestCase {
    func testThreadsPerDay() {
        XCTAssertEqual(Rugs.dayThreads(prayed: 3, excused: false), 3)
        XCTAssertEqual(Rugs.dayThreads(prayed: 0, excused: true), 5)
        XCTAssertEqual(Rugs.dayThreads(prayed: 9, excused: false), 5)
    }

    func testProgressNeverGoesBackwards() {
        XCTAssertEqual(Rugs.progress(totalThreads: 0), Rugs.Progress(finished: 0, woven: 0, fraction: 0))
        XCTAssertEqual(Rugs.progress(totalThreads: 149).finished, 0)
        XCTAssertEqual(Rugs.progress(totalThreads: 150), Rugs.Progress(finished: 1, woven: 0, fraction: 0))
        XCTAssertEqual(Rugs.progress(totalThreads: 225).fraction, 0.5, accuracy: 0.0001)
    }

    func testStarterRugsFollowTheCountry() {
        let sg = Rugs.order(RugCatalog.all, country: "SG")
        XCTAssertEqual(sg.first?.id, "sg/heritage")
        let my = Rugs.order(RugCatalog.all, country: "MY")
        XCTAssertEqual(my.first?.id, "my/modern-malaysia")
        XCTAssertTrue(my.allSatisfy { !$0.ramadan })
    }

    func testEveryRugPictureIsInTheApp() {
        for r in RugCatalog.all {
            XCTAssertNotNil(Bundle.main.path(forResource: r.resource, ofType: "webp"), r.id)
        }
    }

    func testRamadanRugIsGrantedOnlyOnceAndOnlyWhenEarned() {
        var s = Rugs.RamadanState(year: "1448", counted: 20, required: 20, lastDay: "2027-03-09", ended: true, canPick: false, pick: "ramadan/rawdah-green", earned: nil)
        XCTAssertEqual(Rugs.ramadanGrant(s), "ramadan/rawdah-green")
        s.earned = "ramadan/rawdah-green"
        XCTAssertNil(Rugs.ramadanGrant(s))
        s.earned = nil; s.counted = 19
        XCTAssertNil(Rugs.ramadanGrant(s))
        s.counted = 29; s.ended = false
        XCTAssertNil(Rugs.ramadanGrant(s))
        XCTAssertTrue(Rugs.ramadanDayCounts(prayed: 0, excused: true))
        XCTAssertFalse(Rugs.ramadanDayCounts(prayed: 4, excused: false))
    }

    // MARK: Fair calendar

    func testDayStates() {
        let start = "2026-11-28", today = "2026-12-05"
        XCTAssertEqual(Rugs.dayState("2026-12-06", today: today, start: start), .future)
        XCTAssertEqual(Rugs.dayState("2026-12-05", today: today, start: start), .open)
        XCTAssertEqual(Rugs.dayState("2026-12-04", today: today, start: start), .open)
        XCTAssertEqual(Rugs.dayState("2026-12-03", today: today, start: start), .open)
        XCTAssertEqual(Rugs.dayState("2026-12-02", today: today, start: start), .closed)
        XCTAssertEqual(Rugs.dayState("2026-11-28", today: today, start: start), .closed)
        XCTAssertEqual(Rugs.dayState("2026-11-27", today: today, start: start), .beforeStart)
        // Installed today: yesterday is before the start.
        XCTAssertEqual(Rugs.dayState("2026-12-04", today: today, start: today), .beforeStart)
        // Window crossing a month end.
        XCTAssertEqual(Rugs.dayState("2026-11-30", today: "2026-12-01", start: "2026-11-01"), .open)
        XCTAssertEqual(Rugs.dayState("2026-11-29", today: "2026-12-01", start: "2026-11-01"), .open)
        XCTAssertEqual(Rugs.dayState("2026-11-28", today: "2026-12-01", start: "2026-11-01"), .closed)
    }

    func testClockSetBackwardsDoesNotReopenDays() {
        XCTAssertEqual(Rugs.effectiveToday(clock: "2026-12-04", lastSeen: "2026-12-05"), "2026-12-05")
        XCTAssertEqual(Rugs.effectiveToday(clock: "2026-12-06", lastSeen: "2026-12-05"), "2026-12-06")
        XCTAssertEqual(Rugs.effectiveToday(clock: "2026-12-06", lastSeen: nil), "2026-12-06")
    }

    func testOneWrongClockCannotLockRealDays() {
        // A clock a month ahead for a day: the day seen is not kept.
        XCTAssertEqual(Rugs.nextLastSeen(clock: "2027-01-05", lastSeen: "2026-12-05"), "2027-01-05")
        XCTAssertEqual(Rugs.nextLastSeen(clock: "2026-12-05", lastSeen: "2027-01-05"), "2026-12-05")
        XCTAssertEqual(Rugs.effectiveToday(clock: "2026-12-05", lastSeen: "2027-01-05"), "2026-12-05")
        // A day ahead (time zone gap) is still kept.
        XCTAssertEqual(Rugs.effectiveToday(clock: "2026-12-05", lastSeen: "2026-12-06"), "2026-12-06")
    }

    func testExistingPeopleStartFromTheirFirstTick() {
        XCTAssertEqual(Rugs.startDay(existingKeys: ["2026-11-20", "2026-11-25"], today: "2026-12-05"), "2026-11-20")
        XCTAssertEqual(Rugs.startDay(existingKeys: [], today: "2026-12-05"), "2026-12-05")
    }

    func testAtMostFiveThreadsADayOnlyFromTheFairDay() {
        XCTAssertEqual(Rugs.cappedThreads(7.5, day: "2026-12-05", from: "2026-12-05"), 5)
        XCTAssertEqual(Rugs.cappedThreads(7.5, day: "2026-12-01", from: "2026-12-05"), 7.5)
        XCTAssertEqual(Rugs.cappedThreads(3, day: "2026-12-06", from: "2026-12-05"), 3)
        XCTAssertEqual(Rugs.cappedThreads(7.5, day: "2026-12-06", from: nil), 7.5)
    }

    // MARK: Choosing the next rug

    private var sg: [RugInfo] { Rugs.order(RugCatalog.all, country: "SG") }

    func testNoChoicesKeepsTheUsualOrder() {
        for i in 0..<5 {
            XCTAssertEqual(Rugs.rug(at: i, order: sg, chosen: [], all: RugCatalog.all)?.id, sg[i % sg.count].id)
        }
    }

    func testChoosingFreezesWhatWasFinished() {
        let marina = "sg/marina-bay"
        // One rug finished (Heritage), pick Brunei next.
        let chosen = Rugs.choosing("bn/abode-of-peace", at: 1, order: sg, chosen: [], all: RugCatalog.all)
        XCTAssertEqual(chosen, ["sg/heritage", "bn/abode-of-peace"])
        XCTAssertEqual(Rugs.rug(at: 0, order: sg, chosen: chosen, all: RugCatalog.all)?.id, "sg/heritage")
        XCTAssertEqual(Rugs.rug(at: 1, order: sg, chosen: chosen, all: RugCatalog.all)?.id, "bn/abode-of-peace")
        // After the choices the usual order carries on, skipping rugs already woven.
        let third = Rugs.rug(at: 2, order: sg, chosen: chosen, all: RugCatalog.all)?.id
        XCTAssertEqual(third, marina)
    }

    func testAllCountriesOpenAfterAHomeRugIsFinished() {
        let brunei = RugCatalog.all.first { $0.id == "bn/abode-of-peace" }!
        let heritage = RugCatalog.all.first { $0.id == "sg/heritage" }!
        let marina = RugCatalog.all.first { $0.id == "sg/marina-bay" }!
        XCTAssertFalse(Rugs.isOpen(brunei, home: "SG", finished: [], order: sg))
        XCTAssertTrue(Rugs.isOpen(marina, home: "SG", finished: [], order: sg))
        XCTAssertTrue(Rugs.isOpen(brunei, home: "SG", finished: [heritage], order: sg))
        // A country with no rugs of its own has nothing to finish.
        XCTAssertTrue(Rugs.isOpen(brunei, home: "JP", finished: [], order: Rugs.order(RugCatalog.all, country: "JP")))
    }

    func testSurprisePicksOnlyOpenUnfinishedRugs() {
        let open = Array(sg.prefix(3))
        let r = Rugs.surprise(open: open, finished: [open[0]], current: open[1], pick: { _ in 0 })
        XCTAssertEqual(r?.id, open[2].id)
        XCTAssertNil(Rugs.surprise(open: open, finished: [open[0], open[1]], current: open[2], pick: { _ in 0 }))
    }
}
