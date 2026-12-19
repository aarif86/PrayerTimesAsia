import SwiftUI

/// "Catch the jamaah" card, shown only while the phone is in the Masjidil Haram or
/// Masjid Nabawi area. Says how long until the usual start of jamaah after the azan.
/// Estimates only (see Core/HaramJamaah.swift). Sits with the other notes above the
/// times, so it appears in every look, light and dark. Muted gold on deep indigo, never
/// orange and never a dark filled button.
struct HaramJamaahCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme
    let now: Date

    var body: some View {
        if let place = model.activePlace,
           let site = HaramJamaah.site(at: place.coordinates),
           let day = model.day(containing: now),
           let phase = HaramJamaah.phase(now: now, times: day.times, isFriday: isFridayHere) {
            card(site: site, phase: phase)
        }
    }

    private var isFridayHere: Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = model.timeZone
        return cal.component(.weekday, from: now) == 6
    }

    // MARK: Colours (Dusk Indigo and Kiswah Gold, the brand pair)
    private var gold: Color { Color(red: 0.886, green: 0.714, blue: 0.353) }
    private var goldText: Color { scheme == .dark ? gold : Color(red: 0.48, green: 0.34, blue: 0.04) }
    private var ink: Color { scheme == .dark ? .white : Color(red: 0.08, green: 0.10, blue: 0.27) }
    private var inkSoft: Color { scheme == .dark ? Color.white.opacity(0.78) : Color(red: 0.08, green: 0.10, blue: 0.27).opacity(0.72) }
    private var fill: LinearGradient {
        scheme == .dark
        ? LinearGradient(colors: [Color(red: 0.16, green: 0.14, blue: 0.42), Color(red: 0.08, green: 0.09, blue: 0.27)], startPoint: .topLeading, endPoint: .bottomTrailing)
        : LinearGradient(colors: [Color(red: 1.0, green: 0.985, blue: 0.94), Color(red: 0.98, green: 0.94, blue: 0.84)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    // MARK: Words
    private func clock(_ date: Date) -> String {
        let p = model.timeParts(date)
        return p.suffix.map { "\(p.time) \($0)" } ?? p.time
    }
    private func name(_ p: Prayer, friday: Bool = false) -> String { p.name(model.naming, isFriday: friday) }

    // MARK: Card
    @ViewBuilder
    private func card(site: HaramJamaah.Site, phase: HaramJamaah.Phase) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "moon.stars.fill").foregroundStyle(goldText).accessibilityHidden(true)
                Text(W(site == .makkah ? "haram.titleMakkah" : "haram.titleMadinah").uppercased())
                    .font(.caption.weight(.heavy)).tracking(1.2).foregroundStyle(goldText)
                Spacer(minLength: 0)
            }
            content(phase)
            Text(W("haram.estimate")).font(.caption2).foregroundStyle(inkSoft)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(gold.opacity(0.9), lineWidth: 1.5))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner - 5, style: .continuous).strokeBorder(gold.opacity(0.35), lineWidth: 0.75).padding(5))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("haram-jamaah-card")
    }

    @ViewBuilder
    private func content(_ phase: HaramJamaah.Phase) -> some View {
        switch phase {
        case .beforeAzan(let prayer, let azan, let firstCall):
            Text(W("haram.azanIn", ["name": name(prayer), "time": TodayView.short(azan.timeIntervalSince(now))]))
                .font(.title2.weight(.bold)).foregroundStyle(ink)
            if firstCall {
                Text(W("haram.firstCallBody")).font(.subheadline).foregroundStyle(inkSoft)
                steps(prayer: prayer, azan: azan)
            } else if let g = HaramJamaah.gap(prayer) {
                Text(W("haram.stepJamaah", ["from": clock(azan.addingTimeInterval(Double(g.low) * 60)),
                                            "to": clock(azan.addingTimeInterval(Double(g.high) * 60))]))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(goldText)
            }
        case .waiting(_, let azan, let earliest, let latest, let nearly):
            let highLeft = HaramJamaah.minutesLeft(latest, from: now)
            let lowLeft = HaramJamaah.minutesLeft(earliest, from: now)
            let g = HaramJamaah.gap(phaseP(phase))
            Text(now >= earliest || nearly
                 ? W("haram.upTo", ["to": highLeft])
                 : W("haram.minLeft", ["from": lowLeft, "to": highLeft]))
                .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(nearly ? W("haram.nearBody")
                        : W("haram.waitBody", ["low": g?.low ?? 0, "high": g?.high ?? 0]))
                .font(.subheadline).foregroundStyle(inkSoft)
            bar(azan: azan, earliest: earliest, latest: latest)
        case .passed:
            Text(W("haram.passed")).font(.title2.weight(.bold)).foregroundStyle(ink)
            Text(W("haram.passedBody")).font(.subheadline).foregroundStyle(inkSoft)
        case .friday(let azan, let started):
            Text(started ? W("haram.fridayTitle")
                         : W("haram.azanIn", ["name": name(.dhuhr, friday: true), "time": TodayView.short(azan.timeIntervalSince(now))]))
                .font(.title2.weight(.bold)).foregroundStyle(ink)
            Text(W("haram.fridayBody")).font(.subheadline).foregroundStyle(inkSoft)
        }
    }

    private func phaseP(_ phase: HaramJamaah.Phase) -> Prayer {
        if case .waiting(let p, _, _, _, _) = phase { return p }
        return .fajr
    }

    /// First call, azan, jamaah: three quiet steps before Subuh.
    private func steps(prayer: Prayer, azan: Date) -> some View {
        let g = HaramJamaah.gap(prayer) ?? HaramJamaah.Gap(low: 15, high: 25)
        return VStack(alignment: .leading, spacing: 8) {
            step(W("haram.stepFirst"), W("haram.stepFirstNote"), state: 0)
            step(W("haram.stepAzan", ["name": name(prayer), "time": clock(azan)]), W("haram.stepAzanNote"), state: 1)
            step(W("haram.stepJamaah", ["from": clock(azan.addingTimeInterval(Double(g.low) * 60)),
                                        "to": clock(azan.addingTimeInterval(Double(g.high) * 60))]),
                 W("haram.stepJamaahNote"), state: 2)
        }
        .padding(.top, 2)
    }

    private func step(_ title: String, _ note: String, state: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle().strokeBorder(gold, lineWidth: 2).background(Circle().fill(state == 1 ? gold : gold.opacity(state == 0 ? 0.25 : 0)))
                .frame(width: 14, height: 14).padding(.top, 3).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
                Text(note).font(.caption).foregroundStyle(inkSoft)
            }
        }
    }

    /// Azan to the usual latest time, with the likely window shaded.
    private func bar(azan: Date, earliest: Date, latest: Date) -> some View {
        let span = max(latest.timeIntervalSince(azan), 1)
        let done = min(max(now.timeIntervalSince(azan) / span, 0), 1)
        let from = earliest.timeIntervalSince(azan) / span
        return VStack(spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(inkSoft.opacity(0.18))
                    Capsule().fill(gold.opacity(0.28)).frame(width: geo.size.width * (1 - from)).offset(x: geo.size.width * from)
                    Capsule().fill(gold).frame(width: max(geo.size.width * done, 8))
                }
            }
            .frame(height: 10)
            HStack {
                Text(W("haram.azanAt", ["time": clock(azan)]))
                Spacer()
                Text(clock(earliest))
                Spacer()
                Text(clock(latest))
            }
            .font(.caption2.monospacedDigit()).foregroundStyle(inkSoft)
        }
        .accessibilityHidden(true)
    }
}
