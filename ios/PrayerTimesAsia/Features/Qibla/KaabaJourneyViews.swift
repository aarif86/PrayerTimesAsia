import SwiftUI
import UIKit

/*
 * Journey to the Kaaba, as on the web app (web/src/ui/KaabaJourney.tsx) and Android
 * (ui/qibla/KaabaJourney.kt). Once in a long while someone sets out for Umrah or Hajj:
 * they start the journey on the Qibla screen, tap I'm here in each new city (the app asks
 * once if they forget), and end with a card worth sharing: a drawn globe with the route,
 * never a photo. Everything stays on this phone until they share it.
 */

/// The Journey to the Kaaba sheets, opened from the Qibla screen.
enum KaabaSheet: Identifiable, Hashable {
    case start
    /// One journey: the one under way when the id is nil.
    case journey(String?)
    case past

    var id: String {
        switch self {
        case .start: "start"
        case .journey(let j): "journey-" + (j ?? "")
        case .past: "past"
        }
    }
}

extension Kaaba.Here {
    init(_ p: Place) { self.init(name: p.name, countryCode: p.countryCode, coordinates: p.coordinates) }
}

// MARK: Words

enum KaabaWords {
    static var locale: Locale { Locale(identifier: AppWords.code(AppLanguage.shared.lang)) }

    static func num(_ n: Int) -> String { n.formatted(.number.locale(locale)) }

    /// "4,330 km" far away, "about 200 m" at the end.
    static func dist(_ km: Double) -> String {
        switch Kaaba.rounded(km) {
        case .m(let m): W("kaaba.aboutM", ["n": num(m)])
        case .km(let k): W("common.km", ["n": k.formatted(.number.precision(.fractionLength(0...1)).locale(locale))])
        }
    }

    static func stopName(_ s: Kaaba.Stop) -> String {
        switch s.kind {
        case .haram: W("kaaba.haram")
        case .kaaba: W("kaaba.kaaba")
        default: s.name
        }
    }

    static func kind(_ k: Kaaba.Kind) -> String { W("kaaba.\(k.rawValue)") }

    static func dayMonth(_ d: Date) -> String { d.formatted(.dateTime.day().month(.abbreviated).locale(locale)) }

    static func monthYear(_ d: Date) -> String { d.formatted(.dateTime.month(.wide).year().locale(locale)) }

    /// Where the route is drawn from: every stop but the Kaaba itself.
    static func globeStops(_ j: Kaaba.Journey) -> [(name: String, at: Coordinates)] {
        j.stops.filter { $0.kind != .kaaba }.map { (stopName($0), $0.coordinates) }
    }
}

// MARK: The globe, drawn the same way on screen and on the share card

enum KaabaArt {
    /// Natural Earth 110m land, rounded to half a degree (public domain). Read once.
    static let land: [[Double]] = {
        guard let url = Bundle.main.url(forResource: "kaaba_land", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rings = try? JSONDecoder().decode([[Double]].self, from: data) else { return [] }
        return rings
    }()

    struct Colors {
        var halo, sea0, sea1, land, grid, been, toGo, dotStroke, city, cityHalo, country: Color
    }

    static let gold = Color(hex: 0xE2B65A)
    static let navy = Color(hex: 0x151A45)

    static func colors(dark: Bool) -> Colors {
        dark ? Colors(
            halo: gold.opacity(0.12), sea0: Color(hex: 0x2A3790), sea1: Color(hex: 0x121846), land: Color(hex: 0x3D4A98),
            grid: .white.opacity(0.07), been: gold, toGo: .white.opacity(0.6), dotStroke: gold, city: .white,
            cityHalo: Color(hex: 0x0A0E28).opacity(0.6), country: .white.opacity(0.45))
        : Colors(
            halo: Color(hex: 0xB8862A).opacity(0.12), sea0: Color(hex: 0xDFE7F7), sea1: Color(hex: 0xB9C7E6), land: Color(hex: 0xF8F6EF),
            grid: navy.opacity(0.08), been: Color(hex: 0xB8862A), toGo: navy.opacity(0.5), dotStroke: Color(hex: 0xB8862A), city: navy,
            cityHalo: .white.opacity(0.85), country: navy.opacity(0.4))
    }

    private static func path(_ pts: [KaabaGlobe.Pt], close: Bool = false) -> Path {
        var p = Path()
        for (i, q) in pts.enumerated() {
            let c = CGPoint(x: q.x, y: q.y)
            if i == 0 { p.move(to: c) } else { p.addLine(to: c) }
        }
        if close { p.closeSubpath() }
        return p
    }

    /// Draws the globe into a `size` square at the context's origin: land, a light grid, the
    /// route on the real great circle (solid where they have been, dashed where they are
    /// going), a dot and a name at each stop, a few country names and the Ka'bah.
    static func draw(_ ctx: GraphicsContext, size: CGFloat, stops: [(name: String, at: Coordinates)], arrived: Bool,
                     col: Colors, countries: Bool = true) {
        let s = Double(size)
        let u = size / 300 // the web draws at about 300 pt: line widths scale from there
        let v = KaabaGlobe.viewFor(stops.map(\.at), size: s)
        let cx = CGFloat(v.cx), cy = CGFloat(v.cy), r = CGFloat(v.r)
        let disc = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))

