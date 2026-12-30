import Foundation

struct Place: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var region: String?
    var countryCode: String?
    var countryName: String?
    var timeZoneID: String
    var coordinates: Coordinates
    /// Regency / city level (Apple's subAdministrativeArea), e.g. "Kota Bandung".
    /// Used to find the Kemenag timetable in Indonesia.
    var district: String? = nil

    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }
    var profile: CountryProfile { AsiaRegions.profile(for: countryCode) ?? AsiaRegions.fallback }
    var isInAsia: Bool { AsiaRegions.profile(for: countryCode) != nil }

    var subtitle: String {
        [region, countryName].compactMap { $0 }.filter { $0 != name }.joined(separator: ", ")
    }

    /// Same spot for our purposes (prayer times differ by < 1 min within ~15 km).
    func isNear(_ other: Place) -> Bool {
        Geo.distanceKm(coordinates, other.coordinates) < 2
    }
}

struct TripStop: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var countryCode: String
    var countryName: String
    var placeName: String
    var arrived: Date
}

/// When the Subuh wake-up alarm rings, relative to Subuh or Syuruk.
/// Declared in the order of the night, so the list reads earliest first.
/// A traveller's way of joining prayers (jamak). Early is takdim, later is takhir.
enum JoinChoice: String, Codable, CaseIterable, Identifiable, Sendable {
    case none, early, later
    var id: String { rawValue }
}

enum WakeUpTiming: String, Codable, CaseIterable, Identifiable, Sendable {
    case fajrMinus30
    case atFajr, fajrPlus5, fajrPlus10, fajrPlus15, fajrPlus30
    case sunriseMinus60, sunriseMinus45, sunriseMinus30, sunriseMinus15

    var id: String { rawValue }

    /// The heading each choice sits under in the list.
    enum Part: CaseIterable { case beforeFajr, fromFajr, beforeSunrise }
    var group: Part {
        switch self {
        case .fajrMinus30: .beforeFajr
        case .atFajr, .fajrPlus5, .fajrPlus10, .fajrPlus15, .fajrPlus30: .fromFajr
        case .sunriseMinus60, .sunriseMinus45, .sunriseMinus30, .sunriseMinus15: .beforeSunrise
        }
    }

    /// Minutes from Subuh (or before Syuruk for the Syuruk group).
    private var minutes: Int {
        switch self {
        case .fajrMinus30: -30
        case .atFajr: 0
        case .fajrPlus5: 5
        case .fajrPlus10: 10
        case .fajrPlus15: 15
        case .fajrPlus30: 30
        case .sunriseMinus60: 60
        case .sunriseMinus45: 45
        case .sunriseMinus30: 30
        case .sunriseMinus15: 15
        }
    }

    func label(_ naming: NamingStyle) -> String {
        let fajr = Prayer.fajr.name(naming), sunrise = Prayer.sunrise.name(naming)
        switch self {
        case .fajrMinus30: return W("alerts.wakeTahajjud", ["fajr": fajr])
        case .atFajr: return W("alerts.wakeAtFajr", ["fajr": fajr])
        case .sunriseMinus60: return W("alerts.wakeHourBefore", ["sunrise": sunrise])
        default:
            return group == .beforeSunrise ? W("alerts.wakeBeforeSunrise", ["n": minutes, "sunrise": sunrise]) : W("alerts.wakeAfterFajr", ["n": minutes, "fajr": fajr])
        }
    }

    func date(in day: PrayerDay) -> Date {
        if group == .beforeSunrise {
            // Where Subuh to Syuruk is short, never ring before Subuh has begun.
            return max(day.time(.fajr), day.time(.sunrise).addingTimeInterval(Double(-minutes) * 60))
        }
        return day.time(.fajr).addingTimeInterval(Double(minutes) * 60)
    }
}

/// The second, earlier alarm for sahur (or a longer qiyam), before Subuh.
enum SahurTiming: String, Codable, CaseIterable, Identifiable, Sendable {
    case fajrMinus60, fajrMinus90, fajrMinus120

    var id: String { rawValue }
    var minutes: Int {
        switch self {
        case .fajrMinus60: 60
        case .fajrMinus90: 90
        case .fajrMinus120: 120
        }
    }

    func label(_ naming: NamingStyle) -> String {
        let fajr = Prayer.fajr.name(naming)
        switch self {
        case .fajrMinus60: return W("alerts.wakeHourBefore", ["sunrise": fajr])
        case .fajrMinus90: return W("alerts.sahur90", ["fajr": fajr])
        case .fajrMinus120: return W("alerts.sahur120", ["fajr": fajr])
        }
    }

    func date(in day: PrayerDay) -> Date { day.time(.fajr).addingTimeInterval(Double(-minutes) * 60) }
}

/// The Tahajjud alarm: a second alarm before Subuh, kept apart from the Subuh alarm so someone can have both
/// (the guided setup, question 3). The older "30 min before Subuh for tahajjud" choice of the Subuh alarm still works.
enum TahajjudTiming: String, Codable, CaseIterable, Identifiable, Sendable {
    case fajrMinus30, fajrMinus60

