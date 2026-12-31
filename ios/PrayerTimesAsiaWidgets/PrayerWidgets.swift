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
        LockScreenWidget()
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

// MARK: Lock Screen widget

struct LockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockScreenNext", provider: PrayerProvider()) { entry in
            LockScreenView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Next prayer on Lock Screen")
        .description("The next prayer on your Lock Screen.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct LockScreenView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PrayerEntry

    var body: some View {
        if let s = entry.snapshot, let prayer = s.next(after: entry.date) {
            // Ramadan: Berbuka by day, Imsak at night. Otherwise the next prayer.
            let fast = s.fastMoment(at: entry.date)
            let next = (time: fast?.time ?? prayer.time, symbol: fast?.symbol ?? prayer.prayer.symbol)
            let name = fast?.label ?? s.name(prayer.prayer, at: prayer.time)
            let shortTime = s.format(next.time).replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: "")
            switch family {
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 0) {
                        Image(systemName: next.symbol).font(.caption2).accessibilityHidden(true)
                        Text(shortTime)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .minimumScaleFactor(0.6)
                            // The circle drops AM and PM to fit; VoiceOver says the name and the full time.
                            .accessibilityLabel("\(name), \(s.format(next.time))")
                        WidgetText.countdown(entry.date, next.time, window: WidgetText.tightWindow)
                            .font(.system(size: 10, weight: .medium, design: .rounded)).monospacedDigit()
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.6)
                    }
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .accessibilityElement(children: .combine)
                }
            case .accessoryInline:
                Label {
                    Text("\(name) \(shortTime) · ") + WidgetText.countdown(entry.date, next.time, window: WidgetText.tightWindow)
                } icon: {
                    Image(systemName: next.symbol)
                }
            default:
                VStack(alignment: .leading, spacing: 1) {
                    Label(name, systemImage: next.symbol).font(.headline)
                    Text(s.format(next.time)).font(.system(.body, design: .rounded).weight(.semibold))
                    WidgetText.countdown(entry.date, next.time, window: WidgetText.tightWindow)
                        .font(.caption.monospacedDigit())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        } else {
            Text(W("phone.widget.openApp"))
        }
    }
}