        ctx.fill(Path(ellipseIn: CGRect(x: cx - r - 6 * u, y: cy - r - 6 * u, width: 2 * (r + 6 * u), height: 2 * (r + 6 * u))),
                 with: .color(col.halo))
        // The sea: lit from the upper left, as the web's radial gradient.
        ctx.fill(disc, with: .radialGradient(Gradient(colors: [col.sea0, col.sea1]),
                                             center: CGPoint(x: cx - 0.24 * r, y: cy - 0.36 * r), startRadius: 0, endRadius: 1.5 * r))

        var g = ctx
        g.clip(to: disc)
        let thin = StrokeStyle(lineWidth: max(1, u), lineCap: .round, lineJoin: .round)
        for line in KaabaGlobe.grid(v) { g.stroke(path(line), with: .color(col.grid), style: thin) }
        var landPath = Path()
        for ring in KaabaGlobe.land(v, rings: land) { landPath.addPath(path(ring, close: true)) }
        g.fill(landPath, with: .color(col.land), style: FillStyle(eoFill: true))

        let route = KaabaGlobe.route(v, stops: stops.map(\.at), arrived: arrived)
        for line in route.toGo {
            g.stroke(path(line), with: .color(col.toGo),
                     style: StrokeStyle(lineWidth: 2.2 * u, lineCap: .round, lineJoin: .round, dash: [5 * u, 6 * u]))
        }
        for line in route.been {
            g.stroke(path(line), with: .color(col.been), style: StrokeStyle(lineWidth: 3.5 * u, lineCap: .round, lineJoin: .round))
        }

        // Names: the Ka'bah mark stays clear, then stops, then countries where there is room.
        let k = KaabaGlobe.project(v, Geo.kaaba)
        var labels = KaabaGlobe.Labels(v: v, size: s)
        labels.reserve(k.x - s / 30, k.y + s / 30, s / 15, s / 15)
        let fs = size / 26
        let far = CGSize(width: size, height: size)
        var names: [(GraphicsContext.ResolvedText, GraphicsContext.ResolvedText, CGPoint)] = []
        for stop in stops {
            let p = KaabaGlobe.project(v, stop.at)
            let text = g.resolve(Text(stop.name).font(.system(size: fs, weight: .bold)).foregroundColor(col.city))
            let w = Double(text.measure(in: far).width)
            let left = p.x > v.cx
            let x = left ? p.x - 8 * Double(u) - w : p.x + 8 * Double(u)
            let y = p.y + Double(fs) * 0.35
            if labels.fits(x, y, w, Double(fs)) {
                let halo = g.resolve(Text(stop.name).font(.system(size: fs, weight: .bold)).foregroundColor(col.cityHalo))
                names.append((text, halo, CGPoint(x: x, y: y)))
            }
        }
        if countries && !land.isEmpty {
            let cfs = size / 34
            var shown = 0
            for (code, la, lo) in KaabaGlobe.countryLabels where shown < 8 {
                let p = KaabaGlobe.project(v, lon: lo, lat: la)
                if p.front < 0.45 { continue }
                let name = (KaabaWords.locale.localizedString(forRegionCode: code) ?? code).uppercased(with: KaabaWords.locale)
                let text = g.resolve(Text(name).font(.system(size: cfs, weight: .bold)).tracking(cfs * 0.08).foregroundColor(col.country))
                let w = Double(text.measure(in: far).width)
                let x = p.x - w / 2, y = p.y + Double(cfs) * 0.35
                if labels.fits(x, y, w, Double(cfs)) {
                    g.draw(text, at: CGPoint(x: x, y: y), anchor: .bottomLeading)
                    shown += 1
                }
            }
        }