    var id: String { rawValue }
    var minutes: Int { self == .fajrMinus30 ? 30 : 60 }

    func label(_ naming: NamingStyle) -> String {
        let fajr = Prayer.fajr.name(naming)
        return self == .fajrMinus30 ? W("alerts.wakeTahajjud", ["fajr": fajr]) : W("alerts.tahajjud60", ["fajr": fajr])
    }

    func date(in day: PrayerDay) -> Date { day.time(.fajr).addingTimeInterval(Double(-minutes) * 60) }
}

/// Alarms for the other four prayers (Subuh has `WakeUpTiming`): for heavy
/// sleepers, a nap before Asar, or someone who keeps putting a prayer off.
enum PrayerAlarmTiming: String, Codable, CaseIterable, Identifiable, Sendable {
    /// A reminder alarm before the prayer begins (the guide's "remind me by alarm"), then at the start and after it.
    case startMinus60, startMinus30, startMinus15, startMinus5
    case atStart, plus5, plus10, plus15, plus30, endMinus30

    var id: String { rawValue }
    static let prayers: [Prayer] = [.dhuhr, .asr, .maghrib, .isha]

    /// The four "before it begins" choices.
    static let beforeStart: [PrayerAlarmTiming] = [.startMinus60, .startMinus30, .startMinus15, .startMinus5]
    var isBeforeStart: Bool { PrayerAlarmTiming.beforeStart.contains(self) }
    /// Minutes before the prayer begins, for the four "before" choices.
    var minutesBeforeStart: Int? { isBeforeStart ? -minutes : nil }

    /// The choices for one prayer. Isyak is open until Subuh, so it has no "before it ends".
    static func choices(for prayer: Prayer) -> [PrayerAlarmTiming] {
        prayer == .isha ? allCases.filter { $0 != .endMinus30 } : allCases
    }

    private var minutes: Int {
        switch self {
        case .atStart, .endMinus30: 0
        case .startMinus60: -60
        case .startMinus30: -30
        case .startMinus15: -15
        case .startMinus5: -5
        case .plus5: 5
        case .plus10: 10
        case .plus15: 15
        case .plus30: 30
        }
    }

    /// Short, as it sits in the row beside the prayer's name.
    var label: String {
        switch self {
        case .atStart: W("alerts.onTime")
        case .endMinus30: W("alerts.beforeEnds")
        case .startMinus60, .startMinus30, .startMinus15, .startMinus5: W("common.minBefore", ["n": -minutes])
        default: W("alerts.minAfter", ["n": minutes])
        }
    }

    /// When it rings, given the prayer's start and its end (the next prayer).
    func date(start: Date, end: Date) -> Date {
        // A short window (Maghrib far north): never before the prayer has begun.
        if self == .endMinus30 { return max(start, end.addingTimeInterval(-30 * 60)) }
        return start.addingTimeInterval(Double(minutes) * 60)
    }

    /// The prayer's end in this day: the next prayer (Isyak's own start; it has no "before it ends").
    static func end(of prayer: Prayer, in day: PrayerDay) -> Date {
        switch prayer {
        case .dhuhr: day.time(.asr)
        case .asr: day.time(.maghrib)
        default: day.time(.isha)
        }
    }
}

/// The sound every alarm plays. Classic is the phone's own alarm sound; the
/// others are our own tones in Resources/ (tools/make_alarm_sounds.py).
/// "phone" is a ringtone picked on Android; elsewhere it plays Classic.
enum AlarmSound: String, Codable, CaseIterable, Identifiable, Sendable {
    case classic, chime, bells, beeps, phone

    var id: String { rawValue }
    static let choices: [AlarmSound] = [.classic, .chime, .bells, .beeps]

    var label: String {
        switch self {
        case .classic: W("alerts.soundClassic")
        case .chime: W("alerts.soundChime")
        case .bells: W("alerts.soundBells")
        case .beeps: W("alerts.soundBeeps")
        case .phone: W("alerts.soundPhone")
        }
    }

    /// The file in the app, nil for the phone's own alarm sound.
    var fileName: String? {
        switch self {
        case .classic, .phone: nil
        default: "alarm-\(rawValue).caf"
        }
    }
}

/// Which mornings the sahur alarm rings: the days people usually fast.
enum SahurDay: String, Codable, CaseIterable, Identifiable, Sendable {
    case ramadan, monThu, whiteDays, everyDay

    var id: String { rawValue }
    var label: String {
        switch self {
        case .ramadan: W("alerts.dayRamadan")
        case .monThu: W("alerts.dayMonThu")
        case .whiteDays: W("alerts.dayWhite")
        case .everyDay: W("alerts.dayEvery")
        }
    }

