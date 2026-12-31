import AppIntents
import SwiftUI
import WidgetKit

// The main widgets the person can set up one by one (touch and hold, Edit Widget): the look, Show place
// and Show dates. Each widget on the Home Screen remembers its own choices. The faces are in WidgetFace.swift.

/// "Same as app" follows the look chosen on the Prayer screen. Widgets set to the retired
/// Side Dial or Day Dial no longer decode and fall back to "Same as app".
enum WidgetStyleChoice: String, AppEnum {
    case app, centre, sunPath, bands, simple, gold

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Look"
    static let caseDisplayRepresentations: [WidgetStyleChoice: DisplayRepresentation] = [
        .app: "Same as app",
        .centre: "Centre Dial",
        .sunPath: "Sun Path",
        .bands: "Colour Bands",
        .simple: "Big and Simple",
        .gold: "Calm Gold",
    ]

    func resolved(_ snapshot: WidgetSnapshot?) -> TodayStyle {
        switch self {
        case .app: (snapshot?.style ?? .centre).look
        case .centre: .centre
        case .sunPath: .sunPath
        case .bands: .bands
        case .simple: .simple
        case .gold: .gold
        }
    }
}

/// The three choices, whichever widget they belong to.
protocol WidgetChoices: WidgetConfigurationIntent {
    var style: WidgetStyleChoice { get }
    var showPlace: Bool { get }
    var showDates: Bool { get }
}

/// Today's timetable and Day strip. Keep the type's name: saved widgets are stored under it.
struct TimetableStyleIntent: WidgetChoices {
    static let title: LocalizedStringResource = "Widget look"
    static let description = IntentDescription("Choose how the widget looks and what it shows.")

    @Parameter(title: "Look", default: .app)
    var style: WidgetStyleChoice

    @Parameter(title: "Show place", default: true)
    var showPlace: Bool

    @Parameter(title: "Show dates", default: true)
    var showDates: Bool
}

/// Next prayer. Its Small and Medium sizes have no room for dates, so the switch says which size it is for.
struct NextPrayerChoicesIntent: WidgetChoices {
    static let title: LocalizedStringResource = "Widget look"
    static let description = IntentDescription("Choose how the widget looks and what it shows.")

    @Parameter(title: "Look", default: .app)
    var style: WidgetStyleChoice

    @Parameter(title: "Show place", default: true)
    var showPlace: Bool

    @Parameter(title: "Show dates (Large)", default: true)
    var showDates: Bool
}

struct ChosenEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    let style: TodayStyle
    let show: WidgetShow
}

/// The same timeline as the other widgets, carrying the widget's own choices.
struct ChosenProvider<Choices: WidgetChoices>: AppIntentTimelineProvider {
    typealias Entry = ChosenEntry
    typealias Intent = Choices

    func placeholder(in context: Context) -> ChosenEntry {
        ChosenEntry(date: .now, snapshot: .preview, style: .centre, show: WidgetShow())
    }

    func snapshot(for configuration: Choices, in context: Context) async -> ChosenEntry {
        entry(.now, WidgetSnapshot.load() ?? .preview, configuration)
    }

    func timeline(for configuration: Choices, in context: Context) async -> Timeline<ChosenEntry> {
        let snapshot = WidgetSnapshot.load()
        // Large draws its countdown as plain text, so it alone needs a picture every minute near a prayer.
        let plan = WidgetTimes.plan(snapshot, everyMinute: context.family == .systemLarge, countsItself: WidgetText.countsItself)
        return Timeline(entries: plan.dates.map { entry($0, snapshot, configuration) }, policy: .after(plan.reload))
    }

    private func entry(_ date: Date, _ snapshot: WidgetSnapshot?, _ c: Choices) -> ChosenEntry {
        ChosenEntry(date: date, snapshot: snapshot, style: c.style.resolved(snapshot),
                    show: WidgetShow(place: c.showPlace, dates: c.showDates))
    }
}

/// Any of the main widgets, at one size.
struct ChosenView: View {
    let entry: ChosenEntry
    let size: WidgetSize

    var body: some View {
        AnyView(WidgetFace(snapshot: entry.snapshot, date: entry.date, style: entry.style, size: size, show: entry.show))
            .widgetScheme(entry.snapshot)
            .containerBackground(for: .widget) {
                WidgetFace.background(entry.snapshot, date: entry.date, style: entry.style, size: size)
                    .widgetScheme(entry.snapshot)
            }
    }
}

// MARK: Next prayer (Small, Medium, Large)

struct NextPrayerWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "NextPrayer", intent: NextPrayerChoicesIntent.self,
                               provider: ChosenProvider<NextPrayerChoicesIntent>()) { entry in
            NextPrayerView(entry: entry)
        }
        .configurationDisplayName("Next prayer")
        .description("The next prayer and how long to wait.")
        // Large too, so "Large" shows when someone touches and holds this widget to resize it.
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct NextPrayerView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ChosenEntry

    var body: some View {
        ChosenView(entry: entry, size: family == .systemLarge ? .large : family == .systemMedium ? .medium : .small)
    }
}

// MARK: Day strip (Medium)

/// The six times in one straight row, under the prayer and its countdown.
struct DayStripWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "DayStrip", intent: TimetableStyleIntent.self,
                               provider: ChosenProvider<TimetableStyleIntent>()) { entry in
            ChosenView(entry: entry, size: .strip)
        }
        .configurationDisplayName("Day strip")
        .description("The prayer, the time left, and today's six times in one row.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

// MARK: Today's timetable (Large)

/// The whole day at a glance, in any of the five looks.
struct TimetableWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Timetable", intent: TimetableStyleIntent.self,
                               provider: ChosenProvider<TimetableStyleIntent>()) { entry in
            ChosenView(entry: entry, size: .large)
        }
        .configurationDisplayName("Today's timetable")
        .description("All of today's prayers, with a mark for each one that has passed. Touch and hold, then Edit Widget, to pick a look.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}
