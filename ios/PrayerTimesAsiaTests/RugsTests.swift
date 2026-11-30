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
}
