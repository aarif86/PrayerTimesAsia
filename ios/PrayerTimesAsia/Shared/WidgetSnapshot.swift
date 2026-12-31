import Foundation
import SwiftUI

/// What the app hands the widgets: the next week of times (already merged with
/// official MUIS/JAKIM tables) plus how to show them. Lives in the App Group so
/// the widget extension never needs location or network itself.
struct WidgetSnapshot: Codable, Sendable {
    struct Day: Codable, Sendable {
        var year: Int, month: Int, day: Int
        /// Prayer rawValue → time.
        var times: [String: Date]

        var prayerDay: PrayerDay? {
            var t: [Prayer: Date] = [:]
            for p in Prayer.allCases {
                guard let d = times[p.rawValue] else { return nil }
                t[p] = d
            }
            return PrayerDay(year: year, month: month, day: day, times: t)
        }
    }

    var placeName: String
    var flag: String
    var timeZoneID: String
    var naming: NamingStyle
    var use24Hour: Bool
    var sourceLabel: String
    var days: [Day]
    var updated: Date
    /// The user's Hijri ±days, so the big widget's date matches the app.
    var hijriAdjustment: Int? = nil
    /// The Hijri calendar as the app counts it for the chosen authority, up to the end of the next Ramadan.
    /// One number of days cannot say it: MUIS starts Rejab a day after Umm al-Qura and Ramadan on the same day.
    var hijriRuns: [HijriRun]? = nil
    /// The Prayer screen style chosen in the app; the big widget follows it
    /// unless the widget is set to a style of its own.
    var style: TodayStyle? = nil
    /// Ramadan fasts in the next week (empty outside Ramadan), so the small
    /// widgets and the Lock Screen count down to Berbuka by day and Imsak at night,
    /// the same as the Ramadan card. The app works out which days are Ramadan.
    var fasts: [Fast]? = nil
    /// "Imsak" and "Berbuka" in the prayer names' language.
    var fastWords: FastWords? = nil
    /// The app's words language ("en", "ms" or "id"), so the widgets speak it too.
    var appLang: String? = nil
    /// The app's Light/Dark choice ("light", "dark" or "system"), so the widgets match the app and not only the phone.
    var appearance: String? = nil
    /// The second Jumaat when it was chosen for today. The iPhone's widgets read it from the App Group; the
    /// Apple Watch has its own, so it is sent along.
    var secondJumuah: Date? = nil

    /// Days that follow each other in one Hijri month: `from` is the first one, counted in days since 1970.
    struct HijriRun: Codable, Equatable, Sendable {
        var from: Int, count: Int
        var day: Int, month: Int, year: Int
    }

    struct Fast: Codable, Sendable { var imsak: Date; var berbuka: Date }
    struct FastWords: Codable, Sendable { var imsak: String; var berbuka: String }
    enum FastKind: Sendable { case imsak, berbuka }

    static let appGroup = "group.com.prayertimesasia.app"
    private static let key = "widget.snapshot.v1"

