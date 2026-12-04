import SwiftUI

/// The Small and Medium "Next prayer" widget, in each look. Lives in Shared so the app's
/// "See the widgets" page draws exactly what the Home Screen widget draws.
struct NextPrayerCard: View {
    let snapshot: WidgetSnapshot
    let date: Date
    let style: TodayStyle
    let head: WidgetHeadline
    var medium: Bool

    /// Ramadan: count down to Berbuka by day and Imsak at night; the next prayer
    /// stays as a small line when it is a different moment. Outside Ramadan, the next prayer.
    static func headline(_ s: WidgetSnapshot, next: (prayer: Prayer, time: Date), date: Date) -> WidgetHeadline {
        let fast = s.fastMoment(at: date)
        return WidgetHeadline(title: fast?.label ?? s.name(next.prayer, at: next.time),
                              target: fast?.time ?? next.time,
                              prayer: next.prayer,
                              nextLine: nextLine(s, next: next, fastTime: fast?.time),
                              isFast: fast != nil)
    }

    /// "Asar 4:32 PM" under the Ramadan countdown; nil outside Ramadan or when the next prayer is Berbuka itself.
    private static func nextLine(_ s: WidgetSnapshot, next: (prayer: Prayer, time: Date), fastTime: Date?) -> String? {
        guard let fastTime, abs(fastTime.timeIntervalSince(next.time)) >= 60 else { return nil }
        return "\(s.name(next.prayer, at: next.time)) \(s.format(next.time))"
    }

    /// What sits behind the widget.
    static func background(_ s: WidgetSnapshot, date: Date, style: TodayStyle, head: WidgetHeadline, medium: Bool) -> AnyView {
        if style.look == .bands && !medium {
            return AnyView(BandsPalette.color(head.prayer))
        }
        return TimetableCard.background(s, at: date, style: style)
    }

    var body: some View {
        let s = snapshot
        let day = s.day(containing: date)
        let pal = WidgetPal.of(style)
        let face = WidgetHeadlineFace(snapshot: s, day: day, date: date, style: style, head: head, medium: medium)
            .overlay(alignment: .bottom) {
                if let line = head.nextLine {
                    Text(line).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(style.look == .bands ? Color.white.opacity(0.85) : pal.fg2)
                        .padding(.bottom, 6)
                }
            }
            // One VoiceOver stop: place, prayer, time, time left.
            .accessibilityElement(children: .combine)

        if medium, let day {
            HStack(spacing: 0) {
                face
                    .frame(width: 150)
                    .background {
                        if style.look == .bands { BandsPalette.color(head.prayer).ignoresSafeArea() }
                    }
                AnyView(WidgetList(snapshot: s, day: day, date: date, style: style, size: 12, compact: true))
                    .padding(style.look == .bands ? EdgeInsets() : EdgeInsets(top: 10, leading: 4, bottom: 10, trailing: 10))
            }
            .foregroundStyle(pal.fg)
        } else {
            face
        }
    }
}
