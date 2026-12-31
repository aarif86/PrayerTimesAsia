import SwiftUI
import WidgetKit

// The newer Home Screen widgets. All follow the look chosen on the Prayer screen, in Light and
// Dark, and share the Next prayer timeline (every 15 minutes and at each prayer).

/// The prayer you are in, then the one after it.
struct NowNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NowNext", provider: PrayerProvider()) { entry in
            NowNextView(entry: entry)
        }
        .configurationDisplayName("Now and Next")
        .description("The prayer you are in, and the one after it.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct NowNextView: View {
    let entry: PrayerEntry

    var body: some View {
        let style = WidgetStyleChoice.app.resolved(entry.snapshot)
        Group {
            if let s = entry.snapshot {
                AnyView(WidgetNowNextFace(snapshot: s, date: entry.date, style: style))
            } else {
                Text(W("widget.setLocation")).font(.caption).padding()
            }
        }
        .widgetScheme(entry.snapshot)
        .containerBackground(for: .widget) {
            WidgetMore.background(entry.snapshot, date: entry.date, style: style, prayer: nil).widgetScheme(entry.snapshot)
        }
    }
}

/// The prayer you are in with its time range.
struct CurrentPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CurrentPrayer", provider: PrayerProvider()) { entry in
            CurrentPrayerView(entry: entry)
        }
        .configurationDisplayName("Current prayer")
        .description("The prayer time you are in now, from start to end.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct CurrentPrayerView: View {
    let entry: PrayerEntry

    var body: some View {
        let style = WidgetStyleChoice.app.resolved(entry.snapshot)
        Group {
            if let s = entry.snapshot {
                AnyView(WidgetCurrentFace(snapshot: s, date: entry.date, style: style))
            } else {
                Text(W("widget.setLocation")).font(.caption).padding()
            }
        }
        .widgetScheme(entry.snapshot)
        .containerBackground(for: .widget) {
            WidgetMore.background(entry.snapshot, date: entry.date, style: style,
                                  prayer: entry.snapshot.flatMap { WidgetCurrentFace.prayer($0, entry.date) })
                .widgetScheme(entry.snapshot)
        }
    }
}

/// Today's five prayers on one line.
struct DayBarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayBar", provider: PrayerProvider()) { entry in
            if #available(iOS 18.0, macCatalyst 18.0, *) { ProbeFace(date: entry.date) } else { DayBarView(entry: entry) }
        }
        .configurationDisplayName("Day bar")
        .description("Today's five prayers on one line, with where you are now.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct DayBarView: View {
    let entry: PrayerEntry

    var body: some View {
        let style = WidgetStyleChoice.app.resolved(entry.snapshot)
        Group {
            if let s = entry.snapshot, let day = s.day(containing: entry.date) {
                AnyView(WidgetDayBarFace(snapshot: s, day: day, date: entry.date, style: style))
            } else {
                Text(W("widget.setLocation")).font(.caption).padding()
            }
        }
        .widgetScheme(entry.snapshot)
        .containerBackground(for: .widget) {
            WidgetMore.background(entry.snapshot, date: entry.date, style: style, prayer: nil).widgetScheme(entry.snapshot)
        }
    }
}

/// The Hijri month with Ramadan and Eid marked.
struct HijriCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HijriCalendar", provider: PrayerProvider(hourly: true)) { entry in
            HijriCalendarView(entry: entry)
        }
        .configurationDisplayName("Hijri calendar")
        .description("The Hijri month with Ramadan and Eid marked. Dates are expected, so follow your local religious authority.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

struct HijriCalendarView: View {
    let entry: PrayerEntry

    var body: some View {
        let style = WidgetStyleChoice.app.resolved(entry.snapshot)
        Group {
            if let s = entry.snapshot {
                AnyView(WidgetHijriFace(snapshot: s, date: entry.date, style: style))
            } else {
                Text(W("widget.setLocation")).font(.caption).padding()
            }
        }
        .widgetScheme(entry.snapshot)
        .containerBackground(for: .widget) {
            WidgetMore.background(entry.snapshot, date: entry.date, style: style, prayer: nil).widgetScheme(entry.snapshot)
        }
    }
}

// TEMPORARY PROBE
@available(iOS 18.0, macCatalyst 18.0, *)
struct ProbeFace: View {
    let date: Date
    private func line(_ id: String, _ until: Date, _ lang: String) -> some View {
        HStack { Text(id); Text(.dateRange(endingAt: until.addingTimeInterval(59)), format: .components(style: .narrow, fields: [.hour, .minute]).locale(Locale(identifier: lang))) }
    }
    var body: some View {
        let u = date.addingTimeInterval(5660)
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 1) {
                Text(timerInterval: date...u, countsDown: true)
                line("en", u, "en")
                line("ms", u, "ms")
                line("id", u, "id")
                line("ar", u, "ar@numbers=latn")
                line("fr", u, "fr")
                line("tr", u, "tr")
            }
            VStack(alignment: .leading, spacing: 1) {
                line("ur", u, "ur")
                line("bn", u, "bn")
                line("15min", date.addingTimeInterval(900), "en")
                line("2h", date.addingTimeInterval(7250), "en")
                line("ends", date.addingTimeInterval(100), "en")
                Text(timerInterval: date...date.addingTimeInterval(100), countsDown: true)
            }
        }
        .font(.system(size: 13)).foregroundStyle(.black).padding(10)
        .containerBackground(.white, for: .widget)
    }
}
