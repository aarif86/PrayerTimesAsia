import SwiftUI
import WidgetKit

/// Page one is the prayer now or next with its countdown, in the phone's look. Scroll down (Digital
/// Crown) for today's times.
struct WatchRoot: View {
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        let look = WatchLook.of(store.snapshot?.style)
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date.addingTimeInterval(store.shift)
            Group {
                if let snapshot = store.snapshot, let day = snapshot.day(containing: now), let lead = WatchLead(snapshot, at: now) {
                    #if DEBUG
                    if let page = store.demoPage {
                        WatchFacesDemo(snapshot: snapshot, day: day, lead: lead, now: now, page: page)
                    } else {
                        pages(snapshot, day, lead, now, look)
                    }
                    #else
                    pages(snapshot, day, lead, now, look)
                    #endif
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
        // The app's own language sets the direction, not the watch's.
        .environment(\.layoutDirection, AppLanguage.shared.lang.isRightToLeft ? .rightToLeft : .leftToRight)
        // Keep it clean: no clock in the corner, where Apple allows it.
        .persistentSystemOverlays(.hidden)
    }

    private func pages(_ snapshot: WidgetSnapshot, _ day: PrayerDay, _ lead: WatchLead, _ now: Date, _ look: WatchLook) -> some View {
        TabView(selection: $store.page) {
            WatchMainPage(snapshot: snapshot, day: day, lead: lead, now: now, look: look)
                .containerBackground(look.pageBackground(lead), for: .tabView)
                .tag(0)
            WatchListPage(snapshot: snapshot, day: day, lead: lead, look: look)
                .containerBackground(look.background, for: .tabView)
                .tag(1)
        }
        .tabViewStyle(.verticalPage)
    }
}

/// The five looks' main page: the prayer, its countdown and one quiet drawing of the day.
struct WatchMainPage: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let lead: WatchLead
    let now: Date
    let look: WatchLook
    /// The dimmed always-on screen moves once a minute, so it shows no seconds.
    @Environment(\.isLuminanceReduced) private var dimmed

    private var count: String { WatchLead.short(lead.target.timeIntervalSince(now), ticking: !dimmed) }

    var body: some View {
        GeometryReader { geo in
            content(geo.size)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func content(_ z: CGSize) -> some View {
        // Drawn for a 184 point wide page and scaled to the watch.
        let k = z.width / 184
        switch (snapshot.style ?? .centre).look {
        case .sunPath:
            VStack(alignment: .leading, spacing: 0) {
                Text(lead.name).font(.system(size: 36 * k, weight: .bold)).foregroundStyle(look.fg)
                Text(lead.words.before + count + lead.words.after)
                    .font(.system(size: 17 * k, weight: .semibold)).monospacedDigit().foregroundStyle(look.accent)
                WatchSunPath(day: day, now: now, timeZone: snapshot.timeZone, ink: look.fg, line: Color(hex6: 0x96603A),
                             labels: (clock(.sunrise), clock(.maghrib)))
                    .frame(maxHeight: 92 * k)
                    .padding(.top, 6 * k)
            }
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10 * k)
        case .bands:
            VStack(alignment: .leading, spacing: 0) {
                Text(lead.name).font(.system(size: 34 * k, weight: .bold))
                Text(count).font(.system(size: 46 * k, weight: .bold)).monospacedDigit()
                Text(lead.word).font(.system(size: 17 * k, weight: .medium))
                WatchBands(on: lead.prayer).padding(.top, 14 * k)
            }
            .foregroundStyle(.white)
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12 * k)
        case .simple:
            VStack(alignment: .leading, spacing: 0) {
                Text(lead.name).font(.system(size: 40 * k, weight: .bold)).foregroundStyle(look.fg)
                Text(count).font(.system(size: 48 * k, weight: .bold)).monospacedDigit().foregroundStyle(look.accent)
                Text(lead.word).font(.system(size: 20 * k, weight: .semibold)).foregroundStyle(look.fg2)
            }
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12 * k)
        case .gold:
            ring(z, gold: look.accent)
        default:
            ring(z, gold: nil)
        }
    }

    private func ring(_ z: CGSize, gold: Color?) -> some View {
        let d = min(z.width, z.height)
        return ZStack {
            WatchRing(day: day, now: now, timeZone: snapshot.timeZone, gold: gold, glow: gold == nil)
            VStack(spacing: 0) {
                Text(lead.name).font(.system(size: d * 0.115, weight: .semibold)).foregroundStyle(gold ?? look.fg)
                Text(count).font(.system(size: d * 0.19, weight: gold == nil ? .bold : .medium)).monospacedDigit().foregroundStyle(look.fg)
                Text(lead.word).font(.system(size: d * 0.09, weight: .medium)).foregroundStyle(look.fg2)
            }
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(width: d * 0.7)
        }
        .frame(width: d, height: d)
    }

    /// "7:06", without am and pm.
    private func clock(_ p: Prayer) -> String {
        String(snapshot.format(day.time(p)).prefix { $0 != " " })
    }
}

struct WatchListPage: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let lead: WatchLead
    let look: WatchLook

    /// Centre Dial and Sun Path carry the prayer's colour as a small bar, Colour Bands its band colour.
    private func bar(_ p: Prayer) -> Color? {
        switch (snapshot.style ?? .centre).look {
        case .simple, .gold: nil
        case .bands: p.calmBand
        default: p.calm
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 3) {
                ForEach(Array(day.ordered.enumerated()), id: \.offset) { _, item in
                    let isLead = item.prayer == lead.prayer
                    HStack(spacing: 7) {
                        if let bar = bar(item.prayer) {
                            Capsule().fill(isLead && look.isBands ? .white : bar).frame(width: 3, height: 17)
                        }
                        Text(snapshot.name(item.prayer, at: item.time)).minimumScaleFactor(0.7)
                        Spacer(minLength: 4)
                        Text(snapshot.format(item.time)).monospacedDigit().fixedSize()
                    }
                    .font(.system(size: 16, weight: isLead ? .bold : .regular))
                    .lineLimit(1)
                    .foregroundStyle(isLead ? look.accent : look.fg)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 10)
                        .fill(!isLead ? Color.clear : look.isBands ? item.prayer.calmBand : look.rowHighlight))
                    .accessibilityElement(children: .combine)
                }
                Text(snapshot.placeName + " · " + snapshot.sourceLabel)
                    .font(.system(size: 12))
                    .foregroundStyle(look.fg2)
                    .padding(.top, 4)
            }
        }
    }
}

#if DEBUG
/// Only for our own pictures (`-demo -faces` and `-demo -facesmono`): the watch face widgets at their real sizes.
struct WatchFacesDemo: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let lead: WatchLead
    let now: Date
    let page: String

    var body: some View {
        let mono = page == "mono"
        VStack(spacing: 14) {
            face(.accessoryCircular, mono).frame(width: 50, height: 50)
            face(.accessoryRectangular, mono).frame(width: 178, height: 72)
        }
        .grayscale(mono ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
    }

    private func face(_ family: WidgetFamily, _ mono: Bool) -> some View {
        WatchFaceView(snapshot: snapshot, day: day, lead: lead, date: now, family: family, fullColour: !mono)
    }
}
#endif