        let dot = size / 70
        for stop in stops {
            let p = KaabaGlobe.project(v, stop.at)
            let ring = Path(ellipseIn: CGRect(x: CGFloat(p.x) - dot, y: CGFloat(p.y) - dot, width: 2 * dot, height: 2 * dot))
            g.fill(ring, with: .color(.white))
            g.stroke(ring, with: .color(col.dotStroke), lineWidth: 2.5 * u)
        }
        let h = 1.2 * u
        let around: [(CGFloat, CGFloat)] = [(-h, 0), (h, 0), (0, -h), (0, h), (-h, -h), (h, h), (-h, h), (h, -h)]
        for (text, halo, at) in names {
            for (dx, dy) in around {
                g.draw(halo, at: CGPoint(x: at.x + dx, y: at.y + dy), anchor: .bottomLeading)
            }
            g.draw(text, at: at, anchor: .bottomLeading)
        }

        // The Ka'bah: a black cube with its gold band.
        let half = size / 44
        let box = CGRect(x: CGFloat(k.x) - half, y: CGFloat(k.y) - half, width: 2 * half, height: 2 * half)
        let cube = Path(roundedRect: box, cornerRadius: size / 160)
        g.fill(cube, with: .color(Color(hex: 0x111111)))
        g.stroke(cube, with: .color(.white), lineWidth: max(1, u * 0.8))
        g.fill(Path(CGRect(x: box.minX, y: CGFloat(k.y) - size / 120, width: box.width, height: size / 110)), with: .color(gold))
    }
}

/// The globe on screen: a square up to 320 points wide.
struct KaabaGlobeView: View {
    let stops: [(name: String, at: Coordinates)]
    let arrived: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { ctx, box in
            KaabaArt.draw(ctx, size: min(box.width, box.height), stops: stops, arrived: arrived, col: KaabaArt.colors(dark: scheme == .dark))
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 320)
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel(W("kaaba.globe"))
    }
}

/// A drawn card, 1080 by 1350: the globe with the route, the distance and a few numbers. No photos, no names of people.
struct KaabaShareCard: View {
    let journey: Kaaba.Journey
    let now: Double

    var body: some View {
        let j = journey
        let sum = Kaaba.summary(j, now: now)
        let from = KaabaWords.stopName(j.stops[0])
        VStack(spacing: 0) {
            line(W("kaaba.title"), size: 64, weight: .bold, color: KaabaArt.gold).padding(.top, 64)
            line(W("kaaba.cardFrom", ["place": from, "month": KaabaWords.monthYear(j.startDate)]), size: 36, weight: .medium, color: .white.opacity(0.8))
                .padding(.top, 14)
            Canvas { ctx, box in
                KaabaArt.draw(ctx, size: box.width, stops: KaabaWords.globeStops(j), arrived: j.arrived,
                              col: KaabaArt.colors(dark: true), countries: false)
            }
            .frame(width: 780, height: 780)
            .padding(.top, 30)
            if j.arrived {
                line(W("kaaba.arrived"), size: 76, weight: .bold, color: KaabaArt.gold).padding(.top, 20)
                line(W("kaaba.fromPlace", ["dist": KaabaWords.dist(sum.travelledKm), "place": from]), size: 38, weight: .medium, color: .white)
                    .padding(.top, 8)
            } else {
                line(KaabaWords.dist(j.last.km), size: 84, weight: .bold, color: .white).padding(.top, 20)
                line(W("kaaba.toTheKaaba"), size: 38, weight: .medium, color: .white.opacity(0.8)).padding(.top, 4)
            }
            line([
                "\(KaabaWords.num(sum.stops)) \(W("kaaba.statStops"))",
                "\(KaabaWords.num(sum.qiblaTurned))° \(W("kaaba.statTurned"))",
                "\(KaabaWords.num(sum.days)) \(W("kaaba.statDays"))",
            ].joined(separator: "  ·  "), size: 32, weight: .medium, color: .white.opacity(0.7)).padding(.top, 20)
            Spacer(minLength: 0)
            line("Prayer Times Asia · prayertimes.asia", size: 28, weight: .medium, color: .white.opacity(0.55)).padding(.bottom, 36)
        }
        .frame(width: 1080, height: 1350)
        .background(LinearGradient(colors: [KaabaArt.navy, Color(hex: 0x0A0D2A)], startPoint: .top, endPoint: .bottom))
        .environment(\.colorScheme, .dark)
    }

