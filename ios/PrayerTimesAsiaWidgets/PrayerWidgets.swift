import SwiftUI
import WidgetKit

@main
struct PrayerTimesAsiaWidgets: WidgetBundle {
    var body: some Widget {
        NextPrayerWidget()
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
    func placeholder(in context: Context) -> PrayerEntry { PrayerEntry(date: .now, snapshot: .preview) }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(PrayerEntry(date: .now, snapshot: WidgetSnapshot.load() ?? .preview))
    }

    /// An entry every 15 minutes (the sky colour drifts) plus one exactly at each
    /// prayer, for 12 hours, then WidgetKit asks again. Countdowns tick on their
    /// own between entries. Kept short so the widget stays well inside its
    /// small memory allowance.
    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let entries = WidgetSnapshot.entryDates(snapshot).map { PrayerEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

extension WidgetSnapshot {
    /// Now, every 5 minutes for 3 hours, then every 15 minutes up to 12 hours, and each prayer in
    /// between. The last hour before a prayer ticks by itself (a live timer), so it needs no
    /// per-minute entries. Fewer entries matter: iPhone draws every entry up front, and 230 big
    /// cards used 16 s of CPU and left the widget blank (10 Dec 2026 report, build 1029).
    static func entryDates(_ snapshot: WidgetSnapshot?, from now: Date = .now) -> [Date] {
        var dates = Set<Date>([now])
        let minuteStart = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.up) * 60)
        for i in 0..<36 { dates.insert(minuteStart.addingTimeInterval(Double(i) * 300)) }
        for i in 1...36 { dates.insert(minuteStart.addingTimeInterval(10_800 + Double(i) * 900)) }
        for item in snapshot?.timeline ?? [] where item.time > now && item.time < now.addingTimeInterval(43_200) {
            dates.insert(item.time)
        }
        // The big widget draws its countdown as plain text (live timers made it go blank), so in the
        // last hour before each prayer it gets a fresh entry every minute to stay exact.
        for item in snapshot?.timeline ?? [] where item.time > now && item.time < now.addingTimeInterval(43_200) {
            for m in 1...60 {
                let t = item.time.addingTimeInterval(-Double(m) * 60)
                if t > now { dates.insert(t) }
            }
        }
        // Singapore: the second Jumaat the person chose, so the countdown moves on right at it.
        if let second = SecondJumuah.at(now: now) { dates.insert(second) }
        // 5 minutes and 1 minute before each prayer change, so the live seconds start on time.
        for item in snapshot?.timeline ?? [] where item.time > now && item.time < now.addingTimeInterval(43_200) {
            for lead in [300.0, 60.0] where item.time.addingTimeInterval(-lead) > now { dates.insert(item.time.addingTimeInterval(-lead)) }
        }
        // In Ramadan, Imsak too, so the countdown turns to Berbuka right on time.
        for fast in snapshot?.fasts ?? [] where fast.imsak > now && fast.imsak < now.addingTimeInterval(43_200) {
            dates.insert(fast.imsak)
        }
        return dates.sorted()
    }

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

// MARK: Home Screen widget

struct NextPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextPrayer", provider: PrayerProvider()) { entry in
            NextPrayerView(entry: entry)
        }
        .configurationDisplayName("Next prayer")
        .description("The next prayer and how long to wait.")
        // Large too, so "Large" shows when someone touches and holds this widget to
        // resize it (it opens the full timetable, in the Prayer screen's look).
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct NextPrayerView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PrayerEntry

    var body: some View {
        if family == .systemLarge {
            // The big size is the whole day, the same card as "Today's timetable" in the app's own look.
            let style = WidgetStyleChoice.app.resolved(entry.snapshot)
            AnyView(TimetableCard(snapshot: entry.snapshot, date: entry.date, style: style))
                .widgetScheme(entry.snapshot)
                .containerBackground(for: .widget) {
                    TimetableCard.background(entry.snapshot, at: entry.date, style: style).widgetScheme(entry.snapshot)
                }
        } else {
            smallOrMedium
        }
    }

    private var smallOrMedium: some View {
        Group {
            if let s = entry.snapshot, let next = s.next(after: entry.date) {
                let style = WidgetStyleChoice.app.resolved(s)
                let head = NextPrayerCard.headline(s, next: next, date: entry.date)
                AnyView(NextPrayerCard(snapshot: s, date: entry.date, style: style, head: head, medium: family == .systemMedium))
                    .widgetScheme(s)
                    .containerBackground(for: .widget) {
                        NextPrayerCard.background(s, date: entry.date, style: style, head: head, medium: family == .systemMedium)
                            .widgetScheme(s)
                    }
            } else {
                Text(W("widget.setLocation"))
                    .font(.caption)
                    .foregroundStyle(.white)
                    .padding()
                    .containerBackground(for: .widget) { SkyColors.preDawn.top.color }
            }
        }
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
