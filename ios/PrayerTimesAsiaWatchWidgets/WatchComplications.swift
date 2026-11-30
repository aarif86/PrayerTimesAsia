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

    /// An entry now and one at each prayer for the next day. The countdown ticks on its
    /// own between entries; the ring's dot moves on at each entry.
    func getTimeline(in context: Context, completion: @escaping (Timeline<ComplicationEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        var dates = Set<Date>([.now])
        for step in 1...24 { dates.insert(Date.now.addingTimeInterval(Double(step) * 1800)) }
        for item in snapshot?.timeline ?? [] where item.time > .now && item.time < Date.now.addingTimeInterval(86_400) {
            dates.insert(item.time)
        }
        let entries = dates.sorted().map { ComplicationEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

/// The next prayer with a live countdown, on any watch face.
struct NextPrayerComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WatchNextPrayer", provider: ComplicationProvider()) { entry in
            ComplicationView(entry: entry)
        }
        .configurationDisplayName("Next prayer")
        .description("The sundial ring with the next prayer and how long to wait.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct ComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ComplicationEntry

    var body: some View {
        content
            .containerBackground(for: .widget) { Color.clear }
    }

    @ViewBuilder
    private var content: some View {
        if let s = entry.snapshot, let day = s.day(containing: entry.date), let lead = WatchLead(s, at: entry.date) {
            switch family {
            case .accessoryCircular:
                SundialRing(day: day, nextFajr: s.nextFajr(after: day), timeZone: s.timeZone, now: entry.date,
                            thickness: 0.11, glyphs: false) {
                    VStack(spacing: 0) {
                        Text(lead.shortName)
                            .font(.system(size: 9, weight: .medium))
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        Text(lead.target, style: .timer)
                            .font(.system(size: 13, weight: .bold))
                            .monospacedDigit()
                            .minimumScaleFactor(0.4)
                            .lineLimit(1)
                    }
                }
            case .accessoryRectangular:
                HStack(spacing: 8) {
                    SundialRing(day: day, nextFajr: s.nextFajr(after: day), timeZone: s.timeZone, now: entry.date,
                                thickness: 0.12, glyphs: false) { EmptyView() }
                        .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(lead.name).font(.headline).lineLimit(1)
                        Text(lead.target, style: .timer)
                            .font(.system(size: 16, weight: .bold))
                            .monospacedDigit()
                        Text(lead.targetText).font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            case .accessoryCorner:
                Text(lead.target, style: .timer)
                    .monospacedDigit()
                    .widgetLabel { Text(lead.name) }
            default:
                Text(lead.name + " ") + Text(lead.target, style: .timer)
            }
        } else {
            Text("—")
        }
    }
}