    static func load() -> WidgetSnapshot? {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: key) else { return nil }
        let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        if let code = snapshot?.appLang, let choice = AppLanguageChoice(rawValue: code) { AppLanguage.shared.lang = choice.lang }
        return snapshot
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.appGroup)?.set(data, forKey: Self.key)
    }

    /// Light or Dark when the app is set to one; nil follows the phone.
    var forcedScheme: ColorScheme? {
        switch appearance { case "light": .light; case "dark": .dark; default: nil }
    }

    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    /// The Hijri date on `date`, the same as the app says. A snapshot saved by an older version, or a day past
    /// the end of the list, falls back to Umm al-Qura and the number of days.
    func hijri(on date: Date) -> Hijri.HijriDate {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        cal.timeZone = TimeZone(identifier: "UTC")!
        if let start = cal.date(from: c) {
            let n = Int((start.timeIntervalSince1970 / 86_400).rounded())
            if let run = hijriRuns?.last(where: { $0.from <= n }), n < run.from + run.count {
                return .init(day: run.day + n - run.from, month: run.month, year: run.year)
            }
        }
        return Hijri.date(date, timeZone: timeZone, adjustment: hijriAdjustment ?? 0)
    }

    /// Every time in the snapshot, in order.
    var timeline: [(prayer: Prayer, time: Date)] {
        days.compactMap(\.prayerDay).flatMap { $0.ordered }
    }

    /// Last night's Maghrib and Isyak, taken as today's a day earlier, since the snapshot starts today. In a
    /// northern summer Isyak can itself be after midnight, and until then it is still Maghrib.
    private var lastNight: [(prayer: Prayer, time: Date)] {
        guard let day = days.first?.prayerDay else { return [] }
        return [.maghrib, .isha].map { ($0, day.time($0).addingTimeInterval(-86_400)) }
    }

    func next(after now: Date) -> (prayer: Prayer, time: Date)? {
        guard let coming = timeline.first(where: { $0.time > now }) else { return nil }
        let next = lastNight.first { $0.time > now && $0.time < coming.time } ?? coming
        return SecondJumuah.apply(next, dhuhr: day(containing: now)?.time(.dhuhr), now: now)
    }

    /// The prayer time that began last. The snapshot starts today, so between midnight and Subuh that is
    /// last night's Isyak. Without it the rings were blank until Subuh.
    func current(at now: Date) -> (prayer: Prayer, time: Date)? {
        if let last = timeline.last(where: { $0.time <= now }) { return last }
        return lastNight.last { $0.time <= now }
    }

    func day(containing now: Date) -> PrayerDay? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: now)
        return days.first { $0.year == c.year && $0.month == c.month && $0.day == c.day }?.prayerDay
    }

    func format(_ date: Date) -> String {
        WidgetDates.text(date, use24Hour ? "HH:mm" : "h:mm a", timeZone)
    }

    func isFriday(_ date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.component(.weekday, from: date) == 6
    }

    /// In Ramadan: Berbuka from Imsak until Maghrib, then the next fast's Imsak
    /// (tonight or before dawn). Nil outside Ramadan, so the widgets look as before.
    func fastMoment(at now: Date) -> (kind: FastKind, time: Date, label: String, symbol: String)? {
        guard let words = fastWords, let fast = fasts?.first(where: { $0.berbuka > now }) else { return nil }
        if now >= fast.imsak { return (.berbuka, fast.berbuka, words.berbuka, Prayer.maghrib.symbol) }
        // Imsak only when it is today's or tomorrow's, like the Ramadan card.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: fast.imsak)).day ?? 99
        guard days <= 1 else { return nil }
        // Before the first fast the prayers keep their turn until only Subuh is left, as on the Lock Screen.
        // Counting to Imsak all through the day before hid Zohor, Asar, Maghrib and Isyak.
        let begun = fasts?.first.map { $0.berbuka <= now } ?? false
        if !begun, let next = next(after: now), fast.imsak >= next.time { return nil }
        return (.imsak, fast.imsak, words.imsak, Prayer.fajr.symbol)
    }

    func name(_ prayer: Prayer, at date: Date) -> String {
        prayer.name(naming, isFriday: isFriday(date))
    }
}

/// Dates and times as words. Making a DateFormatter is slow and a widget draws dozens of pictures at once, so
/// each kind is made once and kept.
enum WidgetDates {
    private static let kept = NSCache<NSString, DateFormatter>()

    /// `locale` nil: the phone's own words ("30 Des 2026").
    static func text(_ date: Date, _ format: String, _ timeZone: TimeZone, locale: String? = "en_US_POSIX") -> String {
        let key = "\(format)|\(timeZone.identifier)|\(locale ?? Locale.current.identifier)" as NSString
        if let f = kept.object(forKey: key) { return f.string(from: date) }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = timeZone
        if let locale { f.locale = Locale(identifier: locale) }
        f.dateFormat = format
        kept.setObject(f, forKey: key)
        return f.string(from: date)
    }
}
