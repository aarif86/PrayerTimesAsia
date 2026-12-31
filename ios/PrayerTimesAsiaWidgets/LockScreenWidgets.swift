import SwiftUI
import WidgetKit

/// Everything for the Lock Screen. In the list above the clock each row is a widget of its own.
struct LockScreenWidgets: WidgetBundle {
    var body: some Widget {
        LockScreenWidget()
        LockBarLineWidget()
        LockHijriLineWidget()
        LockGridWidget()
    }
}

struct LockEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    /// This picture stands longer than a minute (WidgetTimes.lock).
    var ticks = false
}

struct LockProvider: TimelineProvider {
    /// False where there is no countdown: a picture an hour and at each prayer is enough.
    var counts = true

    func placeholder(in context: Context) -> LockEntry { LockEntry(date: .now, snapshot: .preview) }

    func getSnapshot(in context: Context, completion: @escaping (LockEntry) -> Void) {
        completion(LockEntry(date: .now, snapshot: WidgetSnapshot.load() ?? .preview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LockEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        guard counts else {
            let plan = WidgetTimes.plan(snapshot, hourly: true)
            return completion(Timeline(entries: plan.dates.map { LockEntry(date: $0, snapshot: snapshot) }, policy: .after(plan.reload)))
        }
        let plan = WidgetTimes.lock(snapshot)
        completion(Timeline(entries: plan.pictures.map { LockEntry(date: $0.date, snapshot: snapshot, ticks: $0.ticks) },
                            policy: .after(plan.reload)))
    }
}

/// The Ring, the Day line and the line above the clock. The kind is on people's Lock Screens already, never rename it.
struct LockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockScreenNext", provider: LockProvider()) { LockScreenView(entry: $0, line: .dot) }
            .configurationDisplayName("Next prayer on Lock Screen")
            .description("The next prayer on your Lock Screen.")
            .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

/// The same line with an upright line in front in place of the dot.
struct LockBarLineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockScreenBarLine", provider: LockProvider()) { LockScreenView(entry: $0, line: .bar) }
            .configurationDisplayName("Next prayer, with a line in front")
            .description("The next prayer on your Lock Screen.")
            .supportedFamilies([.accessoryInline])
    }
}

/// The next prayer and the Hijri date.
struct LockHijriLineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockScreenHijriLine", provider: LockProvider(counts: false)) { LockScreenView(entry: $0, line: .hijri) }
            .configurationDisplayName("Next prayer and Hijri date")
            .description("The next prayer on your Lock Screen.")
            .supportedFamilies([.accessoryInline])
    }
}

/// All six times.
struct LockGridWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockScreenGrid", provider: LockProvider(counts: false)) { LockScreenView(entry: $0, line: nil) }
            .configurationDisplayName("Six times on Lock Screen")
            .description("Today's six times, with a mark on the next one.")
            .supportedFamilies([.accessoryRectangular])
    }
}

struct LockScreenView: View {
    @Environment(\.widgetFamily) private var family
    let entry: LockEntry
    /// Nil is the Grid.
    let line: LockLine?

    var body: some View {
        face
            // The app's own language sets the direction, not the phone's.
            .environment(\.layoutDirection, AppLanguage.shared.lang.isRightToLeft ? .rightToLeft : .leftToRight)
            .containerBackground(for: .widget) { Color.clear }
    }

    private var face: AnyView {
        // No times at all, or a list so old that it has run out.
        guard let s = entry.snapshot, s.next(after: entry.date) != nil else { return AnyView(Text(W("phone.widget.openApp"))) }
        switch family {
        case .accessoryCircular:
            return AnyView(ZStack {
                AccessoryWidgetBackground()
                LockRingFace(snapshot: s, date: entry.date, ticks: entry.ticks)
            })
        case .accessoryInline:
            return AnyView(LockLineFace(snapshot: s, date: entry.date, line: line ?? .dot, ticks: entry.ticks))
        default:
            return line == nil ? AnyView(LockGridFace(snapshot: s, date: entry.date))
                : AnyView(LockDayLineFace(snapshot: s, date: entry.date, ticks: entry.ticks))
        }
    }
}
