import SwiftUI

/// "Catch the jamaah" card, shown only while the phone is in the Masjidil Haram,
/// Masjid Nabawi or Masjid Quba area. Says how long until the usual start of jamaah after the azan.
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
           let phase = HaramJamaah.phase(now: now, times: day.times, site: site, isFriday: isFridayHere, ramadan: ramadan) {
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
                Text(W(site.titleKey))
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
            content(phase, site: site)
            if site != .quba, ramadan, model.hijri(of: now).day >= 21, qiyamShows(phase) {
                Text(W("haram.qiyam")).font(.footnote).foregroundStyle(inkSoft)
                    .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            Text(W(site == .quba ? "haram.estimateQuba" : "haram.estimate")).font(.caption2).foregroundStyle(inkSoft.opacity(0.85)).padding(.horizontal, 2).padding(.top, 4)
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

    /// The Ka'bah (the same mark as the Qibla compass) for Makkah, the green dome for Madinah, the white dome for Quba, in a gold ringed badge.
    @ViewBuilder
    private func siteMark(_ site: HaramJamaah.Site) -> some View {
        ZStack {
            Circle().fill(gold.opacity(scheme == .dark ? 0.16 : 0.22))
            switch site {
            case .makkah: KaabaMark(s: 18)
            case .madinah: NabawiDomeMark(s: 22)
            case .quba: QubaMark(s: 34)
            }
            Circle().strokeBorder(gold.opacity(0.8), lineWidth: 1)
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func content(_ phase: HaramJamaah.Phase, site: HaramJamaah.Site) -> some View {
        switch phase {
        case .beforeAzan(let prayer, let azan, let firstCall):
            let g = HaramJamaah.gap(prayer, at: site, ramadan: ramadan) ?? HaramJamaah.Gap(low: 14, high: 20)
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
            let usual: String = g.single ? W("haram.oneBefore", ["n": g.low]) : W("haram.beforeBody", ["low": g.low, "high": g.high])
            Text(sahur ? W("haram.sahurBody", ["imsak": clock(imsak), "name": name(prayer), "azan": clock(azan)])
                       : (firstCall && !ramadan ? W("haram.tahajjudBody") : usual))
                .font(.subheadline).foregroundStyle(inkSoft)
            timeline(prayer, azan: azan, site: site)
            lineBelow(site)
        case .waiting(let prayer, let azan, let earliest, let latest, let nearly):
            let highLeft = HaramJamaah.minutesLeft(latest, from: now)
            let lowLeft = HaramJamaah.minutesLeft(earliest, from: now)
            let g = HaramJamaah.gap(prayer, at: site, ramadan: ramadan) ?? HaramJamaah.Gap(low: 14, high: 20)
            let range: String = now >= earliest || nearly ? W("haram.upTo", ["to": highLeft]) : W("haram.minLeft", ["from": lowLeft, "to": highLeft])
            let usual: String = g.single ? W("haram.oneWait", ["n": g.low]) : W("haram.waitBody", ["low": g.low, "high": g.high])
            Text(g.single ? W("haram.oneLeft", ["n": highLeft]) : range)
                .font(.system(size: 40, weight: .bold).monospacedDigit()).foregroundStyle(ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(nearly ? W("haram.nearBody") : usual)
                .font(.subheadline).foregroundStyle(inkSoft)
            timeline(prayer, azan: azan, site: site)
            lineBelow(site)
        case .passed(let prayer, let azan, let latest):
            let words = HaramJamaah.passedKeys(prayer, latest: latest, now: now, at: site, ramadan: ramadan)
            Text(W(words.title)).font(.system(size: 32, weight: .bold)).foregroundStyle(ink)
            Text(W(words.body)).font(.subheadline).foregroundStyle(inkSoft)
            timeline(prayer, azan: azan, site: site)
            lineBelow(site)
        case .friday(let azan, let part):
            let jumaat = name(.dhuhr, friday: true)
            switch part {
            case .before:
                fridayWords(W("haram.azanIn", ["name": jumaat, "time": TodayView.short(azan.timeIntervalSince(now))]), W("haram.fridayBefore"))
            case .azan: fridayWords(W("haram.fridayAzan"), W("haram.fridayAzanBody"))
            case .khutbah: fridayWords(W("haram.fridayKhutbah"), W("haram.fridayKhutbahBody", ["name": jumaat]))
            }
            timeline(HaramJamaah.fridayLine(azan: azan, at: site), prayer: .dhuhr, site: site)
            lineBelow(site)
        }
    }

    @ViewBuilder
    private func fridayWords(_ big: String, _ body: String) -> some View {
        Text(big).font(.system(size: 40, weight: .bold).monospacedDigit()).foregroundStyle(ink)
            .minimumScaleFactor(0.6).lineLimit(1)
        Text(body).font(.subheadline).foregroundStyle(inkSoft)
    }

    /// The Janazah line, or at Masjid Quba (no Janazah prayer there) the reward of praying in it.
    @ViewBuilder
    private func lineBelow(_ site: HaramJamaah.Site) -> some View {
        if site == .quba {
            VStack(alignment: .leading, spacing: 4) {
                Text(W("haram.qubaNote")).font(.footnote).foregroundStyle(inkSoft)
                Text(W("haram.qubaSource")).font(.caption2).foregroundStyle(inkSoft.opacity(0.85))
            }
            .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.top, 8)
        } else {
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

    private func timeline(_ prayer: Prayer, azan: Date, site: HaramJamaah.Site) -> some View {
        timeline(HaramJamaah.line(prayer, azan: azan, at: site, ramadan: ramadan), prayer: prayer, site: site)
    }

    /// One look in every state: equal parts, one glowing dot. The parts come from Core/HaramJamaah.swift.
    private func timeline(_ line: HaramJamaah.Line, prayer: Prayer, site: HaramJamaah.Site) -> some View {
        let (cur, pos) = line.position(now)
        let count = line.steps.count
        let part = 1 / Double(count)
        let labels = line.labels(prayer, at: site, ramadan: ramadan, friday: name(.dhuhr, friday: true), clock: { self.clock($0) })
        return VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(inkSoft.opacity(0.16)).frame(height: 6)
                    if line.steps.last != .iqamah {
                        Capsule().strokeBorder(gold.opacity(0.4), lineWidth: 1).frame(width: w * part, height: 6).offset(x: w * (1 - part))
                    }
                    Capsule().fill(LinearGradient(colors: [gold.opacity(0.55), gold], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(w * pos, 6), height: 6)
                    ForEach(1..<count, id: \.self) { i in
                        Rectangle().fill(gold.opacity(0.5)).frame(width: 2, height: 12).offset(x: w * Double(i) * part - 1)
                    }
                    Circle().fill(Color(red: 0.95, green: 0.86, blue: 0.63)).frame(width: 12, height: 12)
                        .shadow(color: gold.opacity(0.8), radius: 6)
                        .offset(x: max(w * pos - 6, 0))
                }
                .frame(height: 12)
            }
            .frame(height: 12)
            HStack(alignment: .top, spacing: 4) {
                ForEach(0..<count, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(labels[i].name).font(.caption.weight(i == cur ? .bold : .medium))
                            .foregroundStyle(i == cur ? goldText : inkSoft)
                        Text(labels[i].note).font(.caption2.monospacedDigit()).foregroundStyle(inkSoft.opacity(0.85))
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

/// Masjid Quba: the white ribbed dome, white minarets and stepped wall. A plain mark, checked against photos.
/// Drawn on a 40 by 40 grid, the same shapes as web/src/ui/HaramJamaah.tsx.
struct QubaMark: View {
    let s: CGFloat

    private static let white = Color.white
    private static let sideDome = Color(red: 0.914, green: 0.937, blue: 0.973)
    private static let rib = Color(red: 0.725, green: 0.780, blue: 0.863)
    private static let wall = Color(red: 0.969, green: 0.953, blue: 0.910)
    private static let ground = Color(red: 0.863, green: 0.796, blue: 0.627)
    private static let door = Color(red: 0.541, green: 0.478, blue: 0.333)
    private static let gold = Color(red: 0.886, green: 0.714, blue: 0.353)

    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / 40, y: size.height / 40)
            for flip in [false, true] {
                ctx.fill(Path { p in
                    let xs: [(CGFloat, CGFloat)] = [(6.4, 31), (6.4, 14.6), (5.9, 14.6), (5.9, 13.5), (6.6, 13.5), (6.6, 11.2), (8, 8),
                                                    (9.4, 11.2), (9.4, 13.5), (10.1, 13.5), (10.1, 14.6), (9.6, 14.6), (9.6, 31)]
                    p.addLines(xs.map { CGPoint(x: flip ? 40 - $0.0 : $0.0, y: $0.1) })
                    p.closeSubpath()
                }, with: .color(Self.white))
            }
            for x in [14.5, 25.5] {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 3.6, y: 21.2, width: 7.2, height: 7.6)), with: .color(Self.sideDome))
            }
            ctx.fill(Path { p in
                p.move(to: CGPoint(x: 12.9, y: 24.6))
                p.addCurve(to: CGPoint(x: 20, y: 15.2), control1: CGPoint(x: 12.3, y: 19.7), control2: CGPoint(x: 15.5, y: 16.3))
                p.addCurve(to: CGPoint(x: 27.1, y: 24.6), control1: CGPoint(x: 24.5, y: 16.3), control2: CGPoint(x: 27.7, y: 19.7))
                p.closeSubpath()
            }, with: .color(Self.white))
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 20, y: 15.6)); p.addLine(to: CGPoint(x: 20, y: 24.5))
                p.move(to: CGPoint(x: 19.3, y: 15.9))
                p.addCurve(to: CGPoint(x: 16.4, y: 24.5), control1: CGPoint(x: 17.2, y: 17.9), control2: CGPoint(x: 16.3, y: 20.9))
                p.move(to: CGPoint(x: 20.7, y: 15.9))
                p.addCurve(to: CGPoint(x: 23.6, y: 24.5), control1: CGPoint(x: 22.8, y: 17.9), control2: CGPoint(x: 23.7, y: 20.9))
            }, with: .color(Self.rib), lineWidth: 0.7)
            ctx.fill(Path(roundedRect: CGRect(x: 19.5, y: 11.6, width: 1, height: 4), cornerRadius: 0.5), with: .color(Self.gold))
            ctx.fill(Path { p in
                p.addRect(CGRect(x: 4, y: 25.4, width: 32, height: 8.6))
                for i in 0..<10 { p.addRect(CGRect(x: 5.6 + 3.2 * Double(i), y: 24.4, width: 1.6, height: 1.1)) }
            }, with: .color(Self.wall))
            ctx.fill(Path(CGRect(x: 0, y: 33.8, width: 40, height: 7)), with: .color(Self.ground))
            for (x, w, h) in [(20.0, 4.0, 5.6), (13.1, 2.6, 3.7), (26.9, 2.6, 3.7)] {
                ctx.fill(Path { p in
                    p.addArc(center: CGPoint(x: x, y: 34 - h + w / 2), radius: w / 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                    p.addLine(to: CGPoint(x: x + w / 2, y: 34)); p.addLine(to: CGPoint(x: x - w / 2, y: 34))
                    p.closeSubpath()
                }, with: .color(Self.door))
            }
        }
        .frame(width: s, height: s)
        .background(Color(red: 0.498, green: 0.612, blue: 0.769))
        .clipShape(Circle())
    }
}
