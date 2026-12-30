import XCTest
@testable import PrayerTimesAsia

/// Fun prayer reminders: one theme a day, the same on every platform, short and plain.
final class FunLinesTests: XCTestCase {
    private let prayers: [Prayer] = [.fajr, .dhuhr, .asr, .maghrib, .isha]

    private let names: [Prayer: String] = [.fajr: "Subuh", .dhuhr: "Zohor", .asr: "Ashar", .maghrib: "Maghrib", .isha: "Isyak"]

    private func civil(_ offset: Int) -> (Int, Int, Int) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 1 + offset))!
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return (c.year!, c.month!, c.day!)
    }

    func testNeverTheSameThemeTwoDaysInARow() {
        for n in 0..<5000 { XCTAssertNotEqual(FunLines.surpriseTheme(day: n), FunLines.surpriseTheme(day: n + 1)) }
    }

    func testNoRepeatWithin40DaysInSurpriseMe() {
        for p in prayers {
            var last: [String: Int] = [:]
            for i in 0..<400 {
                let (y, m, d) = civil(i)
                let line = FunLines.line(.surprise, lang: .en, prayer: p, friday: false, ramadan: false, hijriDay: 1, year: y, month: m, day: d, name: "{p}")!
                if let was = last[line] { XCTAssertGreaterThanOrEqual(i - was, 40, line) }
                last[line] = i
            }
        }
    }

    func testPlainAndOtherLanguagesGetNoFunLine() {
        XCTAssertNil(FunLines.line(.plain, lang: .en, prayer: .fajr, friday: false, ramadan: false, hijriDay: 1, year: 2026, month: 12, day: 5, name: "Subuh"))
        XCTAssertNil(FunLines.line(.surprise, lang: .ms, prayer: .fajr, friday: false, ramadan: false, hijriDay: 1, year: 2026, month: 12, day: 5, name: "Subuh"))
        XCTAssertNil(FunLines.line(.surprise, lang: .id, prayer: .isha, friday: false, ramadan: false, hijriDay: 1, year: 2026, month: 12, day: 5, name: "Isya"))
        XCTAssertNil(FunLines.line(.surprise, lang: .en, prayer: .sunrise, friday: false, ramadan: false, hijriDay: 1, year: 2026, month: 12, day: 5, name: "Syuruk"))
    }

    func testFridayRamadanAndFavouriteSets() {
        let fri = FunLines.line(.surprise, lang: .en, prayer: .dhuhr, friday: true, ramadan: false, hijriDay: 1, year: 2026, month: 12, day: 4, name: "{p}")!
        XCTAssertTrue(FunLines.friday.contains(fri))
        let ram = FunLines.line(.surprise, lang: .en, prayer: .asr, friday: false, ramadan: true, hijriDay: 3, year: 2027, month: 2, day: 10, name: "{p}")!
        XCTAssertTrue(FunLines.ramadan["asr"]!.contains(ram))
        for mode in [FunMode.rhyme, .bulletin, .sun, .barakah, .arabic] {
            let line = FunLines.line(mode, lang: .en, prayer: .dhuhr, friday: true, ramadan: false, hijriDay: 1, year: 2026, month: 12, day: 4, name: "{p}")!
            XCTAssertTrue(FunLines.themes[mode.rawValue]!["dhuhr"]!.contains(line))
        }
    }

    func testEveryRamadanDayHasItsOwnLine() {
        for p in prayers {
            var seen = Set<String>()
            for h in 1...30 {
                seen.insert(FunLines.line(.surprise, lang: .en, prayer: p, friday: false, ramadan: true, hijriDay: h, year: 2027, month: 3, day: h, name: "{p}")!)
            }
            XCTAssertEqual(seen.count, 30)
        }
    }

    func testShortAndPlain() {
        for i in 0..<120 {
            let (y, m, d) = civil(i)
            for p in prayers {
                for mode in [FunMode.surprise, .rhyme, .bulletin, .sun, .barakah, .arabic] {
                    let line = FunLines.line(mode, lang: .en, prayer: p, friday: i % 7 == 4, ramadan: i > 60 && i % 40 < 30, hijriDay: (i % 30) + 1,
                                             year: y, month: m, day: d, name: names[p]!)!
                    XCTAssertFalse(line.contains("{p}"))
                    XCTAssertFalse(line.contains(":") || line.contains("—") || line.contains("–"), line)
                    XCTAssertLessThanOrEqual(line.count, 70, line)
                }
            }
        }
    }

    /// The same expected lines as the web and Android tests, so all three agree.
    func testSameLinesAsWebAndAndroid() {
        func f(_ mode: FunMode, _ p: Prayer, _ fri: Bool, _ ram: Bool, _ hd: Int, _ y: Int, _ m: Int, _ d: Int, _ n: String) -> String? {
            FunLines.line(mode, lang: .en, prayer: p, friday: fri, ramadan: ram, hijriDay: hd, year: y, month: m, day: d, name: n)
        }
        XCTAssertEqual(f(.surprise, .fajr, false, false, 1, 2026, 12, 5, "Subuh"), "Early bird and early light. Subuh time, a start that is bright.")
        XCTAssertEqual(f(.surprise, .maghrib, false, false, 1, 2026, 12, 6, "Maghrib"), "Weather bulletin. A mild evening and Maghrib time.")
        XCTAssertEqual(f(.surprise, .dhuhr, true, false, 1, 2026, 12, 11, "Jumaat"), "Friday news. The whole week deserves a pause, Jumaat time.")
        XCTAssertEqual(f(.surprise, .isha, false, true, 9, 2027, 2, 16, "Isyak"), "Warm hearts and a full plate. Isyak time, it is not late.")
        XCTAssertEqual(f(.rhyme, .asr, false, false, 1, 2026, 12, 7, "Asar"), "Light is leaving, day is thin. Asar time, a calm within.")
        XCTAssertEqual(f(.sun, .isha, false, false, 1, 2027, 1, 1, "Isyak"), "Moon here. Sweet dreams soon. Isyak is open.")
        XCTAssertEqual(f(.surprise, .asr, false, false, 1, 2026, 12, 8, "Asar"), "\u{200E}أهلا · Hello, golden light. Asar is open.")
        XCTAssertEqual(f(.surprise, .isha, false, false, 1, 2026, 12, 9, "Isyak"), "Quiet hour and a dimming light. Isyak time, then say goodnight.")
    }

    func testOnByDefaultAndOldSettingsKeepIt() throws {
        let old = try JSONDecoder().decode(Preferences.self, from: Data("{}".utf8))
        XCTAssertEqual(old.funReminders, .surprise)
    }

    // MARK: mix and match (voices, styles, pet names)

    private func mixLine(_ mix: ReminderMix, _ p: Prayer, _ offset: Int, lang: RamadanContent.Lang = .en, friday: Bool = false) -> String {
        let (y, m, d) = civil(offset)
        return FunLines.reminderLine(mix, lang: lang, prayer: p, friday: friday, ramadan: false, hijriDay: 1, year: y, month: m, day: d, name: "Zohor", classic: { "classic Zohor" })
    }

    func testEveryVoiceHasSixtyLinesPerPrayer() {
        for v in FunLines.voices where v != "classic" {
            for p in prayers { XCTAssertEqual(FunLines.tones[v]?[p.rawValue]?.count, 60, "\(v) \(p)") }
        }
    }

    func testMixNeverRepeatsThePickTwoDaysRunning() {
        let picks = ["gentle", "mindful", "loving"]
        for n in 0..<3000 { XCTAssertNotEqual(FunLines.dayPick(picks, day: n), FunLines.dayPick(picks, day: n + 1)) }
    }

    func testOlderChoiceCarriesOver() {
        XCTAssertEqual(FunLines.mix(from: .plain), ReminderMix())
        XCTAssertEqual(FunLines.mix(from: .rhyme).picks, ["rhyme"])
        XCTAssertTrue(FunLines.mix(from: .surprise).mixOn)
        XCTAssertEqual(FunLines.mix(from: .surprise).picks, ["rhyme", "bulletin", "sun", "barakah", "arabic"])
        let old = try? JSONDecoder().decode(Preferences.self, from: Data("{\"funReminders\":\"plain\"}".utf8))
        XCTAssertEqual(old?.reminderPicks, ["classic"])
        XCTAssertEqual(old?.reminderMixOn, false)
    }

    func testCleaningPicksAndNames() {
        XCTAssertEqual(FunLines.cleanPicks(["nope", "gentle", "gentle", "loving"], mixOn: true), ["gentle", "loving"])
        XCTAssertEqual(FunLines.cleanPicks(["gentle", "loving"], mixOn: false), ["gentle"])
        XCTAssertEqual(FunLines.cleanPicks([], mixOn: true), ["classic"])
        XCTAssertEqual(FunLines.cleanPets([" Aarif ", "aarif", "My Heart", String(repeating: "x", count: 40), "Dear"]),
                       ["Aarif", "My Heart", String(repeating: "x", count: 20)])
    }

    func testClassicAndOtherLanguagesFallBack() {
        XCTAssertEqual(mixLine(ReminderMix(picks: ["classic"]), .dhuhr, 3), "classic Zohor")
        XCTAssertEqual(mixLine(ReminderMix(picks: ["gentle"]), .dhuhr, 3, lang: .ms), "classic Zohor")
    }

    func testPetNameGoesFirstAndStylesNeverGetOne() {
        let voice = ReminderMix(picks: ["gentle"], petOn: true, pets: ["Aarif"])
        XCTAssertTrue(mixLine(voice, .fajr, 4).hasPrefix("Aarif, "))
        let style = ReminderMix(picks: ["rhyme"], petOn: true, pets: ["Aarif"])
        XCTAssertFalse(mixLine(style, .fajr, 4).hasPrefix("Aarif"))
        XCTAssertEqual(mixLine(ReminderMix(picks: ["classic"], petOn: true, pets: ["Habibi"]), .dhuhr, 4), "Habibi, classic Zohor")
        XCTAssertEqual(FunLines.withPetName("Dear", "Zohor is here.", prayerName: "Zohor"), "Dear, Zohor is here.")
        XCTAssertEqual(FunLines.withPetName("Dear", "I hope you are well.", prayerName: "Zohor"), "Dear, I hope you are well.")
        XCTAssertEqual(FunLines.withPetName("Dear", "Take a calm breath. Zohor is in.", prayerName: "Zohor"), "Dear, take a calm breath. Zohor is in.")
    }

    func testMixMovesWithMySettings() {
        var p = Preferences()
        p.reminderMixOn = false; p.reminderPicks = ["loving"]; p.petNamesOn = true; p.petNames = ["Aarif"]
        let back = MovedSettings(p).applied(to: Preferences())
        XCTAssertEqual(back.reminderMixOn, false)
        XCTAssertEqual(back.reminderPicks, ["loving"])
        XCTAssertEqual(back.petNamesOn, true)
        XCTAssertEqual(back.petNames, ["Aarif"])
        XCTAssertEqual(MovedSettings(Preferences()).reminderPicks, nil)
    }
}
