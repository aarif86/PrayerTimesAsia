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
                siteMark(site)
                Text(W(site == .makkah ? "haram.titleMakkah" : "haram.titleMadinah").uppercased())
                    .font(.caption2.weight(.bold)).tracking(2.2).foregroundStyle(goldText)
                LinearGradient(colors: [gold.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(height: 1)
            }
            content(phase)
            Rectangle().fill(gold.opacity(0.22)).frame(height: 1).padding(.top, 2)
            Text(W("haram.estimate")).font(.caption2).foregroundStyle(inkSoft.opacity(0.9))
        }
        .padding(EdgeInsets(top: 20, leading: 20, bottom: 16, trailing: 20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(LinearGradient(colors: [gold.opacity(0.95), gold.opacity(0.18), gold.opacity(0.18), gold.opacity(0.85)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
        .shadow(color: (scheme == .dark ? Color.black.opacity(0.35) : Color(red: 0.48, green: 0.34, blue: 0.04).opacity(0.16)), radius: 16, y: 8)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("haram-jamaah-card")
    }

    /// The Ka'bah (the same mark as the Qibla compass) for Makkah, the green dome for Madinah, in a gold ringed badge.
    @ViewBuilder
    private func siteMark(_ site: HaramJamaah.Site) -> some View {
        ZStack {
            Circle().fill(gold.opacity(scheme == .dark ? 0.16 : 0.22))
            Circle().strokeBorder(gold.opacity(0.8), lineWidth: 1)
            if site == .makkah { KaabaMark(s: 18) } else { NabawiDomeMark(s: 22) }
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func content(_ phase: HaramJamaah.Phase) -> some View {
        switch phase {
        case .beforeAzan(let prayer, let azan, let firstCall):
            let g = HaramJamaah.gap(prayer) ?? HaramJamaah.Gap(low: 15, high: 25)
            let start = azan.addingTimeInterval(-HaramJamaah.lead(prayer))
            if firstCall {
                Text(W("haram.tahajjud").uppercased()).font(.caption.weight(.bold)).tracking(1.6).foregroundStyle(goldText)
            }
            Text(W("haram.azanIn", ["name": name(prayer), "time": TodayView.short(azan.timeIntervalSince(now))]))
                .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(firstCall ? W("haram.tahajjudBody") : W("haram.beforeBody", ["low": g.low, "high": g.high]))
                .font(.subheadline).foregroundStyle(inkSoft)
            leadBar(start: start, azan: azan, startLabel: firstCall ? W("haram.tahajjud") : clock(start))
            Text(W("haram.stepJamaah", ["from": clock(azan.addingTimeInterval(Double(g.low) * 60)),
                                        "to": clock(azan.addingTimeInterval(Double(g.high) * 60))]))
                .font(.footnote.weight(.semibold)).foregroundStyle(goldText)
            janazahLine
        case .waiting(_, let azan, let earliest, let latest, let nearly):
            let highLeft = HaramJamaah.minutesLeft(latest, from: now)
            let lowLeft = HaramJamaah.minutesLeft(earliest, from: now)
            let g = HaramJamaah.gap(phaseP(phase))
            Text(now >= earliest || nearly
                 ? W("haram.upTo", ["to": highLeft])
                 : W("haram.minLeft", ["from": lowLeft, "to": highLeft]))
                .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(nearly ? W("haram.nearBody")
                        : W("haram.waitBody", ["low": g?.low ?? 0, "high": g?.high ?? 0]))
                .font(.subheadline).foregroundStyle(inkSoft)
            bar(azan: azan, earliest: earliest, latest: latest)
            janazahLine
        case .passed:
            Text(W("haram.passed")).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(ink)
            Text(W("haram.passedBody")).font(.subheadline).foregroundStyle(inkSoft)
            janazahLine
        case .friday(let azan, let started):
            Text(started ? W("haram.fridayTitle")
                         : W("haram.azanIn", ["name": name(.dhuhr, friday: true), "time": TodayView.short(azan.timeIntervalSince(now))]))
                .font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(ink)
            Text(W("haram.fridayBody")).font(.subheadline).foregroundStyle(inkSoft)
            janazahLine
        }
    }

    /// The Janazah prayer often follows the prayer. Announced, no fixed time.
    private var janazahLine: some View {
        Text(W("haram.janazah")).font(.footnote).foregroundStyle(inkSoft)
            .padding(.leading, 12)
            .overlay(alignment: .leading) { Rectangle().fill(gold.opacity(0.6)).frame(width: 2) }
    }

    private func phaseP(_ phase: HaramJamaah.Phase) -> Prayer {
        if case .waiting(let p, _, _, _, _) = phase { return p }
        return .fajr
    }

    /// From the start of the card (tahajjud before Subuh) to the azan.
    private func leadBar(start: Date, azan: Date, startLabel: String) -> some View {
        let span = max(azan.timeIntervalSince(start), 1)
        let done = min(max(now.timeIntervalSince(start) / span, 0), 1)
        return VStack(spacing: 4) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(inkSoft.opacity(0.16)).frame(height: 6)
                    Capsule().fill(LinearGradient(colors: [gold.opacity(0.55), gold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(w * done, 6), height: 6)
                    Circle().fill(Color(red: 0.95, green: 0.86, blue: 0.63)).frame(width: 12, height: 12)
                        .shadow(color: gold.opacity(0.8), radius: 6)
                        .offset(x: max(w * done - 6, 0))
                }
                .frame(height: 12)
            }
            .frame(height: 12)
            HStack {
                Text(startLabel)
                Spacer()
                Text(W("haram.azanAt", ["time": clock(azan)]))
            }
            .font(.caption2.monospacedDigit()).foregroundStyle(inkSoft)
            .padding(.top, 2)
        }
        .accessibilityHidden(true)
    }

    /// Azan to the usual latest time, with the likely window shaded.
    private func bar(azan: Date, earliest: Date, latest: Date) -> some View {
        let span = max(latest.timeIntervalSince(azan), 1)
        let done = min(max(now.timeIntervalSince(azan) / span, 0), 1)
        let from = earliest.timeIntervalSince(azan) / span
        return VStack(spacing: 4) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(inkSoft.opacity(0.16)).frame(height: 6)
                    Capsule().strokeBorder(gold.opacity(0.7), lineWidth: 1).frame(width: w * (1 - from), height: 6).offset(x: w * from)
                    Capsule().fill(LinearGradient(colors: [gold.opacity(0.55), gold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(w * done, 6), height: 6)
                    Circle().fill(Color(red: 0.95, green: 0.86, blue: 0.63)).frame(width: 12, height: 12)
                        .shadow(color: gold.opacity(0.8), radius: 6)
                        .offset(x: max(w * done - 6, 0))
                }
                .frame(height: 12)
            }
            .frame(height: 12)
            HStack {
                Text(W("haram.azanAt", ["time": clock(azan)]))
                Spacer()
                Text(clock(earliest))
                Spacer()
                Text(clock(latest))
            }
            .font(.caption2.monospacedDigit()).foregroundStyle(inkSoft)
            .padding(.top, 2)
        }
        .accessibilityHidden(true)
    }
}

/// Masjid Nabawi: the green dome over a cream base, with a gold finial. A plain mark, not a detailed drawing.
struct NabawiDomeMark: View {
    let s: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            Circle().fill(Color(red: 0.18, green: 0.49, blue: 0.33))
                .frame(width: s * 0.66, height: s * 0.66)
                .position(x: s * 0.5, y: s * 0.60)
            RoundedRectangle(cornerRadius: s * 0.06).fill(Color(red: 0.95, green: 0.92, blue: 0.85))
                .frame(width: s * 0.84, height: s * 0.32)
                .position(x: s * 0.5, y: s * 0.76)
            Rectangle().fill(Color(red: 0.886, green: 0.714, blue: 0.353))
                .frame(width: s * 0.84, height: s * 0.05)
                .position(x: s * 0.5, y: s * 0.62)
            Capsule().fill(Color(red: 0.886, green: 0.714, blue: 0.353))
                .frame(width: s * 0.06, height: s * 0.18)
                .position(x: s * 0.5, y: s * 0.20)
        }
        .frame(width: s, height: s)
    }
}