    /// Long words in some languages shrink to fit rather than run off the card.
    private func line(_ s: String, size: CGFloat, weight: Font.Weight, color: Color) -> some View {
        Text(s).font(.system(size: size, weight: weight)).foregroundStyle(color)
            .lineLimit(1).minimumScaleFactor(0.4).padding(.horizontal, 40)
    }

    @MainActor
    static func picture(_ j: Kaaba.Journey, now: Double) -> UIImage? {
        let r = ImageRenderer(content: KaabaShareCard(journey: j, now: now))
        r.scale = 1
        return r.uiImage
    }
}

/// A thin progress line.
private struct KaabaBar: View {
    var value: Double
    var track: Color
    var fill: Color

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width: g.size.width * min(1, max(0, value)))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

// MARK: On the Qibla screen

/// One quiet card under the compass: start a journey, or see the one under way.
struct KaabaEntry: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look

    var body: some View {
        let p = look.palette
        if let j = model.kaabaJourney {
            Button { model.kaabaSheet = .journey(nil) } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(W("kaaba.title")).font(.headline).foregroundStyle(p.tx)
                        Text(W("kaaba.underWay", ["dist": KaabaWords.dist(j.last.km), "place": KaabaWords.stopName(j.last)]))
                            .font(.subheadline).foregroundStyle(p.tx2).multilineTextAlignment(.leading)
                        KaabaBar(value: Kaaba.progress(j), track: p.stroke, fill: p.accent).padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)).foregroundStyle(p.tx2).accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .lookCard()
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text(W("kaaba.title")).font(.headline).foregroundStyle(p.tx).accessibilityAddTraits(.isHeader)
                Text(W("kaaba.question")).font(.subheadline).foregroundStyle(p.tx2)
                Button { model.kaabaSheet = .start } label: {
                    Text(W("kaaba.start")).font(.headline).foregroundStyle(p.onBtn)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(RoundedRectangle(cornerRadius: p.radius + 8, style: .continuous).fill(p.btn))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                if !model.prefs.kaabaJourneys.isEmpty {
                    Button { model.kaabaSheet = .past } label: {
                        Text(W("kaaba.mine")).font(.subheadline.weight(.semibold)).foregroundStyle(p.actx)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
            }
            .lookCard()
        }
    }
}

