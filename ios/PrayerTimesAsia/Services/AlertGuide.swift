import Foundation

/// The guided alerts setup (docs: alerts-apple/alerts-guided-v6-mockup.html): six plain questions, each with
/// the usual choice ticked, that fill in the same saved settings the Alerts screen already uses.
/// Nothing new is a second source of truth: the answers start from what is saved, and
/// `apply` writes them back. Same rules to follow in the web and Android apps (slice 3).
struct AlertGuideAnswers: Equatable {
    /// The six questions, in order. Ramadan (6) is only asked in Ramadan.
    enum Question: Int, CaseIterable, Identifiable {
        case azan = 1, subuhAlarm, tahajjud, reminders, jumaat, ramadan
        var id: Int { rawValue }
    }

    // 1. Azan, prayer by prayer (Azan, Notification or Off for the five prayers)
    var chooseEach = false
    var azan: [Prayer: AlertChoice] = Dictionary(uniqueKeysWithValues: Prayer.obligatory.map { ($0, AlertChoice.azan) })
    // 2. Subuh alarm
    var subuhAlarm = false
    var subuhTiming: WakeUpTiming = .sunriseMinus30
    // 3. Tahajjud alarm
    var tahajjud = false
    var tahajjudTiming: TahajjudTiming = .fajrMinus30
    // 4. Remind me before each prayer
    var remind = true
    var remindByAlarm = false
    var remindMinutes = Preferences.defaultReminderMinutes
    // 5. Leave for Jumaat
    var jumaat = true
    var jumaatByAlarm = false
    var jumaatMinutes = 60
    var jumaatSession: JumuahSession = .first
    // 6. Ramadan
    var ramadan = true
    var sahur: SahurTiming = .fajrMinus90
    var imsak = true
    var iftar = true

    /// How long before a prayer the "remind me" choices go, for a notification and for an alarm.
    static let remindChoices = [5, 15, 30, 60]
    static let jumaatChoices = [30, 60, 90, 120, 180]
    /// The four Subuh alarm times shown first; the rest of the list is one tap away.
    static let subuhMain: [WakeUpTiming] = [.atFajr, .fajrPlus30, .sunriseMinus30, .sunriseMinus15]
    static let subuhMore: [WakeUpTiming] = WakeUpTiming.allCases.filter { $0 != .fajrMinus30 && !subuhMain.contains($0) }

    init() {}

    /// What the phone is set to now. A phone that never went through the guide starts on the usual choices
    /// where nothing is set yet (reminders, Jumaat, Ramadan), so tapping Continue gives a sensible setup.
    init(_ p: Preferences) {
        for prayer in Prayer.obligatory {
            azan[prayer] = !p.notifies(prayer) ? .off : (p.azanPlays(prayer) ? .azan : .notification)
        }
        chooseEach = azan.values.contains { $0 != .azan }
        if let w = p.wakeUp, w != .fajrMinus30 { subuhAlarm = true; subuhTiming = w }
        if let t = p.tahajjudAlarm { tahajjud = true; tahajjudTiming = t } else if p.wakeUp == .fajrMinus30 { tahajjud = true }
        let before = PrayerAlarmTiming.prayers.compactMap { p.alarm(for: $0) }.first { $0.isBeforeStart }
        if let before {
            remind = true; remindByAlarm = true; remindMinutes = before.minutesBeforeStart ?? 15
        } else if p.reminderMinutesBefore > 0 {
            remind = true; remindMinutes = p.reminderMinutesBefore
        } else {
            remind = !p.alertGuideDone
        }
        if p.jumuahReminderMinutes > 0 {
            jumaat = true; jumaatMinutes = p.jumuahReminderMinutes; jumaatByAlarm = p.jumuahLeaveAlarm
        } else {
            jumaat = !p.alertGuideDone
        }
        jumaatSession = p.jumuahSession
        if let s = p.sahurAlarm { sahur = s }
        ramadan = p.sahurAlarm != nil || p.imsakAlert || p.berbukaAlert || !p.alertGuideDone
        imsak = p.imsakAlert
        iftar = p.berbukaAlert
    }

    /// The minutes to show as choices: the usual ones plus this phone's own, if it is something else.
    func remindOptions() -> [Int] {
        Array(Set(Self.remindChoices + (remindByAlarm ? [] : [remindMinutes]))).sorted()
    }