    /// Does the sahur alarm ring before Subuh on this day?
    static func rings(on day: PrayerDay, _ days: Set<SahurDay>, timeZone: TimeZone, hijriAdjustment: Int) -> Bool {
        if days.contains(.everyDay) { return true }
        if days.contains(.monThu) {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(identifier: "UTC")!
            if let date = cal.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) {
                let weekday = cal.component(.weekday, from: date)  // 1 = Sunday
                if weekday == 2 || weekday == 5 { return true }
            }
        }
        if days.contains(.ramadan) || days.contains(.whiteDays) {
            let h = Hijri.date(day.time(.dhuhr), timeZone: timeZone, adjustment: hijriAdjustment)
            if days.contains(.ramadan) && h.month == 9 { return true }
            // Not on 13 Zulhijjah, a day of Tashreeq when fasting is not allowed.
            if days.contains(.whiteDays) && (13...15).contains(h.day) && !(h.month == 12 && h.day == 13) { return true }
        }
        return false
    }
}

/// Light, dark, or follow the phone.
enum Appearance: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: W("appearance.system")
        case .light: W("appearance.light")
        case .dark: W("appearance.dark")
        }
    }
}

/// Everything the user chooses, persisted as one JSON blob. `nil` overrides
/// mean "automatic for the country I'm in" - the travel-mode behaviour.
struct Preferences: Codable, Equatable, Sendable {
    var hasOnboarded = false
    var useGPS = true
    var manualPlace: Place?
    var savedPlaces: [Place] = []
    var home: Place?
    /// The user said this is home (or picked it). Until then home is only the
    /// app's guess from where the phone first was, and Journey asks about it.
    var homeConfirmed = false

    var methodOverrideID: String?
    var asrOverride: AsrSchool?
    var namingOverride: NamingStyle?
    /// The language of the app's words. nil = Automatic, the phone's language (English unless Malay or Indonesian).
    var appLanguageOverride: AppLanguageChoice?
    /// A new install follows the phone's own clock setting; after that it is the user's choice.
    var use24Hour = Preferences.phoneUses24Hour
    var hijriAdjustment = 0
    /// "Match my masjid": minutes by prayer name, only used where times are calculated on the phone (Nudge.swift).
    var prayerNudge: [String: Int] = [:]

    // New installs are told when each prayer begins; alerts only go out once the phone allows them.
    var notificationsEnabled = true
    var notifyPrayers: Set<Prayer> = Set(Prayer.obligatory)
    /// Minutes before each chosen prayer for the "Reminder before prayer"
    /// heads-up; 0 = off. Separate from the alert at the prayer time itself.
    var reminderMinutesBefore = 0
    /// Early reminder when the phone is away from the confirmed home (Core/AwayReminder.swift). On by default, 1 hour, Fajr off.
    var awayReminder = true
    var awayMinutes: [String: Int] = AwayReminder.defaultMinutes
    /// "Before time ends": minutes before each prayer's time ends for one quiet reminder; 0 = off (Core/EndReminder.swift).
    var endMinutes: [String: Int] = EndReminder.off
    static let defaultReminderMinutes = 15
    static let reminderChoices = [5, 10, 15, 20, 30, 45, 60]
    /// Prayer time alerts play the azan (a Subuh azan at Subuh) instead of the
    /// phone's alert sound, when the app has the recordings (see Azan.swift).
    var azanSound = true
    /// Prayers whose notification stays quiet (a Notification, not the Azan) while the
    /// azan is on for the others. Empty = the azan plays for every notified prayer, as before.
    var quietPrayers: Set<Prayer> = []
    /// Full azan instead of the short call (opening takbir only). Fajr always uses the short call.
    var azanFull = false
    /// Which azan voice plays (Azan.swift). Defaults to Al-Aqsa.
    var azanVoice = "aqsa"
    /// Set once the one-time move from Asim to Al-Aqsa (30 Nov 2026) has been done.
    var azanAqsaDefault = true

    var musafirThresholdKm: Double = 81
    /// Pinned JAKIM zone; nil = nearest to where you are.
    var jakimZoneOverride: String?

    // Travel-mode memory
    var lastCountryCode: String?
    var arrivedAt: Date?
    /// Where the current stay began, so a trip of the travel distance from here (Makkah to Taif) starts a new stay count. Home never changes.
    var stayFrom: Coordinates?
    var arrivalBannerDismissed = true
    /// The big "Musafir" line was closed for this trip; the luggage button stays with the other buttons. Reset on each new arrival.
    var musafirChipDismissed = false
    /// "I will stay longer than the travel days here": ends the concession for this trip. Reset on each new arrival.
    var stayLonger = false
    /// Was a traveller last time we checked, so coming home can say Welcome home once.
    var wasTraveller = false
    /// How a traveller joins Zohor with Asar and Maghrib with Isyak. Fewer alerts when early or later is chosen.
    var joinChoice: JoinChoice = .none
    /// Long summer days notes closed, one per place and summer (Core/LongDays.swift). Stays on this phone.
    var longDaysClosed: [String] = []
    /// "Your times follow another country" notes closed, one per method and country ("jakim>SG"). Stays on this phone.
    var sourceAwayClosed: [String] = []
    var trip: [TripStop] = []

    /// The Lock Screen prayer card (a Live Activity), from an hour before each prayer until it ends. On by default.
    var liveActivityEnabled = true

