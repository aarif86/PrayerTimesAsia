import SwiftUI

/// The one countdown on the Prayer screen. While a prayer is open (and not
/// yet ticked) it says how long is left to pray it: "19m left to pray". Every
/// prayer's time ends when the next one starts (Subuh at Syuruk), so this is
/// the same moment as the next prayer, said the way busy people ask it.
/// Once ticked it counts to the next prayer ("1h 05m until Asar"). Between
/// Syuruk and Zohor the next prayer's name already leads, so it only says
/// "in 53m". Same wording as the web app and Android.
struct PrayerCountdown {
    let count: String
    let label: String
    let urgent: Bool
    let done: Bool
    /// True while the current prayer window is counting down (not "until the next prayer").
    let inWindow: Bool
    var text: String { label.isEmpty ? count : "\(count) \(label)" }

    @MainActor init(now: Date, next: (prayer: Prayer, time: Date), model: AppModel) {
        let w = model.window(at: now)
        done = w.map { model.prefs.trackerEnabled && model.isPrayed($0.prayer, on: $0.start) } ?? false
        if let w, !done {
            count = TodayView.short(w.end.timeIntervalSince(now))
            label = W("today.leftLabel")
            inWindow = true
            urgent = w.prayer != .isha && now >= w.nudgeAt
        } else if w == nil && model.current(at: now)?.prayer == .sunrise {
            count = W("today.in", ["time": TodayView.short(next.time.timeIntervalSince(now))])
            label = ""
            inWindow = false
            urgent = false
        } else {
            count = TodayView.short(next.time.timeIntervalSince(now))
            label = W("today.untilName", ["name": next.prayer.name(model.naming, isFriday: model.isFriday(next.time))])
            inWindow = false
            urgent = false
        }
    }
}