    func jumaatOptions() -> [Int] {
        Array(Set(Self.jumaatChoices + [jumaatMinutes])).sorted()
    }

    /// The alarm time for "remind me by alarm" N minutes before; nil when it is not one of the four.
    static func alarmTiming(minutesBefore m: Int) -> PrayerAlarmTiming? {
        PrayerAlarmTiming.beforeStart.first { $0.minutesBeforeStart == m }
    }

    /// Writes the answers to the questions that were not skipped. Only the settings of those questions change;
    /// alarms the guide knows nothing about (Zohor 10 minutes after, say) are kept.
    func apply(to p: inout Preferences, questions: Set<Question> = Set(Question.allCases)) {
        if questions.contains(.azan) {
            for prayer in Prayer.obligatory { p.setAzanChoice(azan[prayer] ?? .azan, prayer) }
        }
        if questions.contains(.subuhAlarm) {
            // The old "30 min before Subuh for tahajjud" of the Subuh alarm moves to the Tahajjud alarm, so nothing is lost.
            if p.wakeUp == .fajrMinus30 && p.tahajjudAlarm == nil { p.tahajjudAlarm = .fajrMinus30 }
            p.wakeUp = subuhAlarm ? subuhTiming : nil
        }
        if questions.contains(.tahajjud) {
            if p.wakeUp == .fajrMinus30 { p.wakeUp = nil }
            p.tahajjudAlarm = tahajjud ? tahajjudTiming : nil
        }
        if questions.contains(.reminders) {
            for prayer in PrayerAlarmTiming.prayers where p.alarm(for: prayer)?.isBeforeStart == true { p.setAlarm(nil, for: prayer) }
            if remind && remindByAlarm, let timing = Self.alarmTiming(minutesBefore: remindMinutes) {
                p.reminderMinutesBefore = 0
                for prayer in PrayerAlarmTiming.prayers where p.alarm(for: prayer) == nil { p.setAlarm(timing, for: prayer) }
            } else {
                p.reminderMinutesBefore = remind ? remindMinutes : 0
            }
        }
        if questions.contains(.jumaat) {
            if jumaat {
                p.jumuahReminderMinutes = jumaatMinutes
                p.jumuahLeaveAlarm = jumaatByAlarm
                p.jumuahSession = jumaatSession
            } else {
                p.jumuahReminderMinutes = 0
                p.jumuahLeaveAlarm = false
            }
        }
        if questions.contains(.ramadan) {
            p.sahurAlarm = ramadan ? sahur : nil
            p.imsakAlert = ramadan && imsak
            p.berbukaAlert = ramadan && iftar
        }
        p.alertGuideDone = true
    }
}

extension Preferences {
    /// Azan, Notification or Off for one prayer's notification, leaving its alarms alone (the guide's first question).
    mutating func setAzanChoice(_ choice: AlertChoice, _ prayer: Prayer) {
        switch choice {
        case .off:
            setNotify(false, prayer)
        case .notification:
            setNotify(true, prayer)
            if azanSound { quietPrayers.insert(prayer) }
        case .azan, .alarm:
            setNotify(true, prayer)
            // The azan was off for the whole app: turning it on for one prayer must not switch it on for the others.
            if !azanSound { quietPrayers = Set(Prayer.allCases); azanSound = true }
            quietPrayers.remove(prayer)
        }
    }

    /// "Reset my configuration": the azan at the five prayers and nothing else. Reminders, alarms, the Jumaat
    /// reminder and the Ramadan alerts are cleared. The azan voice and length, the alarm sound, quiet hours,
    /// Buzz only, the home place and every other setting stay.
    mutating func resetAlerts() {
        notificationsEnabled = true
        notifyPrayers = Set(Prayer.obligatory)
        azanSound = true
        quietPrayers = []
        reminderMinutesBefore = 0
        awayReminder = false
        wakeUp = nil
        sahurAlarm = nil
        tahajjudAlarm = nil
        for prayer in PrayerAlarmTiming.prayers { setAlarm(nil, for: prayer) }
        jumuahReminderMinutes = 0
        jumuahLeaveAlarm = false
        // Back to the defaults: Imsak and Iftar on, Qiyam off (they only show in Ramadan).
        imsakAlert = true
        berbukaAlert = true
        qiyamAlert = false
    }
}
