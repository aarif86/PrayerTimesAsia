import XCTest
@testable import PrayerTimesAsia

/// The guided alerts setup: the answers start from what is saved, apply writes only what was asked,
/// and nothing the guide does not know about is lost.
final class AlertGuideTests: XCTestCase {
    func testAFreshPhoneStartsOnTheUsualChoices() {
        let a = AlertGuideAnswers(Preferences())
        XCTAssertFalse(a.chooseEach)
        for prayer in Prayer.obligatory { XCTAssertEqual(a.azan[prayer], .azan) }
        XCTAssertFalse(a.subuhAlarm)
        XCTAssertFalse(a.tahajjud)
        XCTAssertTrue(a.remind)
        XCTAssertFalse(a.remindByAlarm)
        XCTAssertEqual(a.remindMinutes, 15)
        XCTAssertTrue(a.jumaat)
        XCTAssertEqual(a.jumaatMinutes, 60)
    }

    func testAPhoneThatUsedTheGuideKeepsItsNoReminders() {
        var p = Preferences()
        p.alertGuideDone = true
        let a = AlertGuideAnswers(p)
        XCTAssertFalse(a.remind)
        XCTAssertFalse(a.jumaat)
    }

    func testQuietSubuhIsReadAsNotification() {
        var p = Preferences()
        p.quietPrayers = [.fajr]
        let a = AlertGuideAnswers(p)
        XCTAssertEqual(a.azan[.fajr], .notification)
        XCTAssertEqual(a.azan[.asr], .azan)
        XCTAssertTrue(a.chooseEach)
    }

    func testQuestionOneChangesOnlyTheNotificationNotTheAlarms() {
        var p = Preferences()
        p.asrAlarm = .plus10
        p.wakeUp = .atFajr
        var a = AlertGuideAnswers(p)
        a.azan[.fajr] = .notification
        a.azan[.asr] = .off
        a.apply(to: &p, questions: [.azan])
        XCTAssertEqual(p.quietPrayers, [.fajr])
        XCTAssertTrue(p.azanSound)
        XCTAssertFalse(p.notifies(.asr))
        XCTAssertEqual(p.asrAlarm, .plus10)
        XCTAssertEqual(p.wakeUp, .atFajr)
        XCTAssertTrue(p.alertGuideDone)
    }

    func testAzanForOnePrayerWhenTheAzanWasOffDoesNotTurnItOnForTheOthers() {
        var p = Preferences()
        p.azanSound = false
        p.setAzanChoice(.azan, .maghrib)
        XCTAssertTrue(p.azanSound)
        XCTAssertTrue(p.azanPlays(.maghrib))
        XCTAssertFalse(p.azanPlays(.asr))
    }

    func testTheOldTahajjudChoiceMovesToTheTahajjudAlarm() {
        var p = Preferences()
        p.wakeUp = .fajrMinus30
        var a = AlertGuideAnswers(p)
        XCTAssertTrue(a.tahajjud)
        XCTAssertFalse(a.subuhAlarm)
        // Saying yes to a Subuh alarm keeps the tahajjud alarm too.
        a.subuhAlarm = true
        a.subuhTiming = .sunriseMinus30
        a.apply(to: &p, questions: [.subuhAlarm])
        XCTAssertEqual(p.wakeUp, .sunriseMinus30)
        XCTAssertEqual(p.tahajjudAlarm, .fajrMinus30)
        XCTAssertTrue(p.anyAlarm)
    }

    func testTahajjudCanBeAnHourBefore() {
        var p = Preferences()
        var a = AlertGuideAnswers(p)
        a.tahajjud = true
        a.tahajjudTiming = .fajrMinus60
        a.apply(to: &p, questions: [.tahajjud])
        XCTAssertEqual(p.tahajjudAlarm, .fajrMinus60)
        a.tahajjud = false
        a.apply(to: &p, questions: [.tahajjud])
        XCTAssertNil(p.tahajjudAlarm)
    }

    func testRemindByNotificationAndByAlarm() {
        var p = Preferences()
        p.dhuhrAlarm = .plus10   // an alarm the guide knows nothing about stays
        var a = AlertGuideAnswers(p)
        a.remind = true
        a.remindByAlarm = false
        a.remindMinutes = 30
        a.apply(to: &p, questions: [.reminders])
        XCTAssertEqual(p.reminderMinutesBefore, 30)
        XCTAssertEqual(p.dhuhrAlarm, .plus10)

        a.remindByAlarm = true
        a.remindMinutes = 15
        a.apply(to: &p, questions: [.reminders])
        XCTAssertEqual(p.reminderMinutesBefore, 0)
        XCTAssertEqual(p.dhuhrAlarm, .plus10)
        XCTAssertEqual(p.asrAlarm, .startMinus15)
        XCTAssertEqual(p.maghribAlarm, .startMinus15)
        XCTAssertEqual(p.ishaAlarm, .startMinus15)
        XCTAssertNil(p.wakeUp)   // Subuh has its own question

        // Back to a notification: the before-alarms go, the other alarm stays.
        a.remindByAlarm = false
        a.apply(to: &p, questions: [.reminders])
        XCTAssertEqual(p.reminderMinutesBefore, 15)
        XCTAssertNil(p.asrAlarm)
        XCTAssertEqual(p.dhuhrAlarm, .plus10)
        // No reminder at all.
        a.remind = false
        a.apply(to: &p, questions: [.reminders])
        XCTAssertEqual(p.reminderMinutesBefore, 0)
    }

