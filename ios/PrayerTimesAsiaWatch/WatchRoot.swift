import SwiftUI

/// Page one is the sundial ring with the next prayer and its live countdown. Scroll
/// down (Digital Crown) for today's times.
struct WatchRoot: View {
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        let look = WatchLook.of(store.snapshot?.style)
        TimelineView(.periodic(from: .now, by: 30)) { context in
            Group {
                if let snapshot = store.snapshot, let day = snapshot.day(containing: context.date),
                   let lead = WatchLead(snapshot, at: context.date) {
                    TabView {
                        WatchRingPage(snapshot: snapshot, day: day, lead: lead, now: context.date, look: look)
                            .containerBackground(look.background, for: .tabView)
                        WatchListPage(snapshot: snapshot, day: day, lead: lead, look: look)
                            .containerBackground(look.background, for: .tabView)
                    }
                    .tabViewStyle(.verticalPage)
                } else {
                    Text(W("widget.setLocation"))
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(look.fg)
                        .padding()
                        .containerBackground(look.background, for: .tabView)
                }
            }
        }
    }
}

struct WatchRingPage: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let lead: WatchLead
    let now: Date
    let look: WatchLook

    var body: some View {
        SundialRing(day: day, timeZone: snapshot.timeZone, now: now, lineWidth: 12) {
            VStack(spacing: 1) {
                Text(lead.isNext ? W("today.next") : W("today.now"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(look.fg2)
                Text(lead.name)
                    .font(.system(size: 20, weight: .bold))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .foregroundStyle(look.fg)
                Text(lead.target, style: .timer)
                    .font(.system(size: 19, weight: .bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .foregroundStyle(look.accent)
                Text(lead.isNext ? lead.targetText : W("widget.untilTime", ["time": lead.targetText]))
                    .font(.system(size: 11))
                    .foregroundStyle(look.fg2)
            }
        }
        .padding(.horizontal, 6)
        .accessibilityElement(children: .combine)
    }
}

struct WatchListPage: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let lead: WatchLead
    let look: WatchLook

    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                ForEach(Array(day.ordered.enumerated()), id: \.offset) { _, item in
                    let isLead = item.prayer == lead.prayer
                    HStack {
                        Text(snapshot.name(item.prayer, at: item.time))
                            .font(.system(size: 16, weight: isLead ? .bold : .regular))
                        Spacer()
                        Text(snapshot.format(item.time))
                            .font(.system(size: 16, weight: isLead ? .bold : .regular))
                            .monospacedDigit()
                    }
                    .foregroundStyle(isLead ? look.accent : look.fg)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(isLead ? look.rowHighlight : Color.clear))
                }
                Text(snapshot.placeName + " · " + snapshot.sourceLabel)
                    .font(.system(size: 11))
                    .foregroundStyle(look.fg2)
                    .padding(.top, 4)
            }
        }
    }
}
