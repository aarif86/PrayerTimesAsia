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
    @State private var showGuide = false

    var body: some View {
        if model.prefs.haramCard, let place = model.activePlace,
           let site = HaramJamaah.site(at: place.coordinates),
           let day = model.day(containing: now),
           let phase = HaramJamaah.phase(now: now, times: day.times, isFriday: isFridayHere, ramadan: ramadan) {
            card(site: site, phase: phase)
                .padding(.bottom, 16)
        }
    }

    private var ramadan: Bool { model.isRamadanDay(now) }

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
            HStack(spacing: 10) {
                siteMark(site)
                Text(W(site == .makkah ? "haram.titleMakkah" : "haram.titleMadinah"))
                    .font(.footnote.weight(.semibold)).foregroundStyle(inkSoft)
                Spacer(minLength: 4)
                Text(W("haram.tag").uppercased())
                    .font(.caption2.weight(.semibold)).tracking(1.2).foregroundStyle(goldText)
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(gold.opacity(0.16), in: Capsule())
                Button {
                    model.prefs.haramCard = false
                    LiveCountdown.refresh(model, force: true)
                } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(inkSoft)
                        .frame(width: 28, height: 28)
                        .background(inkSoft.opacity(0.14), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(W("haram.hide"))
            }
            content(phase)
            if ramadan, model.hijri(of: now).day >= 21, qiyamShows(phase) {
                Text(W("haram.qiyam")).font(.footnote).foregroundStyle(inkSoft)
                    .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            Text(W("haram.estimate")).font(.caption2).foregroundStyle(inkSoft.opacity(0.85)).padding(.horizontal, 2).padding(.top, 4)
        }
        .padding(EdgeInsets(top: 20, leading: 20, bottom: 16, trailing: 20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 30, style: .continuous).fill(fill).opacity(scheme == .dark ? 0.82 : 0.7)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(scheme == .dark ? Color.white.opacity(0.22) : Color.black.opacity(0.08), lineWidth: 0.5)
        )
        .shadow(color: (scheme == .dark ? Color.black.opacity(0.35) : Color(red: 0.48, green: 0.34, blue: 0.04).opacity(0.16)), radius: 20, y: 10)
        .sheet(isPresented: $showGuide) { JanazahGuideView() }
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
            let g = HaramJamaah.gap(prayer) ?? HaramJamaah.Gap(low: 15, high: 20)
            let imsak = azan.addingTimeInterval(-HaramJamaah.imsakBefore)
            let sahur = ramadan && prayer == .fajr && now < imsak
            if sahur {
                Text(W("haram.sahurTitle")).font(.footnote.weight(.semibold)).foregroundStyle(goldText)
            } else if firstCall && !ramadan {
                Text(W("haram.tahajjud")).font(.footnote.weight(.semibold)).foregroundStyle(goldText)
            }
            Text(sahur ? W("haram.sahurEnds", ["time": TodayView.short(imsak.timeIntervalSince(now))])
                       : W("haram.azanIn", ["name": name(prayer), "time": TodayView.short(azan.timeIntervalSince(now))]))
                .font(.system(size: 40, weight: .bold).monospacedDigit()).foregroundStyle(ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(sahur ? W("haram.sahurBody", ["imsak": clock(imsak), "name": name(prayer), "azan": clock(azan)])
                       : (firstCall && !ramadan ? W("haram.tahajjudBody") : W("haram.beforeBody", ["low": g.low, "high": g.high])))
                .font(.subheadline).foregroundStyle(inkSoft)
            timeline(prayer: prayer, azan: azan, firstCall: firstCall)
            janazahLine
        case .waiting(_, let azan, let earliest, let latest, let nearly):
            let highLeft = HaramJamaah.minutesLeft(latest, from: now)
            let lowLeft = HaramJamaah.minutesLeft(earliest, from: now)
            let g = HaramJamaah.gap(phaseP(phase))
            Text(now >= earliest || nearly
                 ? W("haram.upTo", ["to": highLeft])
                 : W("haram.minLeft", ["from": lowLeft, "to": highLeft]))
                .font(.system(size: 40, weight: .bold).monospacedDigit()).foregroundStyle(ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(nearly ? W("haram.nearBody")
                        : W("haram.waitBody", ["low": g?.low ?? 0, "high": g?.high ?? 0]))
                .font(.subheadline).foregroundStyle(inkSoft)
            timeline(prayer: phaseP(phase), azan: azan, firstCall: phaseP(phase) == .fajr)
            janazahLine
        case .passed(let prayer, let azan, let latest):
            let tara = ramadan && prayer == .isha
            let janazahTime = tara && now <= latest.addingTimeInterval(HaramJamaah.afterGrace)
            Text(tara ? (janazahTime ? W("haram.janazahThenTaraweeh") : W("haram.taraweehNow")) : W("haram.passed"))
                .font(.system(size: 32, weight: .bold)).foregroundStyle(ink)
            Text(tara ? (janazahTime ? W("haram.janazahThenTaraweehBody") : W("haram.taraweehBody")) : W("haram.passedBody"))
                .font(.subheadline).foregroundStyle(inkSoft)
            timeline(prayer: prayer, azan: azan, firstCall: prayer == .fajr)
            janazahLine
        case .friday(let azan, let started):
            Text(started ? W("haram.fridayTitle")
                         : W("haram.azanIn", ["name": name(.dhuhr, friday: true), "time": TodayView.short(azan.timeIntervalSince(now))]))
                .font(.system(size: 32, weight: .bold)).foregroundStyle(ink)
            Text(W("haram.fridayBody")).font(.subheadline).foregroundStyle(inkSoft)
            janazahLine
        }
    }

    /// The Janazah prayer often follows the prayer. Announced, no fixed time. A button opens the short guide.
    private var janazahLine: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(W("haram.janazah")).font(.footnote).foregroundStyle(inkSoft)
                .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            Button { showGuide = true } label: {
                HStack {
                    Text(W("haram.guideLink")).font(.subheadline.weight(.semibold)).foregroundStyle(ink)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(goldText)
                }
                .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
                .background(gold.opacity(0.16), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)
    }

    /// The Qiyam line shows on Isyak only, in the last 10 nights of Ramadan.
    private func qiyamShows(_ phase: HaramJamaah.Phase) -> Bool {
        switch phase {
        case .waiting(let p, _, _, _, _): return p == .isha
        case .passed(let p, _, _): return p == .isha
        default: return false
        }
    }

    private func phaseP(_ phase: HaramJamaah.Phase) -> Prayer {
        if case .waiting(let p, _, _, _, _) = phase { return p }
        if case .passed(let p, _, _) = phase { return p }
        return .fajr
    }

    /// One look, four equal parts: tahajjud (or the lead up), azan, jamaah window, Janazah. One glowing dot.
    private func timeline(prayer: Prayer, azan: Date, firstCall: Bool) -> some View {
        let g = HaramJamaah.gap(prayer) ?? HaramJamaah.Gap(low: 15, high: 20)
        let start = azan.addingTimeInterval(-HaramJamaah.lead(prayer))
        let earliest = azan.addingTimeInterval(Double(g.low) * 60)
        let latest = azan.addingTimeInterval(Double(g.high) * 60)
        let end = latest.addingTimeInterval(HaramJamaah.afterGrace)
        let tara = ramadan && prayer == .isha
        let marks = tara ? [azan, earliest, latest, latest.addingTimeInterval(HaramJamaah.afterGrace), latest.addingTimeInterval(HaramJamaah.taraweehStay)] : [start, azan, earliest, latest, end]
        var seg = 3
        for i in 0..<4 where now < marks[i + 1] { seg = i; break }
        let cur = seg
        let frac = min(max(now.timeIntervalSince(marks[seg]) / max(marks[seg + 1].timeIntervalSince(marks[seg]), 1), 0), 1)
        let pos = (Double(seg) + frac) / 4
        let rangeText = W("haram.nodeRange", ["from": clock(earliest), "to": clock(latest)])
        let labels: [(String, String)] = tara
            ? [(W("haram.nodeAzanName"), clock(azan)), (W("haram.nodeJamaahName"), rangeText),
               (W("haram.nodeJanazah"), W("haram.nodeJanazahNote")), (W("haram.nodeTaraweeh"), W("haram.nodeAfterJanazah"))]
            : [(ramadan && prayer == .fajr ? W("haram.nodeSahur") : (firstCall ? W("haram.nodeTahajjud") : W("haram.nodeReady")), clock(start)),
               (W("haram.nodeAzanName"), clock(azan)), (W("haram.nodeJamaahName"), rangeText),
               (W("haram.nodeJanazah"), W("haram.nodeJanazahNote"))]
        return VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(inkSoft.opacity(0.16)).frame(height: 6)
                    Capsule().strokeBorder(gold.opacity(0.4), lineWidth: 1).frame(width: w * 0.25, height: 6).offset(x: w * 0.75)
                    Capsule().fill(LinearGradient(colors: [gold.opacity(0.55), gold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(w * pos, 6), height: 6)
                    ForEach(1..<4) { i in
                        Rectangle().fill(gold.opacity(0.5)).frame(width: 2, height: 12).offset(x: w * Double(i) / 4 - 1)
                    }
                    Circle().fill(Color(red: 0.95, green: 0.86, blue: 0.63)).frame(width: 12, height: 12)
                        .shadow(color: gold.opacity(0.8), radius: 6)
                        .offset(x: max(w * pos - 6, 0))
                }
                .frame(height: 12)
            }
            .frame(height: 12)
            HStack(alignment: .top, spacing: 4) {
                ForEach(0..<4) { i in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(labels[i].0).font(.caption.weight(i == cur ? .bold : .medium))
                            .foregroundStyle(i == cur ? goldText : inkSoft)
                        Text(labels[i].1).font(.caption2.monospacedDigit()).foregroundStyle(inkSoft.opacity(0.85))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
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