    /// Masjidil Haram and Masjid Nabawi only. Both on by default. Turn off in Settings, Prayer times.
    var haramFirstCallAlert = true
    var haramSoonAlert = true
    /// The Haram card itself (Prayer screen and Lock Screen). On by default.
    var haramCard = true

    /// "Follow me when I travel": iOS wakes the app quietly when the phone moves to a new
    /// area, so widgets, alarms and the city follow even when the app is closed. Needs
    /// "Always" location. Off until the person taps Turn on in the one-time question (travelAsked). The place stays on the phone.
    var followTravel = false
    /// The one-time question "Follow me when I travel?" was shown (Turn on or Not now). Never asked twice.
    var travelAsked = false

    // Prayer tracker (opt-in)
    var trackerEnabled = true
    /// "yyyy-MM-dd" (local date) → prayers marked as prayed.
    var prayedLog: [String: Set<Prayer>] = [:]
    /// Days excused (haid, illness, ...): they keep the streak alive.
    var excusedDays: Set<String> = []
    /// "yyyy-MM-dd" the tracker was paused (haid, nifas, illness); every day from
    /// then until the pause ends counts as excused. nil = not paused.
    var trackerPausedSince: String?
    /// Days and prayers that were made up (qada) rather than prayed on time. Always a subset of `prayedLog`.
    var madeUpLog: [String: Set<Prayer>] = [:]
    /// Sunnah rawatib ticked, by day (Core/Sunnah.swift). Kept apart from `prayedLog` so the streak, Log my
    /// prayers and the Ramadan count only ever see the five prayers. A missed sunnah is never recorded.
    var sunnahLog: [String: Set<Sunnah.ID>] = [:]
    /// The quiet sunnah line under each prayer when Show more is open.
    var showSunnah = true
    /// The small next-prayer line at the top of the other tabs (Qibla, Falak, Masjid, Settings).
    var showNowPill = true
    /// The one-time tip under that line ("Tap to go back to Prayer. Touch and hold to hide.") was shown.
    var nowLineTipSeen = false
    /// The one-time tip near the prayer list ("Prayed Zohor? Tap it to tick it off.") was closed, or a prayer was ticked.
    var tickTipSeen = false
    /// Threads already woven from days older than the history kept, so a rug never unweaves (Core/Rugs.swift).
    /// Half threads come from sunnah ticks.
    var rugArchived = 0.0
    /// Ramadan rug picked to earn, by Hijri year ("1448" gives a rug id).
    var ramadanPicks: [String: String] = [:]
    /// Ramadan rugs earned, by Hijri year.
    var ramadanEarned: [String: String] = [:]
    /// Fair calendar: the day the count starts ("yyyy-MM-dd"), the first use of the tracker. Nothing before it can be ticked.
    var trackerStart: String?
    /// The latest day the phone clock has shown the tracker, so setting the clock back cannot reopen closed days.
    var trackerLastSeen: String?
    /// From this day on a day weaves at most 5 threads in total. Earlier days keep what they wove.
    var fairFrom: String?
    /// Earlier prayers made up on a day with "Made up today", by day. Never shown as missed.
    var madeUpToday: [String: Int] = [:]
    /// Rugs picked to weave, in order, by id. Empty until the person first chooses; then the choices come first.
    var rugChosen: [String] = []
    /// "Share your rug" cards: the moments seen so far (Core/ShareNudge.swift). Stays on this phone.
    var shareNudges: [String: ShareNudge] = [:]
    /// The first run has set every earlier finished rug aside, so an old rug is never offered.
    var shareBaselined = false
    /// When the last card was shown (seconds since 1970), for the gap between cards.
    var shareLastPromptAt: TimeInterval = 0
    /// "Share suggestions" in Settings. Off stops the card, the Share my rug button stays.
    var shareSuggestions = true
    /// "Not for me? Hide rest days": hides every haid and nifas rest day control. Off by default, never asked.
    var restDaysHidden = false
    /// Fasts the person owes from before the app, added by hand (for example three years of nursing). Only on this phone.
    var fastOwed: [FastOwed] = []
    /// Fasts made up with "I made up a fast today". Made up days marked in the Ramadan record count too.
    var fastMadeUp = 0
    /// While resting, prayer alerts and nudges pause (alarms the person set still ring). On by default.
    var restQuiet = true
    /// Why the person is resting: "haid" or "nifas". Only decides how long alerts may stay quiet if rest days are forgotten.
    var restReason = "haid"
    /// The day rest days ended, so a "Welcome back" card shows once on the Prayer screen. Cleared when dismissed.
    var restEndedAt: String?
    /// The headline and question used on the last share, so the next one differs ("2-3").
    var shareLastPair: String?
    /// The share card on the Prayer screen right now, so it stays until the person answers it.
    var shareActiveID: String?