    func testAlarmBeforeAPrayerRingsEarlier() {
        let asr = Date(timeIntervalSince1970: 1_800_000_000)
        let maghrib = asr.addingTimeInterval(7200)
        XCTAssertEqual(PrayerAlarmTiming.startMinus60.date(start: asr, end: maghrib), asr.addingTimeInterval(-3600))
        XCTAssertEqual(PrayerAlarmTiming.startMinus5.date(start: asr, end: maghrib), asr.addingTimeInterval(-300))
        XCTAssertEqual(PrayerAlarmTiming.startMinus15.label, "15 min before")
        XCTAssertEqual(PrayerAlarmTiming.startMinus30.minutesBeforeStart, 30)
        XCTAssertNil(PrayerAlarmTiming.atStart.minutesBeforeStart)
        XCTAssertTrue(PrayerAlarmTiming.choices(for: .isha).contains(.startMinus60))
    }

    func testJumaatAndRamadan() {
        var p = Preferences()
        var a = AlertGuideAnswers(p)
        a.jumaat = true; a.jumaatByAlarm = true; a.jumaatMinutes = 90; a.jumaatSession = .second
        a.ramadan = true; a.sahur = .fajrMinus120; a.imsak = false; a.iftar = true
        a.apply(to: &p)
        XCTAssertEqual(p.jumuahReminderMinutes, 90)
        XCTAssertTrue(p.jumuahLeaveAlarm)
        XCTAssertEqual(p.jumuahSession, .second)
        XCTAssertEqual(p.sahurAlarm, .fajrMinus120)
        XCTAssertFalse(p.imsakAlert)
        XCTAssertTrue(p.berbukaAlert)
        a.jumaat = false; a.ramadan = false
        a.apply(to: &p)
        XCTAssertEqual(p.jumuahReminderMinutes, 0)
        XCTAssertFalse(p.jumuahLeaveAlarm)
        XCTAssertNil(p.sahurAlarm)
    }

    func testASkippedQuestionIsLeftAlone() {
        var p = Preferences()
        p.reminderMinutesBefore = 45
        var a = AlertGuideAnswers(p)
        a.remindMinutes = 5
        a.apply(to: &p, questions: [.azan])
        XCTAssertEqual(p.reminderMinutesBefore, 45)
    }

    func testResetLeavesOnlyTheAzan() {
        var p = Preferences()
        p.quietPrayers = [.fajr]
        p.reminderMinutesBefore = 15
        p.wakeUp = .sunriseMinus30
        p.tahajjudAlarm = .fajrMinus30
        p.sahurAlarm = .fajrMinus60
        p.asrAlarm = .startMinus15
        p.jumuahReminderMinutes = 60
        p.jumuahLeaveAlarm = true
        p.qiyamAlert = true
        p.azanVoice = "khalaf"
        p.alarmSound = .bells
        p.buzzOnly = true
        p.resetAlerts()
        XCTAssertFalse(p.anyAlarm)
        XCTAssertEqual(p.reminderMinutesBefore, 0)
        XCTAssertEqual(p.quietPrayers, [])
        XCTAssertTrue(p.allFiveNotify)
        XCTAssertFalse(p.qiyamAlert)
        XCTAssertTrue(p.imsakAlert)
        XCTAssertTrue(p.berbukaAlert)
        XCTAssertEqual(p.jumuahReminderMinutes, 0)
        // What the person chose about sound and quiet stays.
        XCTAssertEqual(p.azanVoice, "khalaf")
        XCTAssertEqual(p.alarmSound, .bells)
        XCTAssertTrue(p.buzzOnly)
    }

    func testMoveMySettingsCarriesTheAzanPrayerByPrayer() {
        var p = Preferences()
        p.quietPrayers = [.fajr, .dhuhr]
        p.tahajjudAlarm = .fajrMinus60
        p.asrAlarm = .startMinus30
        let moved = MovedSettings(p)
        XCTAssertEqual(moved.quietPrayers, [.fajr, .dhuhr])
        XCTAssertNil(moved.azanSound)
        let back = MovedSettings(code: moved.code)?.applied(to: Preferences())
        XCTAssertEqual(back?.quietPrayers, [.fajr, .dhuhr])
        XCTAssertEqual(back?.tahajjudAlarm, .fajrMinus60)
        XCTAssertEqual(back?.asrAlarm, .startMinus30)
        XCTAssertTrue(back?.azanPlays(.maghrib) ?? false)
        XCTAssertFalse(back?.azanPlays(.fajr) ?? true)
        // The azan switch itself travels, so an azan that was off for everyone stays off.
        var none = Preferences()
        none.azanSound = false
        XCTAssertEqual(MovedSettings(none).azanSound, false)
        XCTAssertEqual(MovedSettings(code: MovedSettings(none).code)?.applied(to: Preferences()).azanSound, false)
        // A fresh phone's code says nothing about it.
        XCTAssertNil(MovedSettings(Preferences()).quietPrayers)
    }

    func testSavedPhonesWithoutTheNewSettingsStillLoad() throws {
        let p = try JSONDecoder().decode(Preferences.self, from: Data(#"{"wakeUp":"fajrMinus30"}"#.utf8))
        XCTAssertNil(p.tahajjudAlarm)
        XCTAssertFalse(p.alertGuideDone)
        XCTAssertEqual(p.ramadanGuideYear, 0)
    }
}
