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
    var body: some View {
        let u = date.addingTimeInterval(5660)
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 1) {
                Text(timerInterval: date...u, countsDown: true)
                HStack { Text("A"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow)) }
                HStack { Text("B"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow, fractionalPart: .hide(rounded: .awayFromZero))) }
                HStack { Text("F"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow).locale(Locale(identifier: "ar"))) }
                HStack { Text("G"); Text(.dateRange(endingAt: u), format: .components(style: .narrow, fields: [.hour, .minute])) }
                HStack { Text("H"); Text(.dateRange(endingAt: u), format: .components(style: .condensedAbbreviated, fields: [.hour, .minute])) }
                Text("M ") + Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow)) + Text(" left")
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack { Text("C"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow, fractionalPart: .hide(rounded: .up))) }
                HStack { Text("I"); Text(.currentDate, format: .offset(to: u, allowedFields: [.hour, .minute], maxFieldCount: 2, sign: .never)) }
                HStack { Text("K"); Text(.currentDate, format: .reference(to: u, allowedFields: [.hour, .minute], maxFieldCount: 2)) }
                HStack { Text("N"); Text(.durationOffset(to: date.addingTimeInterval(900)), format: .units(allowed: [.hours, .minutes], width: .narrow)) }
            }
        }
        .font(.system(size: 13)).foregroundStyle(.black).padding(10)
        .containerBackground(.white, for: .widget)
    }
}
