import XCTest
@testable import PrayerTimesAsia

final class HaramJamaahTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)
    private func times() -> [Prayer: Date] {
        [.fajr: base, .sunrise: base.addingTimeInterval(4800), .dhuhr: base.addingTimeInterval(7 * 3600),
         .asr: base.addingTimeInterval(10 * 3600), .maghrib: base.addingTimeInterval(12 * 3600),
         .isha: base.addingTimeInterval(13.5 * 3600)]
    }
    private func at(_ minutes: Double) -> Date { base.addingTimeInterval(minutes * 60) }

    func testFindsTheTwoHarams() {
        XCTAssertEqual(HaramJamaah.site(at: Coordinates(latitude: 21.4225, longitude: 39.8262)), .makkah)
        XCTAssertEqual(HaramJamaah.site(at: Coordinates(latitude: 24.4672, longitude: 39.6111)), .madinah)
        XCTAssertNil(HaramJamaah.site(at: Coordinates(latitude: 1.3521, longitude: 103.8198)))
        XCTAssertNil(HaramJamaah.site(at: Coordinates(latitude: 21.5433, longitude: 39.1728))) // Jeddah
    }

    func testFirstCallBeforeSubuh() {
        if case .beforeAzan(let p, _, let first)? = HaramJamaah.phase(now: at(-40), times: times(), isFriday: false) {
            XCTAssertEqual(p, .fajr); XCTAssertTrue(first)
        } else { XCTFail("expected before azan") }
        XCTAssertNil(HaramJamaah.phase(now: at(-90), times: times(), isFriday: false))
    }

    func testWaitingThenNearlyThenPassed() {
        if case .waiting(_, _, let e, let l, let nearly)? = HaramJamaah.phase(now: at(5), times: times(), isFriday: false) {
            XCTAssertEqual(e, at(15)); XCTAssertEqual(l, at(20)); XCTAssertFalse(nearly)
        } else { XCTFail("expected waiting") }
        if case .waiting(_, _, _, _, let nearly)? = HaramJamaah.phase(now: at(18), times: times(), isFriday: false) { XCTAssertTrue(nearly) } else { XCTFail() }
        if case .passed? = HaramJamaah.phase(now: at(30), times: times(), isFriday: false) {} else { XCTFail("expected passed") }
        XCTAssertNil(HaramJamaah.phase(now: at(45), times: times(), isFriday: false))
    }

    func testFridayZohorHasNoWait() {
        let z = base.addingTimeInterval(7 * 3600)
        if case .friday(_, let started)? = HaramJamaah.phase(now: z.addingTimeInterval(-600), times: times(), isFriday: true) { XCTAssertFalse(started) } else { XCTFail() }
        if case .friday(_, let started)? = HaramJamaah.phase(now: z.addingTimeInterval(600), times: times(), isFriday: true) { XCTAssertTrue(started) } else { XCTFail() }
    }

    func testMaghribIsShort() {
        let m = base.addingTimeInterval(12 * 3600)
        if case .waiting(_, _, _, let l, _)? = HaramJamaah.phase(now: m.addingTimeInterval(60), times: times(), isFriday: false) {
            XCTAssertEqual(l, m.addingTimeInterval(480))
        } else { XCTFail() }
    }

    func testNoCardBetweenPrayers() {
        XCTAssertNil(HaramJamaah.phase(now: at(7 * 60 - 60 * 3), times: times(), isFriday: false))
    }

    func testRamadanIsyakCardStaysForTaraweeh() {
        let isha = base.addingTimeInterval(810 * 60)
        XCTAssertNil(HaramJamaah.phase(now: isha.addingTimeInterval(30 * 60), times: times(), isFriday: false, ramadan: false))
        if case .passed(let p, _, _)? = HaramJamaah.phase(now: isha.addingTimeInterval(30 * 60), times: times(), isFriday: false, ramadan: true) { XCTAssertEqual(p, .isha) } else { XCTFail("expected passed") }
        XCTAssertNil(HaramJamaah.phase(now: isha.addingTimeInterval(70 * 60), times: times(), isFriday: false, ramadan: true))
    }
}