    /// Subuh wake-up alarm; nil = off.
    var wakeUp: WakeUpTiming?
    /// The earlier sahur alarm; nil = off. Rings only on `sahurDays`.
    var sahurAlarm: SahurTiming?
    var sahurDays: Set<SahurDay> = [.ramadan, .monThu]
    /// The Tahajjud alarm before Subuh; nil = off. Separate from the Subuh alarm.
    var tahajjudAlarm: TahajjudTiming?
    /// The guided setup was finished or skipped; the Alerts screen then stops offering it at the top.
    var alertGuideDone = false
    /// The Hijri year whose Ramadan card ("Ramadan is here, add reminders?") was answered or closed. 0 = never.
    var ramadanGuideYear = 0
    /// Alarms for the other prayers; nil = off.
    var dhuhrAlarm: PrayerAlarmTiming?
    var asrAlarm: PrayerAlarmTiming?
    var maghribAlarm: PrayerAlarmTiming?
    var ishaAlarm: PrayerAlarmTiming?
    /// The sound every alarm plays.
    var alarmSound: AlarmSound = .classic

    /// The alarm for one of the other four prayers.
    func alarm(for prayer: Prayer) -> PrayerAlarmTiming? {
        switch prayer {
        case .dhuhr: dhuhrAlarm
        case .asr: asrAlarm
        case .maghrib: maghribAlarm
        case .isha: ishaAlarm
        default: nil
        }
    }

    mutating func setAlarm(_ timing: PrayerAlarmTiming?, for prayer: Prayer) {
        switch prayer {
        case .dhuhr: dhuhrAlarm = timing
        case .asr: asrAlarm = timing
        case .maghrib: maghribAlarm = timing
        case .isha: ishaAlarm = timing == .endMinus30 ? nil : timing
        default: break
        }
    }

    /// Is any alarm on: Subuh, sahur or one of the other prayers?
    var anyAlarm: Bool {
        wakeUp != nil || sahurAlarm != nil || tahajjudAlarm != nil || PrayerAlarmTiming.prayers.contains { alarm(for: $0) != nil }
            || (jumuahLeaveAlarm && jumuahReminderMinutes > 0)
    }

    /// An alarm at the very start of this prayer rings instead of its alert.
    func alarmAtStart(_ prayer: Prayer) -> Bool {
        prayer == .fajr ? wakeUp == .atFajr : alarm(for: prayer) == .atStart
    }

    /// Whose Ramadan/Eid dates you follow; nil = the authority of your home country.
    var communityAuthority: String?

    var appearance: Appearance = .system
    /// The Prayer screen style the user picked; nil until they pick one, so
    /// everyone starts on Centre Dial.
    var stylePick: TodayStyle?
    var todayStyle: TodayStyle {
        get { (stylePick ?? .centre).look }
        set { stylePick = newValue }
    }
    /// The small community card under Show more (docs/community-cards.md).
    var showOffers = true
    /// Travel concessions (jamak, qasar) and the Journey screen. Off until the
    /// user turns it on - offered when they land in another country.
    var musafirEnabled = false
    /// Under each prayer, the word used where you are, when it differs from yours.
    var showLocalNames = true
    /// The "Turn on prayer alerts" bar on the Prayer screen was closed.
    var alertsPromptDismissed = false
    /// The masjid whose iqamah times show on the Prayer screen, from its screen's QR code.
    var myMasjid: MasjidLink?
    /// Anonymous usage counts (city and country, never coordinates). See UsageCounter.
    var shareUsage = true

