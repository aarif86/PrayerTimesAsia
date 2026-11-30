import SwiftUI

/// Page one is the day's dial in the phone's look, with the next prayer and how long to wait.
/// Scroll down (Digital Crown) for today's times.
struct WatchRoot: View {
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        let look = WatchLook.of(store.snapshot?.style)
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Group {
                if let snapshot = store.snapshot, let day = snapshot.day(containing: context.date),
                   let lead = WatchLead(snapshot, at: context.date) {
                    TabView {
                        WatchRingPage(snapshot: snapshot, day: day, lead: lead, now: context.date, look: look)
                            .containerBackground(look.pageBackground(lead), for: .tabView)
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
        // Keep it clean: no clock in the corner, where Apple allows it.
        .persistentSystemOverlays(.hidden)
    }
}

/// The five looks' main page, drawn like the phone's Prayer screen.
struct WatchRingPage: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let lead: WatchLead
    let now: Date
    let look: WatchLook

    var body: some View {
        let t = lead.lines(at: now)
        switch (snapshot.style ?? .centre).look {
        case .gold:
            GoldDayRing(day: day, timeZone: snapshot.timeZone, now: now) {
                VStack(spacing: 0) {
                    Text(t.kicker).font(.system(size: 11, weight: .medium)).foregroundStyle(look.fg2)
                    Text(t.count).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(look.fg)
                    Text(t.label).font(.system(size: 11, weight: .medium)).foregroundStyle(look.fg2)
                }
                .lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 6)
            .accessibilityElement(children: .combine)
        case .sunPath:
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle().fill(SundialSky.prayerColor(lead.prayer)).frame(width: 9, height: 9)
                    Text(lead.name).font(.system(size: 30, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5)
                }
                Text(t.count + " " + t.label).font(.system(size: 14, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(look.accent).lineLimit(1).minimumScaleFactor(0.6)
                SunPathArc(day: day, now: now, ink: look.fg, line: Color(red: 0.85, green: 0.45, blue: 0.18))
                    .frame(height: 70)
            }
            .foregroundStyle(look.fg)
            .padding(.horizontal, 8)
            .accessibilityElement(children: .combine)
        case .bands:
            VStack(alignment: .leading, spacing: 2) {
                Text(lead.name).font(.system(size: 30, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5)
                Text(t.count).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                Text(t.label).font(.system(size: 13, weight: .medium)).opacity(0.9)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .accessibilityElement(children: .combine)
        case .simple:
            VStack(alignment: .leading, spacing: 2) {
                Text(lead.inWindow ? lead.name : W("today.nextPrayer"))
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(look.fg2)
                Text(lead.inWindow ? t.count : lead.nextName)
                    .font(.system(size: 34, weight: .bold)).foregroundStyle(look.accent).lineLimit(1).minimumScaleFactor(0.5)
                Text(lead.inWindow ? t.label : t.count)
                    .font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(look.fg)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .accessibilityElement(children: .combine)
        default:
            SundialRing(day: day, nextFajr: snapshot.nextFajr(after: day), timeZone: snapshot.timeZone, now: now,
                        accent: look.accent, track: look.fg) {
                VStack(spacing: 0) {
                    Text(t.kicker).font(.system(size: 13 * 0.79, weight: .medium)).foregroundStyle(look.fg2)
                    Text(t.count).font(.system(size: 32 * 0.79, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(look.fg)
                    Text(t.label).font(.system(size: 14 * 0.79, weight: .medium)).foregroundStyle(look.fg2)
                }
                .lineLimit(1).minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 4)
            .accessibilityElement(children: .combine)
        }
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
