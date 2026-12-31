import SwiftUI
import WidgetKit

@main
struct PrayerTimesAsiaWidgets: WidgetBundle {
    var body: some Widget {
        NextPrayerWidget()
        DayStripWidget()
        NowNextWidget()
        CurrentPrayerWidget()
        DayBarWidget()
        TimetableWidget()
        HijriCalendarWidget()
        LockScreenWidgets().body
        #if !targetEnvironment(macCatalyst)
        PrayerLiveActivity()
        MoonLiveActivity()
        #endif
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        if #available(iOS 26.0, *) {
            WakeUpAlarmActivity()
        }
        #endif
    }
}

// MARK: Timeline

struct PrayerEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct PrayerProvider: TimelineProvider {
    /// No countdown on it, so a picture an hour is enough.
    var hourly = false

    func placeholder(in context: Context) -> PrayerEntry { PrayerEntry(date: .now, snapshot: .preview) }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(PrayerEntry(date: .now, snapshot: WidgetSnapshot.load() ?? .preview))
    }

    /// A short list of pictures (WidgetTimes), then WidgetKit asks again. Countdowns tick on their own between them.
    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let plan = WidgetTimes.plan(snapshot, hourly: hourly, countsItself: WidgetText.countsItself)
        completion(Timeline(entries: plan.dates.map { PrayerEntry(date: $0, snapshot: snapshot) }, policy: .after(plan.reload)))
    }
}

extension WidgetSnapshot {
    /// Placeholder for the widget gallery: Singapore, calculated live.
    static var preview: WidgetSnapshot {
        let tz = TimeZone(identifier: "Asia/Singapore")!
        var days: [Day] = []
        for offset in 0..<2 {
            let d = PrayerEngine.compute(for: DayStep.noon(.now, plus: offset, in: tz), in: tz,
                                         at: Coordinates(latitude: 1.3521, longitude: 103.8198), method: .muis, asr: .standard)
            var times: [String: Date] = [:]
            for p in Prayer.allCases { times[p.rawValue] = d.time(p) }
            days.append(Day(year: d.year, month: d.month, day: d.day, times: times))
        }
        var preview = WidgetSnapshot(placeName: "Singapore", flag: "🇸🇬", timeZoneID: tz.identifier, naming: .malay,
                                     use24Hour: false, sourceLabel: "MUIS", days: days, updated: .now)
        // The gallery sample wears the look and Light/Dark the person picked in the app.
        let saved = load()
        preview.style = saved?.style
        preview.appearance = saved?.appearance
        return preview
    }
}