/// Asked once in a new country, and once on arriving in Makkah, when the app opens there. On the Qibla and Prayer screens.
struct KaabaAskCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look

    var body: some View {
        if let here = model.kaabaAsk, model.kaabaJourney != nil {
            let p = look.palette
            VStack(alignment: .leading, spacing: 4) {
                Text(W("kaaba.welcome", ["place": here.name])).font(.headline).foregroundStyle(p.tx)
                Text(W("kaaba.askLine", ["dist": KaabaWords.dist(Geo.distanceKm(here.coordinates, Geo.kaaba))]))
                    .font(.subheadline).foregroundStyle(p.tx2).fixedSize(horizontal: false, vertical: true)
                Button {
                    model.markKaabaHere()
                    model.kaabaSheet = .journey(nil)
                } label: {
                    Text(W("kaaba.markStop")).font(.headline).foregroundStyle(p.onBtn)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(RoundedRectangle(cornerRadius: p.radius + 8, style: .continuous).fill(p.btn))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                Button { model.dismissKaabaAsk() } label: {
                    Text(W("common.notNow")).font(.subheadline.weight(.semibold)).foregroundStyle(p.tx2)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            .lookCard()
        }
    }
}

// MARK: Sheets

/// Opens the right sheet for `model.kaabaSheet`, with a Done button.
struct KaabaSheetView: View {
    @Environment(AppModel.self) private var model
    let sheet: KaabaSheet

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    switch sheet {
                    case .start: KaabaStartPage()
                    case .journey(let id): KaabaJourneyPage(id: id)
                    case .past: KaabaListPage()
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .navigationTitle(sheet == .past ? W("kaaba.mine") : W("kaaba.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(W("common.done")) { model.kaabaSheet = nil } } }
        }
    }
}

/// The big number: the km to go, or "You've arrived".
private struct KaabaBig: View {
    var text: String
    var small: String
    var gold = false

    var body: some View {
        VStack(spacing: 4) {
            Text(text).font(Theme.display(40, .heavy)).monospacedDigit()
                .foregroundStyle(gold ? Theme.gold : Color.primary)
                .multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(2)
            Text(small).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }
}

/// The sheet's main button.
private struct KaabaMainButton: View {
    var title: String
    var icon: String?
    var enabled = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                if let icon { Image(systemName: icon) }
            }
            .frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!enabled)
    }
}

/// A plain row button (share, undo, end).
private struct KaabaRowButton: View {
    var title: String
    var icon: String?
    var danger = false
    var action: () -> Void

    var body: some View {
        Button(role: danger ? .destructive : nil, action: action) {
            Label {
                Text(title).fontWeight(.semibold)
            } icon: {
                if let icon { Image(systemName: icon) }
            }
            .frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
}

private struct KaabaFoot: View {
    var text: String
    var body: some View {
        Text(text).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top, 6)
    }
}

private struct KaabaStartPage: View {
    @Environment(AppModel.self) private var model
    @State private var kind: Kaaba.Kind = .umrah

    var body: some View {
        let here = model.activePlace
        if let here {
            KaabaGlobeView(stops: [(here.name, here.coordinates)], arrived: false)
            KaabaBig(text: KaabaWords.dist(Geo.distanceKm(here.coordinates, Geo.kaaba)), small: W("kaaba.toTheKaaba"))
        }
        // Umrah, Hajj or a visit: three choices side by side.
        Picker(W("kaaba.title"), selection: $kind) {
            ForEach(Kaaba.Kind.allCases, id: \.self) { Text(KaabaWords.kind($0)).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(.top, 6)
        if let here {
            Text(W("kaaba.startingFrom", ["place": here.name])).font(.subheadline).foregroundStyle(.secondary)
        }
        KaabaMainButton(title: W("kaaba.startNow"), enabled: here != nil) {
            model.startKaabaJourney(kind)
            model.kaabaSheet = .journey(nil)
        }
        Button(W("common.notNow")) { model.kaabaSheet = nil }
            .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            .frame(minHeight: 44)
        KaabaFoot(text: W("kaaba.private"))
    }
}

private struct KaabaJourneyPage: View {
    @Environment(AppModel.self) private var model
    let id: String?
    @State private var ending = false
    @State private var sharing: UIImage?

    var body: some View {
        let all = model.prefs.kaabaJourneys
        if let j = id.flatMap({ i in all.first(where: { $0.id == i }) }) ?? model.kaabaJourney ?? all.first {
            content(j, all: all)
        }
    }

    @ViewBuilder
    private func content(_ j: Kaaba.Journey, all: [Kaaba.Journey]) -> some View {
        let now = Kaaba.millis(.now)
        let done = j.doneAt != nil
        let sum = Kaaba.summary(j, now: now)
        let act = (!done ? model.activePlace : nil).map { Kaaba.hereAction(j, Kaaba.Here($0)) } ?? .same
        let from = KaabaWords.stopName(j.stops[0])
        KaabaGlobeView(stops: KaabaWords.globeStops(j), arrived: j.arrived)
        if j.arrived {
            KaabaBig(text: W("kaaba.arrived"), small: W("kaaba.fromPlace", ["dist": KaabaWords.dist(sum.travelledKm), "place": from]), gold: true)
        } else {
            KaabaBig(text: KaabaWords.dist(j.last.km),
                     small: done ? W("kaaba.fromPlace", ["dist": KaabaWords.dist(sum.travelledKm), "place": from]) : W("kaaba.toTheKaaba"))
        }
        Text(W("kaaba.kindDay", ["kind": KaabaWords.kind(j.kind), "n": KaabaWords.num(sum.days)]))
            .font(.subheadline).foregroundStyle(.secondary)
        if !done {
            KaabaBar(value: Kaaba.progress(j), track: Color.primary.opacity(0.1), fill: Theme.gold)
        }

        if done {
            HStack(spacing: 0) {
                stat(KaabaWords.num(sum.stops), W("kaaba.statStops"))
                stat("\(KaabaWords.num(sum.qiblaTurned))°", W("kaaba.statTurned"))
                stat(KaabaWords.num(sum.days), W("kaaba.statDays"))
            }
            .padding(.vertical, 12)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }

        // The stops, joined by a dot each.
        VStack(spacing: 0) {
            ForEach(Array(j.stops.enumerated()), id: \.offset) { i, st in
                HStack(spacing: 12) {
                    ZStack {
                        if i == j.stops.count - 1 { Circle().fill(Theme.gold.opacity(0.3)).frame(width: 20, height: 20) }
                        Circle().fill(Theme.gold).frame(width: 12, height: 12)
                    }
                    .frame(width: 20)
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(KaabaWords.stopName(st)).font(.body.weight(.semibold))
                        Text(KaabaWords.dayMonth(st.date)).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if st.kind != .kaaba {
                        Text(KaabaWords.dist(st.km)).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                .frame(minHeight: 48)
                .accessibilityElement(children: .combine)
            }
        }

        if !done && j.stops.count == 1 {
            VStack(alignment: .leading, spacing: 4) {
                Text(W("kaaba.tipTitle")).font(.subheadline.weight(.semibold))
                Text(W("kaaba.tipLine")).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }

        if !done {
            let label = act == .haram ? "kaaba.atHaram" : act == .kaaba ? "kaaba.seeKaaba" : "kaaba.imHere"
            KaabaMainButton(title: W(label), icon: "mappin.and.ellipse", enabled: act != .same) { model.markKaabaHere() }
            if act == .same && j.stops.count > 1 {
                Text(W("kaaba.markedHere")).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }

        let share = { sharing = KaabaShareCard.picture(j, now: now) }
        if done {
            KaabaMainButton(title: W("kaaba.shareCard"), icon: "square.and.arrow.up", action: share)
        } else {
            KaabaRowButton(title: W("kaaba.shareCard"), icon: "square.and.arrow.up", action: share)
        }
        if j.stops.count > 1 && (!done || j.id == all.first?.id) {
            KaabaRowButton(title: W("kaaba.undo"), icon: "arrow.uturn.backward") { model.undoKaabaStop() }
        }
        if !done {
            if ending {
                KaabaRowButton(title: W("kaaba.end"), danger: true) { model.endKaabaJourney(); ending = false }
                Button(W("common.notNow")) { ending = false }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).frame(minHeight: 44)
            } else {
                KaabaRowButton(title: W("kaaba.end"), danger: true) { ending = true }
            }
        }
        if all.count > 1 {
            Button(W("kaaba.mine")) { model.kaabaSheet = .past }
                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
        KaabaFoot(text: W("kaaba.private") + " " + W("kaaba.honest"))
            .sheet(isPresented: Binding(get: { sharing != nil }, set: { if !$0 { sharing = nil } })) {
                if let sharing {
                    ActivityView(items: [sharing, W("kaaba.title") + " · prayertimes.asia"])
                        .presentationDetents([.medium, .large])
                }
            }
    }

    private func stat(_ n: String, _ word: String) -> some View {
        VStack(spacing: 2) {
            Text(n).font(.title3.weight(.bold)).monospacedDigit()
            Text(word).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct KaabaListPage: View {
    @Environment(AppModel.self) private var model
    @State private var deleting: String?
    @State private var sharing: UIImage?

    var body: some View {
        let now = Kaaba.millis(.now)
        VStack(spacing: 0) {
            ForEach(model.prefs.kaabaJourneys) { j in
                let sum = Kaaba.summary(j, now: now)
                HStack(spacing: 4) {
                    Button { model.kaabaSheet = .journey(j.id) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(KaabaWords.kind(j.kind)), \(KaabaWords.monthYear(j.startDate))").font(.body.weight(.semibold))
                            Text(j.arrived
                                 ? W("kaaba.fromPlace", ["dist": KaabaWords.dist(sum.travelledKm), "place": KaabaWords.stopName(j.stops[0])])
                                 : W("kaaba.underWay", ["dist": KaabaWords.dist(j.last.km), "place": KaabaWords.stopName(j.last)]))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button { sharing = KaabaShareCard.picture(j, now: now) } label: {
                        Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(W("kaaba.shareCard"))
                    if deleting == j.id {
                        Button(W("kaaba.delete"), role: .destructive) { model.deleteKaabaJourney(j.id); deleting = nil }
                            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    } else {
                        Button { deleting = j.id } label: {
                            Image(systemName: "trash").foregroundStyle(.secondary).frame(width: 44, height: 44)
                        }
                        .accessibilityLabel(W("kaaba.delete"))
                    }
                }
                .padding(.leading, 14).padding(.trailing, 4)
            }
        }
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.top, 8)
        if model.kaabaJourney == nil {
            KaabaMainButton(title: W("kaaba.startNew")) { model.kaabaSheet = .start }
        }
        KaabaFoot(text: W("kaaba.private"))
            .sheet(isPresented: Binding(get: { sharing != nil }, set: { if !$0 { sharing = nil } })) {
                if let sharing {
                    ActivityView(items: [sharing, W("kaaba.title") + " · prayertimes.asia"])
                        .presentationDetents([.medium, .large])
                }
            }
    }
}
