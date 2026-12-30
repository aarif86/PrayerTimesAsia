import SwiftUI
import WidgetKit

@main
struct PrayerTimesAsiaWatchWidgets: WidgetBundle {
    var body: some Widget {
        NextPrayerComplication()
    }
}

struct ComplicationEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct ComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> ComplicationEntry {
        ComplicationEntry(date: .now, snapshot: .watchSample())
    }

    func getSnapshot(in context: Context, completion: @escaping (ComplicationEntry) -> Void) {
        completion(ComplicationEntry(date: .now, snapshot: WidgetSnapshot.load() ?? .watchSample()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let dates = snapshot.map { WatchTimeline.dates($0, from: .now) } ?? [.now]
        // Asks again long before the minutes run out, about once an hour.
        completion(Timeline(entries: dates.map { ComplicationEntry(date: $0, snapshot: snapshot) },
                            policy: .after(Date.now.addingTimeInterval(3600))))
    }
}

/// The next prayer with a live countdown, on any watch face.
struct NextPrayerComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WatchNextPrayer", provider: ComplicationProvider()) { entry in
            ComplicationView(entry: entry)
        }
        .configurationDisplayName("Next prayer")
        .description("The prayer now or next, and how long is left.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var hasCard
    let entry: ComplicationEntry

    var body: some View {
        content
            .containerBackground(for: .widget) {
                family == .accessoryRectangular ? WatchFaceView.card(entry.snapshot, at: entry.date) : Color.clear
            }
            // The app's own language sets the direction, not the watch's.
            .environment(\.layoutDirection, AppLanguage.shared.lang.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    @ViewBuilder
    private var content: some View {
        if let s = entry.snapshot, let day = s.day(containing: entry.date), let lead = WatchLead(s, at: entry.date) {
            WatchFaceView(snapshot: s, day: day, lead: lead, date: entry.date, family: family,
                          fullColour: mode == .fullColor, hasCard: hasCard)
        } else {
            Text("—")
        }
    }
}