/// Big and Simple: for older eyes and anyone who wants only the times. The
/// prayer now, how long is left to pray it, and the five times in big
/// rows. Tap a row to tick it when the tracker is on. Nothing else.
struct SimpleTimes: View {
    @Environment(AppModel.self) private var model
    let now: Date
    let day: PrayerDay
    let current: (prayer: Prayer, time: Date)?
    let next: (prayer: Prayer, time: Date)?
    /// Shared with the other looks' Show more.
    @AppStorage("today.showMore") private var showMore = false

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                if let lead = PrayerLead(current: current, next: next) {
                    if lead.isNext {
                        Text(W("today.next")).font(.system(size: 15, weight: .heavy)).tracking(1).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        Text(lead.prayer.name(model.naming, isFriday: model.isFriday(lead.time)))
                            .font(.system(size: 56, weight: .heavy, design: .rounded))
                            .foregroundStyle(lead.prayer.textTint)
                            .minimumScaleFactor(0.6).lineLimit(1)
                        if let next, PrayerCountdown(now: now, next: next, model: model).done {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 34)).foregroundStyle(Theme.accent)
                        }
                    }
                }
                if let next {
                    let t = PrayerCountdown(now: now, next: next, model: model)
                    Text(t.text).font(.largeTitle.weight(.bold).monospacedDigit())
                        .foregroundStyle(t.urgent ? Theme.accent : .primary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
            VStack(spacing: 10) {
                ForEach(Prayer.allCases, id: \.self) { prayer in row(prayer) }
            }
            Button {
                withAnimation(.snappy) { showMore.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(showMore ? W("common.showLess") : W("today.moreTimes"))
                    Image(systemName: showMore ? "chevron.up" : "chevron.down")
                }
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showMore ? W("common.showLess") : W("phone.today.dayShow"))
            if showMore {
                VStack(spacing: 10) {
                    ForEach(blessed(), id: \.0) { item in blessedRow(item.0, item.1) }
                }
                .transition(.opacity)
            }
        }
        // Already big: don't let the phone's largest text sizes squeeze the rows.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func blessed() -> [(BlessedTime, Date)] {
        guard let place = model.activePlace,
              let nextDay = model.day(containing: day.time(.dhuhr).addingTimeInterval(86_400)) else { return [] }
        return BlessedTime.compute(day: day, nextDay: nextDay, coordinates: place.coordinates, isRamadan: model.isRamadanDay(day.time(.dhuhr)))
    }

    private func blessedRow(_ b: BlessedTime, _ time: Date) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(b.name(model.naming)).font(.system(size: 24, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                Text(b.note).font(.system(size: 16, weight: .medium)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(model.formatted(time)).font(.system(size: 24, weight: .semibold).monospacedDigit()).lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .opacity(time <= now ? 0.6 : 1)
        .accessibilityElement(children: .combine)
    }

    private func row(_ prayer: Prayer) -> some View {
        let time = day.time(prayer)
        let trackable = model.prefs.trackerEnabled && prayer != .sunrise && time <= now
        let prayed = trackable && model.isPrayed(prayer, on: time)
        let open = PrayerLead.open(current)
        let isNow = open?.prayer == prayer && open?.time == time
        return Button {
            if trackable { withAnimation(.snappy) { model.togglePrayed(prayer, on: time) } }
        } label: {
            HStack(spacing: 14) {
                Text(prayer.name(model.naming, isFriday: model.isFriday(time)))
                    .font(.system(size: 28, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                Text(model.formatted(time)).font(.system(size: 28, weight: .semibold).monospacedDigit())
                    .lineLimit(1).fixedSize()
                if trackable {
                    Image(systemName: prayed ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 30)).foregroundStyle(prayed ? Theme.accent : .secondary)
                }
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 76)
            .background(isNow ? prayer.tint.opacity(0.22) : Color.primary.opacity(0.07),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(alignment: .leading) {
                UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20).fill(prayer.tint).frame(width: 8)
            }
        }
        .buttonStyle(.plain)
        .disabled(!trackable)
        .madeUpMenu(prayer, time, enabled: trackable, model: model)
        .accessibilityLabel("\(prayer.name(model.naming)) \(model.formatted(time))\(prayed ? ", prayed" : "")")
    }
}

/// The next prayer on every tab but Prayer: one quiet line in its own row above the page, so it
/// never covers a title, the search field or the map buttons. Tap to go back to Prayer; touch and
/// hold for Go to Prayer or Hide this line. The first time it shows, a small tip says both.
/// "Zohor 19m left to pray", "1h 05m until Asar", "Zohor in 53m". Same words as the Prayer screen.
struct NowPill: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            if let line = NowLine.text(model, at: context.date) {
                VStack(spacing: 4) {
                    Button { goToPrayer() } label: {
                        // The chip stays small; the tap area reaches past its edges without taking more room.
                        NowLineChip(line: line).padding(.vertical, 8).contentShape(Rectangle()).padding(.vertical, -8)
                    }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { goToPrayer() } label: { Label(W("nowLine.goPrayer"), systemImage: "clock") }
                            Section(W("nowLine.backIn")) {
                                Button { hide() } label: { Label(W("nowLine.hide"), systemImage: "eye.slash") }
                            }
                        }
                        .accessibilityLabel(line)
                        .accessibilityHint(W("nowLine.tip"))
                        .accessibilityAction(named: W("nowLine.hide")) { hide() }
                    if !model.prefs.nowLineTipSeen {
                        Text(W("nowLine.tip"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                            .accessibilityHidden(true)
                            // One time only: once the tip has been on screen and the person moves on, it never comes back.
                            .onDisappear { model.prefs.nowLineTipSeen = true }
                    }
                }
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func goToPrayer() {
        model.prefs.nowLineTipSeen = true
        model.selectedTab = .today
    }

    private func hide() {
        model.prefs.nowLineTipSeen = true
        withAnimation { model.prefs.showNowPill = false }
    }
}

/// The words on the line, shared by the line itself and its preview in Settings.
@MainActor
enum NowLine {
    static func text(_ model: AppModel, at now: Date) -> String? {
        guard let next = model.next(after: now), let lead = PrayerLead(current: model.current(at: now), next: next) else { return nil }
        let count = PrayerCountdown(now: now, next: next, model: model)
        // The text already names the prayer after "until"; otherwise the name leads.
        let name = (!count.inWindow && !count.label.isEmpty) ? "" : lead.prayer.name(model.naming, isFriday: model.isFriday(lead.time))
        return name.isEmpty ? count.text : "\(name) \(count.text)"
    }
}

/// The calm chip: a small gold dot and one line, on a thin glass capsule with a hairline edge.
struct NowLineChip: View {
    let line: String

    var body: some View {
        HStack(spacing: 7) {
            Circle().fill(Theme.goldFill).frame(width: 8, height: 8)
            Text(line).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.vertical, 6).padding(.horizontal, 13)
        .background(.thinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
        .contentShape(Capsule())
    }
}