    // Ramadan and Syawal
    /// For testers: pretend today is a day in Ramadan or Syawal. Never moved to another phone.
    var seasonPreview: SeasonPreview = .off
    /// "Imsak in 10 minutes" in Ramadan.
    var imsakAlert = true
    /// "Time to berbuka" at Maghrib in Ramadan.
    var berbukaAlert = true
    /// The last ten nights: a gentle alert at the last third of the night.
    var qiyamAlert = false
    /// A juz a day to finish the Quran in the month.
    var khatamPlan = false
    /// "yyyy-MM-dd" → how that day's fast went.
    var fastLog: [String: FastMark] = [:]
    /// Days Tarawih was prayed.
    var tarawihLog: Set<String> = []
    /// How many rakaat of Tarawih the user prays (8 or 20), for the counter; nil until they choose.
    var tarawihRakaat: Int?
    /// Days the day's juz was read.
    var quranLog: Set<String> = []
    /// Hijri years zakat fitrah was paid.
    var zakatPaid: Set<Int> = []
    /// Tracker users: one nudge before a prayer's time runs out, if it isn't ticked.
    var windowNudge = true
    /// Alerts only buzz between these minutes past midnight; Subuh keeps its sound.
    var quietHours = false
    var quietFrom = 23 * 60
    var quietTo = 6 * 60
    /// Every alert buzzes only, never a sound.
    var buzzOnly = false
    /// Prayer notifications may break through Focus and Do Not Disturb (Time Sensitive). On by default; needs the capability in the build.
    var breakThroughFocus = true
    /// Bigger text everywhere, for older eyes.
    var largeText = false
    /// The moving opening screen. Off goes straight to the app; it still shows the first time.
    var showOpening = true
    /// Small quiet touches (a line when the qibla is found, a warm word when the Fajr alert is set). Off means none.
    var littleSurprises = true
    /// The quick guide (swipe cards) was seen or skipped. Settings > Help opens it again.
    var guideShown = false
    /// The little "Take the quick tour" tip on the Prayer screen: shown on up to 3 separate days, then never again
    /// (taking the tour stops it at once). Day is the last day it was counted, as yyyy-MM-dd; closed is the day it was closed.
    var tourTipDays = 0
    var tourTipDay = ""
    var tourTipClosedDay = ""
    /// Fridays: a reminder this many minutes before Jumaat (0 = off).
    var jumuahReminderMinutes = 0
    static let jumuahReminderChoices = JumuahLeave.choices
    /// Singapore only: leave for the first Jumaat (at Zohor) or the second one some masjids hold from 2 PM.
    var jumuahSession: JumuahSession = .first
    /// The leave reminder rings like the prayer alarms (through Silent mode and Focus) instead of a quiet notification.
    var jumuahLeaveAlarm = false
    /// Short hadith and ayat on some screens (Core/HadithContent.swift).
    var showHadith = true
    /// One hadith line under prayer alerts and the Subuh alarm.
    var hadithInAlerts = true
    /// Fun lines under prayer alerts (English only): Surprise me, Plain classic or one favourite theme (Core/FunLines.swift).
    var funReminders: FunMode = .surprise
    /// How should we remind you (30 Dec 2026). Mix on: one of the ticked picks each day. Off: just the first pick.
    /// Picks are voices and styles (Core/FunLines.swift). Settings saved before this carry over from funReminders.
    var reminderMixOn = true
    var reminderPicks: [String] = FunLines.styles
    /// Pet names go first in voice lines (never styles). Up to 3, saved with the other settings (so they sync to the person's own iCloud where that is on, and are never sent to us).
    var petNamesOn = false
    var petNames: [String] = []
    var reminderMix: ReminderMix {
        ReminderMix(mixOn: reminderMixOn, picks: reminderPicks, petOn: petNamesOn, pets: petNames)
    }
    /// Hadith closed with their ✕, by id. Turning Show hadith back on brings them all back.
    var hiddenHadith: [String] = []
    /// Separate days the app was opened, for the one gentle review line and Apple's star box.
    var openDayCount = 0
    /// "yyyy-MM-dd" of the last counted open.
    var lastOpenDay = ""
    /// The one gentle review line was closed or used; it never comes back.
    var noteCardDone = false
    /// When a public review link was last tapped (seconds since 1970), 0 = never.
    var reviewTappedAt: Double = 0
    /// The review words written once in Rate and review, kept to paste in each place.
    var reviewDraft = ""
    /// When Apple's own star box was last asked for (seconds since 1970), 0 = never.
    var starBoxAskedAt: Double = 0
    /// Journey to the Kaaba, newest first; at most one under way. Kept on this phone only.
    var kaabaJourneys: [Kaaba.Journey] = []

    private static let key = "preferences.v1"

    init() {}

    /// True when this phone shows times as 13:00 rather than 1:00 PM.
    static var phoneUses24Hour: Bool {
        (DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "").contains("H")
    }

