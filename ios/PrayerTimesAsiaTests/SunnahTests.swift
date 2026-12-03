import XCTest
@testable import PrayerTimesAsia

/// The sunnah rawatib. Same cases as web/tests/sunnah.test.ts.
final class SunnahTests: XCTestCase {
    func testOnlyTheTenStressedRakaat() {
        XCTAssertEqual(Sunnah.all.map(\.id.rawValue), ["fajr-before", "dhuhr-before", "dhuhr-after", "maghrib-after", "isha-after"])
        XCTAssertEqual(Sunnah.all.reduce(0) { $0 + $1.rakaat }, 10)
        XCTAssertTrue(Sunnah.groups(for: .asr).isEmpty)
        XCTAssertTrue(Sunnah.groups(for: .sunrise).isEmpty)
        XCTAssertEqual(Sunnah.groups(for: .dhuhr).map(\.isBefore), [true, false])
    }

    func testHalfAThreadEachDoubledInRamadanNeverMoreThanFive() {
        XCTAssertEqual(Sunnah.dayThreads(done: 0, ramadan: false), 0)
        XCTAssertEqual(Sunnah.dayThreads(done: 5, ramadan: false), 2.5)
        XCTAssertEqual(Sunnah.dayThreads(done: 5, ramadan: true), 5)
        XCTAssertEqual(Sunnah.dayThreads(done: 9, ramadan: false), 2.5)
        XCTAssertEqual(Sunnah.dayThreads(done: -1, ramadan: true), 0)
    }

    func testHalfThreadsStillGiveWholeThreadsOnTheRug() {
        XCTAssertEqual(Rugs.progress(totalThreads: 149.5).woven, 149)
        XCTAssertEqual(Rugs.progress(totalThreads: 149.5).finished, 0)
        XCTAssertEqual(Rugs.progress(totalThreads: 149.5).fraction, 149.0 / 150.0, accuracy: 0.0001)
        XCTAssertEqual(Rugs.progress(totalThreads: 150.5).finished, 1)
        XCTAssertEqual(Rugs.progress(totalThreads: 150.5).woven, 0)
    }

    func testOnByDefaultAndNothingTickedAtStart() {
        let p = Preferences()
        XCTAssertTrue(p.showSunnah)
        XCTAssertTrue(p.sunnahLog.isEmpty)
    }

    func testOldPreferencesStillLoadAndSunnahStaysApartFromThePrayers() throws {
        let old = try JSONDecoder().decode(Preferences.self, from: Data(#"{"trackerEnabled":true,"rugArchived":12}"#.utf8))
        XCTAssertTrue(old.showSunnah)
        XCTAssertEqual(old.rugArchived, 12)
        var p = Preferences()
        p.sunnahLog["2026-12-03"] = [.fajrBefore, .ishaAfter]
        let back = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(back.sunnahLog["2026-12-03"], [.fajrBefore, .ishaAfter])
        // Only the five prayers ever count for a day, the streak and Ramadan.
        XCTAssertTrue(back.prayedLog.isEmpty)
        XCTAssertFalse(Rugs.ramadanDayCounts(prayed: 0, excused: false))
    }

    func testHadithSources() {
        XCTAssertEqual(Sunnah.hadith(for: .fajr).ref, "Sahih Muslim 725a")
        for p in [Prayer.dhuhr, .maghrib, .isha] { XCTAssertTrue(Sunnah.hadith(for: p).ref.contains("Sahih al-Bukhari 1180")) }
        XCTAssertTrue(Sunnah.fajrHadith.arabic.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) })
        XCTAssertTrue(Sunnah.tenHadith.arabic.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) })
    }

    func testWordsInThreeLanguages() {
        XCTAssertEqual(AppWords.text("sunnah.before", .en, ["n": 2]), "Before 2")
        XCTAssertEqual(AppWords.text("sunnah.before", .ms, ["n": 2]), "Qabliyah 2")
        XCTAssertTrue(AppWords.text("sunnah.after", .id, ["n": 2]).contains("Ba"))
    }
}
