// The Lock Screen card is a Live Activity, which a Mac does not have.
#if !targetEnvironment(macCatalyst)
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// "Refresh" on the card. Runs in the app (a Live Activity intent), which brings the card
/// up to date. The app sets the hook when it starts.
struct RefreshPrayerCardIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Refresh prayer card"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        await MainActor.run { LiveCardHooks.refresh?() }
        return .result()
    }
}

enum LiveCardHooks {
    @MainActor static var refresh: (() -> Void)?
}

/// The Lock Screen card: a small version of each look's own Prayer screen, built from the
/// same faces as the widgets. Centre Dial and Calm Gold keep their ring, Sun Path its arc,
/// Colour Bands its rows, Big and Simple its big plain words.
struct PrayerLockCard: View {
    @Environment(\.colorScheme) private var systemScheme
    let state: PrayerActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if let data = state.snapshot, let s = try? JSONDecoder().decode(WidgetSnapshot.self, from: data),
           Date.now < (state.endsAt ?? .distantFuture),
           let day = s.day(containing: .now) ?? s.days.first?.prayerDay {
            // Once the prayer begins the card says "Now" (the system marks it stale at that moment).
            let now = Date.now
            let date = (isStale || now >= state.time) ? max(now, state.time.addingTimeInterval(1)) : now
            let style = s.style ?? .centre
            let scheme = s.forcedScheme ?? systemScheme
            AnyView(card(s, day: day, date: date, style: style))
                .environment(\.colorScheme, scheme)
                .background { WidgetBackdrop(snapshot: s, date: date, style: style).environment(\.colorScheme, scheme) }
                .widgetURL(URL(string: "prayertimesasia://today"))
        } else {
            // Past the card's hours (or an older card): no stale prayer, just a nudge.
            Text(W("card.viewTimes")).font(.headline).padding(16).widgetURL(URL(string: "prayertimesasia://today"))
        }
    }

    private func card(_ s: WidgetSnapshot, day: PrayerDay, date: Date, style: TodayStyle) -> some View {
        let pal = WidgetPal.of(style)
        let lead = PrayerLead(current: s.current(at: date), next: s.next(after: date))
        let isNext = lead?.isNext ?? false
        return Group {
            switch style.look {
            case .bands:
                VStack(spacing: 0) {
                    HStack {
                        Text(W(isNext ? "today.next" : "today.now")).font(.system(size: 11, weight: .bold)).tracking(0.8)
                        Spacer()
                        updated(s, pal: pal)
                    }
                    .foregroundStyle(pal.fg)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    WidgetList(snapshot: s, day: day, date: date, style: .bands, size: 11, compact: true, counts: false)
                        .frame(height: 108)
                }
            case .simple:
                VStack(spacing: 6) {
                    WidgetSimpleHero(snapshot: s, date: date, pal: pal, nameSize: 40, countSize: 20, counts: false)
                    footer(s, pal: pal)
                }
                .padding(14)
            case .sunPath:
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("\(s.placeName) \(s.flag)").font(.system(size: 12, weight: .semibold)).foregroundStyle(pal.fg2)
                        Spacer()
                    }
                    WidgetSunHero(snapshot: s, day: day, date: date, pal: pal, big: false, counts: false)
                    SunArc(day: day, now: date, ink: pal.fg, line: Color(red: 0.85, green: 0.45, blue: 0.18))
                        .frame(height: 34)
                    footer(s, pal: pal)
                }
                .padding(14)
            default:
                HStack(spacing: 14) {
                    WidgetDialFace(snapshot: s, day: day, date: date, pal: pal, gold: style.look == .gold, size: 112, counts: false)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(s.placeName) \(s.flag)").font(.system(size: 12, weight: .semibold)).foregroundStyle(pal.fg2)
                        if let lead {
                            Text(s.name(lead.prayer, at: lead.time))
                                .font(.system(size: 26, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                            let parts = WidgetText.timeParts(s, lead.time)
                            Text(parts.time + (parts.suffix.map { " \($0)" } ?? ""))
                                .font(.system(size: 14, weight: .medium)).foregroundStyle(pal.fg2)
                        }
                        Spacer(minLength: 0)
                        footer(s, pal: pal, stacked: true)
                    }
                }
                .padding(14)
            }
        }
        .foregroundStyle(pal.fg)
        .frame(maxWidth: .infinity)
    }

    private func updated(_ s: WidgetSnapshot, pal: WidgetPal) -> some View {
        HStack(spacing: 6) {
            Text(W("card.updated", ["time": s.format(state.updated ?? s.updated)])).font(.system(size: 11)).foregroundStyle(pal.fg2)
            Button(intent: RefreshPrayerCardIntent()) {
                Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 26).background(pal.fg.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(W("card.refresh"))
        }
    }

    private func footer(_ s: WidgetSnapshot, pal: WidgetPal, stacked: Bool = false) -> some View {
        let view = Link(destination: URL(string: "prayertimesasia://today")!) {
            Text("\(W("card.viewTimes")) ›").font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(pal.fg.opacity(0.12), in: Capsule())
        }
        return Group {
            if stacked {
                VStack(alignment: .leading, spacing: 6) { view; updated(s, pal: pal) }
            } else {
                HStack { view; Spacer(); updated(s, pal: pal) }
            }
        }
    }
}
#endif