    /// Field-by-field with defaults, so adding a preference in an update never
    /// throws away the ones a user already set.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Preferences()
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        hasOnboarded = v(.hasOnboarded, d.hasOnboarded)
        useGPS = v(.useGPS, d.useGPS)
        manualPlace = v(.manualPlace, d.manualPlace)
        savedPlaces = v(.savedPlaces, d.savedPlaces)
        home = v(.home, d.home)
        homeConfirmed = v(.homeConfirmed, d.homeConfirmed)
        methodOverrideID = v(.methodOverrideID, d.methodOverrideID)
        asrOverride = v(.asrOverride, d.asrOverride)
        namingOverride = v(.namingOverride, d.namingOverride)
        appLanguageOverride = v(.appLanguageOverride, d.appLanguageOverride)
        use24Hour = v(.use24Hour, d.use24Hour)
        hijriAdjustment = v(.hijriAdjustment, d.hijriAdjustment)
        prayerNudge = Nudge.clean(v(.prayerNudge, d.prayerNudge))
        // Saved settings without this choice come from before it defaulted to on: keep them Off.
        notificationsEnabled = v(.notificationsEnabled, false)
        notifyPrayers = v(.notifyPrayers, d.notifyPrayers)
        reminderMinutesBefore = v(.reminderMinutesBefore, d.reminderMinutesBefore)
        awayReminder = v(.awayReminder, d.awayReminder)
        awayMinutes = AwayReminder.clean(v(.awayMinutes, d.awayMinutes))
        endMinutes = EndReminder.clean(v(.endMinutes, d.endMinutes))
        azanSound = v(.azanSound, d.azanSound)
        quietPrayers = v(.quietPrayers, d.quietPrayers)
        azanFull = v(.azanFull, d.azanFull)
        azanVoice = v(.azanVoice, d.azanVoice)
        // One time: still on Asim and never moved yet goes to Al-Aqsa. A pick made later sticks.
        if let moved = try? c.decodeIfPresent(Bool.self, forKey: .azanAqsaDefault), moved {} else if azanVoice == "asim" { azanVoice = "aqsa" }
        musafirThresholdKm = v(.musafirThresholdKm, d.musafirThresholdKm)
        jakimZoneOverride = v(.jakimZoneOverride, d.jakimZoneOverride)
        lastCountryCode = v(.lastCountryCode, d.lastCountryCode)
        arrivedAt = v(.arrivedAt, d.arrivedAt)
        stayFrom = v(.stayFrom, d.stayFrom)
        arrivalBannerDismissed = v(.arrivalBannerDismissed, d.arrivalBannerDismissed)
        musafirChipDismissed = v(.musafirChipDismissed, d.musafirChipDismissed)
        stayLonger = v(.stayLonger, d.stayLonger)
        joinChoice = v(.joinChoice, d.joinChoice)
        wasTraveller = v(.wasTraveller, d.wasTraveller)
        longDaysClosed = v(.longDaysClosed, d.longDaysClosed)
        sourceAwayClosed = v(.sourceAwayClosed, d.sourceAwayClosed)
        trip = v(.trip, d.trip)
        liveActivityEnabled = v(.liveActivityEnabled, d.liveActivityEnabled)
        haramFirstCallAlert = v(.haramFirstCallAlert, d.haramFirstCallAlert)
        haramSoonAlert = v(.haramSoonAlert, d.haramSoonAlert)
        haramCard = v(.haramCard, d.haramCard)
        followTravel = v(.followTravel, d.followTravel)
        travelAsked = v(.travelAsked, d.travelAsked)
        trackerEnabled = v(.trackerEnabled, d.trackerEnabled)
        prayedLog = v(.prayedLog, d.prayedLog)
        excusedDays = v(.excusedDays, d.excusedDays)
        trackerPausedSince = v(.trackerPausedSince, d.trackerPausedSince)
        madeUpLog = v(.madeUpLog, d.madeUpLog)
        sunnahLog = v(.sunnahLog, d.sunnahLog)
        showSunnah = v(.showSunnah, d.showSunnah)
        showNowPill = v(.showNowPill, d.showNowPill)
        nowLineTipSeen = v(.nowLineTipSeen, d.nowLineTipSeen)
        tickTipSeen = v(.tickTipSeen, d.tickTipSeen)
        rugArchived = v(.rugArchived, d.rugArchived)
        ramadanPicks = v(.ramadanPicks, d.ramadanPicks)
        ramadanEarned = v(.ramadanEarned, d.ramadanEarned)
        trackerStart = v(.trackerStart, d.trackerStart)
        trackerLastSeen = v(.trackerLastSeen, d.trackerLastSeen)
        fairFrom = v(.fairFrom, d.fairFrom)
        madeUpToday = v(.madeUpToday, d.madeUpToday)
        rugChosen = v(.rugChosen, d.rugChosen)
        shareNudges = v(.shareNudges, d.shareNudges)
        shareBaselined = v(.shareBaselined, d.shareBaselined)
        shareLastPromptAt = v(.shareLastPromptAt, d.shareLastPromptAt)
        shareSuggestions = v(.shareSuggestions, d.shareSuggestions)
        restDaysHidden = v(.restDaysHidden, d.restDaysHidden)
        fastOwed = v(.fastOwed, d.fastOwed)
        fastMadeUp = v(.fastMadeUp, d.fastMadeUp)
        restQuiet = v(.restQuiet, d.restQuiet)
        restReason = v(.restReason, d.restReason)
        restEndedAt = v(.restEndedAt, d.restEndedAt)
        shareLastPair = v(.shareLastPair, d.shareLastPair)
        shareActiveID = v(.shareActiveID, d.shareActiveID)
        wakeUp = v(.wakeUp, d.wakeUp)
        sahurAlarm = v(.sahurAlarm, d.sahurAlarm)
        tahajjudAlarm = v(.tahajjudAlarm, d.tahajjudAlarm)
        alertGuideDone = v(.alertGuideDone, d.alertGuideDone)
        ramadanGuideYear = v(.ramadanGuideYear, d.ramadanGuideYear)
        sahurDays = v(.sahurDays, d.sahurDays)
        dhuhrAlarm = v(.dhuhrAlarm, d.dhuhrAlarm)
        asrAlarm = v(.asrAlarm, d.asrAlarm)
        maghribAlarm = v(.maghribAlarm, d.maghribAlarm)
        ishaAlarm = v(.ishaAlarm, d.ishaAlarm)
        if ishaAlarm == .endMinus30 { ishaAlarm = nil }
        alarmSound = v(.alarmSound, d.alarmSound)
        communityAuthority = v(.communityAuthority, d.communityAuthority)
        appearance = v(.appearance, d.appearance)
        stylePick = v(.stylePick, d.stylePick)
        showOffers = v(.showOffers, d.showOffers)
        musafirEnabled = v(.musafirEnabled, d.musafirEnabled)
        showLocalNames = v(.showLocalNames, d.showLocalNames)
        alertsPromptDismissed = v(.alertsPromptDismissed, d.alertsPromptDismissed)
        myMasjid = v(.myMasjid, d.myMasjid)
        shareUsage = v(.shareUsage, d.shareUsage)
        seasonPreview = v(.seasonPreview, d.seasonPreview)
        imsakAlert = v(.imsakAlert, d.imsakAlert)
        berbukaAlert = v(.berbukaAlert, d.berbukaAlert)
        qiyamAlert = v(.qiyamAlert, d.qiyamAlert)
        khatamPlan = v(.khatamPlan, d.khatamPlan)
        fastLog = v(.fastLog, d.fastLog)
        tarawihLog = v(.tarawihLog, d.tarawihLog)
        tarawihRakaat = v(.tarawihRakaat, d.tarawihRakaat)
        if let n = tarawihRakaat, !Tarawih.choices.contains(n) { tarawihRakaat = nil }
        quranLog = v(.quranLog, d.quranLog)
        zakatPaid = v(.zakatPaid, d.zakatPaid)
        windowNudge = v(.windowNudge, d.windowNudge)
        quietHours = v(.quietHours, d.quietHours)
        quietFrom = v(.quietFrom, d.quietFrom)
        quietTo = v(.quietTo, d.quietTo)
        if !(0..<1440).contains(quietFrom) { quietFrom = d.quietFrom }
        if !(0..<1440).contains(quietTo) { quietTo = d.quietTo }
        buzzOnly = v(.buzzOnly, d.buzzOnly)
        breakThroughFocus = v(.breakThroughFocus, d.breakThroughFocus)
        largeText = v(.largeText, d.largeText)
        showOpening = v(.showOpening, d.showOpening)
        littleSurprises = v(.littleSurprises, d.littleSurprises)
        // Everyone sees the quick guide once, testers who were set up before it came too
        // (new key, so the old "guideSeen" that skipped them is left behind).
        guideShown = v(.guideShown, false)
        tourTipDays = v(.tourTipDays, d.tourTipDays)
        tourTipDay = v(.tourTipDay, d.tourTipDay)
        tourTipClosedDay = v(.tourTipClosedDay, d.tourTipClosedDay)
        jumuahReminderMinutes = v(.jumuahReminderMinutes, d.jumuahReminderMinutes)
        jumuahReminderMinutes = JumuahLeave.snap(jumuahReminderMinutes)
        jumuahSession = v(.jumuahSession, d.jumuahSession)
        jumuahLeaveAlarm = v(.jumuahLeaveAlarm, d.jumuahLeaveAlarm)
        showHadith = v(.showHadith, d.showHadith)
        hadithInAlerts = v(.hadithInAlerts, d.hadithInAlerts)
        funReminders = v(.funReminders, d.funReminders)
        let hasMix = ((try? c.decodeIfPresent([String].self, forKey: .reminderPicks)) ?? nil) != nil
        if hasMix {
            reminderMixOn = v(.reminderMixOn, d.reminderMixOn)
            reminderPicks = v(.reminderPicks, d.reminderPicks)
        } else {
            let old = FunLines.mix(from: funReminders)
            reminderMixOn = old.mixOn
            reminderPicks = old.picks
            funReminders = d.funReminders // the older choice is used up, so it cannot override the new one later
        }
        reminderPicks = FunLines.cleanPicks(reminderPicks, mixOn: reminderMixOn)
        petNamesOn = v(.petNamesOn, d.petNamesOn)
        petNames = FunLines.cleanPets(v(.petNames, d.petNames))
        hiddenHadith = v(.hiddenHadith, d.hiddenHadith)
        openDayCount = v(.openDayCount, d.openDayCount)
        lastOpenDay = v(.lastOpenDay, d.lastOpenDay)
        noteCardDone = v(.noteCardDone, d.noteCardDone)
        reviewTappedAt = v(.reviewTappedAt, d.reviewTappedAt)
        reviewDraft = v(.reviewDraft, d.reviewDraft)
        starBoxAskedAt = v(.starBoxAskedAt, d.starBoxAskedAt)
        kaabaJourneys = v(.kaabaJourneys, d.kaabaJourneys)
        // One Off, Notify or Alarm per prayer in Alerts and alarms (AlertMode.swift).
        unifyAlerts()
    }

    /// Set when `load()` brought settings back from the keychain copy.
    nonisolated(unsafe) static var didRestore = false

    /// This phone's settings. On a fresh install (nothing saved yet) they come
    /// back from the keychain copy, so deleting the app loses nothing.
    static func load() -> Preferences {
        if let data = UserDefaults.standard.data(forKey: key),
           let prefs = try? JSONDecoder().decode(Preferences.self, from: data) {
            return prefs
        }
        if let data = SettingsBackup.load(),
           var prefs = try? JSONDecoder().decode(Preferences.self, from: data), prefs.hasOnboarded {
            prefs.seasonPreview = .off
            didRestore = true
            UserDefaults.standard.set(data, forKey: key)
            return prefs
        }
        return Preferences()
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
            SettingsBackup.save(data)
            TrackerSync.push(trackerRecord)
        }
    }
}

/// Days of fasting owed for one reason, added by hand. The reason is one of haid, pregnant, nursing, ill, travel, other.
struct FastOwed: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var reason: String
    var days: Int
    static let reasons = ["haid", "pregnant", "nursing", "ill", "travel", "other"]
}
