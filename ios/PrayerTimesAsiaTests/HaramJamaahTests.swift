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
        if case .beforeAzan(let p, _, let first)? = HaramJamaah.phase(now: at(-40), times: times(), site: .makkah, isFriday: false) {
            XCTAssertEqual(p, .fajr); XCTAssertTrue(first)
        } else { XCTFail("expected before azan") }
        XCTAssertNil(HaramJamaah.phase(now: at(-90), times: times(), site: .makkah, isFriday: false))
    }

    func testWaitingThenNearlyThenPassed() {
        if case .waiting(_, _, let e, let l, let nearly)? = HaramJamaah.phase(now: at(5), times: times(), site: .makkah, isFriday: false) {
            XCTAssertEqual(e, at(14)); XCTAssertEqual(l, at(20)); XCTAssertFalse(nearly)
        } else { XCTFail("expected waiting") }
        if case .waiting(_, _, _, _, let nearly)? = HaramJamaah.phase(now: at(18), times: times(), site: .makkah, isFriday: false) { XCTAssertTrue(nearly) } else { XCTFail() }
        if case .passed? = HaramJamaah.phase(now: at(30), times: times(), site: .makkah, isFriday: false) {} else { XCTFail("expected passed") }
        XCTAssertNil(HaramJamaah.phase(now: at(45), times: times(), site: .makkah, isFriday: false))
    }

    func testFridayZohorHasNoWait() {
        let z = base.addingTimeInterval(7 * 3600)
        func part(_ seconds: Double) -> HaramJamaah.FridayPart? {
            if case .friday(_, let part)? = HaramJamaah.phase(now: z.addingTimeInterval(seconds), times: times(), site: .makkah, isFriday: true) { return part }
            return nil
        }
        XCTAssertEqual(part(-600), .before)
        XCTAssertEqual(part(240), .azan)
        XCTAssertEqual(part(300), .khutbah)
        let line = HaramJamaah.fridayLine(azan: z, at: .makkah)
        XCTAssertEqual(line.steps, [.azan, .khutbah, .jumaat, .janazah])
        XCTAssertEqual(line.position(z.addingTimeInterval(-600)).pos, 0)
        XCTAssertEqual(line.position(z.addingTimeInterval(44 * 60)).seg, 1)
    }

    func testMaghribIsShort() {
        let m = base.addingTimeInterval(12 * 3600)
        if case .waiting(_, _, _, let l, _)? = HaramJamaah.phase(now: m.addingTimeInterval(60), times: times(), site: .makkah, isFriday: false) {
            XCTAssertEqual(l, m.addingTimeInterval(480))
        } else { XCTFail() }
    }

    func testNoCardBetweenPrayers() {
        XCTAssertNil(HaramJamaah.phase(now: at(7 * 60 - 60 * 3), times: times(), site: .makkah, isFriday: false))
    }

    func testRamadanIsyakCardStaysForTaraweeh() {
        let isha = base.addingTimeInterval(810 * 60)
        XCTAssertNil(HaramJamaah.phase(now: isha.addingTimeInterval(30 * 60), times: times(), site: .makkah, isFriday: false, ramadan: false))
        if case .passed(let p, _, _)? = HaramJamaah.phase(now: isha.addingTimeInterval(30 * 60), times: times(), site: .makkah, isFriday: false, ramadan: true) { XCTAssertEqual(p, .isha) } else { XCTFail("expected passed") }
        XCTAssertNil(HaramJamaah.phase(now: isha.addingTimeInterval(70 * 60), times: times(), site: .makkah, isFriday: false, ramadan: true))
    }

    func testQubaHasItsOwnCircleAndTimes() {
        XCTAssertEqual(HaramJamaah.site(at: Coordinates(latitude: 24.4392, longitude: 39.6172)), .quba)
        XCTAssertEqual(HaramJamaah.site(at: Coordinates(latitude: 24.4437, longitude: 39.6172)), .quba) // 500 m north
        XCTAssertEqual(HaramJamaah.site(at: Coordinates(latitude: 24.4502, longitude: 39.6172)), .madinah) // 1.2 km north
        let prayers: [Prayer] = [.fajr, .dhuhr, .asr, .maghrib, .isha]
        XCTAssertEqual(prayers.map { HaramJamaah.gap($0, at: .quba)?.low }, [25, 20, 20, 10, 20])
        XCTAssertEqual(prayers.map { HaramJamaah.gap($0, at: .quba, ramadan: true)?.low }, [10, 20, 20, 10, 10])
        XCTAssertNil(HaramJamaah.phase(now: at(-40), times: times(), site: .quba, isFriday: false))
        if case .beforeAzan(_, _, let first)? = HaramJamaah.phase(now: at(-15), times: times(), site: .quba, isFriday: false) { XCTAssertFalse(first) } else { XCTFail("expected before azan") }
        if case .waiting(_, _, _, let l, _)? = HaramJamaah.phase(now: at(723), times: times(), site: .quba, isFriday: false) { XCTAssertEqual(l, at(730)) } else { XCTFail("expected waiting") }
        if case .passed? = HaramJamaah.phase(now: at(732), times: times(), site: .quba, isFriday: false) {} else { XCTFail("expected passed") }
    }

    func testQubaNeverHasAJanazahPart() {
        for ramadan in [false, true] {
            for p in [Prayer.fajr, .dhuhr, .asr, .maghrib, .isha] {
                XCTAssertFalse(HaramJamaah.line(p, azan: base, at: .quba, ramadan: ramadan).steps.contains(.janazah))
            }
        }
        XCTAssertFalse(HaramJamaah.fridayLine(azan: base, at: .quba).steps.contains(.janazah))
    }

    func testTheLineMovesThroughEqualParts() {
        let line = HaramJamaah.line(.maghrib, azan: at(720), at: .quba)
        XCTAssertEqual(line.position(at(700)).pos, 0)
        XCTAssertEqual(line.position(at(725)).pos, 0.5)
        XCTAssertEqual(line.position(at(900)).pos, 1)
        for site in [HaramJamaah.Site.makkah, .madinah, .quba] {
            for ramadan in [false, true] {
                for p in [Prayer.fajr, .dhuhr, .asr, .maghrib, .isha] {
                    let l = HaramJamaah.line(p, azan: base, at: site, ramadan: ramadan)
                    XCTAssertEqual(l.marks.count, l.steps.count + 1)
                    XCTAssertEqual(l.marks.sorted(), l.marks)
                }
            }
        }
    }
}
