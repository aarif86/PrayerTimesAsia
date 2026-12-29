import Foundation

/// Journey to the Kaaba: a tracker for Umrah, Hajj or a visit. The person taps
/// "I'm here" at each stop (home, a transit city, Jeddah, Masjid al-Haram) and the
/// app keeps how far each stop was from the Kaaba. Nothing tracks in the background
/// and nothing leaves the phone. Same rules as the web app (web/src/core/kaabaJourney.ts)
/// and Android (core/.../KaabaJourney.kt). Pure maths here; AppModel keeps the list.
enum Kaaba {
    enum Kind: String, Codable, CaseIterable, Sendable { case umrah, hajj, visit }

    enum StopKind: String, Codable, Sendable { case start, stop, haram, kaaba }

    struct Stop: Codable, Hashable, Sendable {
        var kind: StopKind
        /// The place's name as the app showed it when the stop was marked.
        var name: String
        var countryCode: String?
        var coordinates: Coordinates
        /// When the stop was marked, milliseconds since 1970 (as the web and Android keep it).
        var at: Double
        /// Kilometres to the Kaaba from this stop, kept at full precision.
        var km: Double

        var date: Date { Date(timeIntervalSince1970: at / 1000) }
    }

    struct Journey: Codable, Hashable, Identifiable, Sendable {
        var id: String
        var kind: Kind
        var startedAt: Double
        var stops: [Stop]
        /// Set when the person marks the Kaaba, or ends the journey.
        var doneAt: Double?
        /// Countries the app already asked about, so it asks once per country.
        var asked: [String] = []

        var last: Stop { stops[stops.count - 1] }
        var isActive: Bool { doneAt == nil }
        /// The last stop is the Kaaba itself.
        var arrived: Bool { last.kind == .kaaba }
        var startDate: Date { Date(timeIntervalSince1970: startedAt / 1000) }
    }

    /// Where the person is now: the app's place, its name as shown.
    struct Here: Sendable {
        var name: String
        var countryCode: String?
        var coordinates: Coordinates
    }

    /// Inside this distance of the Kaaba the stop is Masjid al-Haram and the next tap is the Kaaba.
    static let haramKm = 1.5
    /// A tap closer than this to the last stop changes nothing (same city twice).
    private static let samePlaceKm = 25.0
    /// In Makkah, arriving in the city is a stop of its own before the Haram.
    private static let makkahKm = 30.0

    static func millis(_ d: Date) -> Double { (d.timeIntervalSince1970 * 1000).rounded() }

    static func start(_ kind: Kind, from: Here, now: Double, id: String? = nil) -> Journey {
        Journey(id: id ?? "j" + String(Int64(now), radix: 36), kind: kind, startedAt: now,
                stops: [stop(at: from, kind: .start, now: now)], doneAt: nil,
                asked: from.countryCode.map { [$0] } ?? [])
    }

    private static func stop(at p: Here, kind: StopKind, now: Double) -> Stop {
        Stop(kind: kind, name: p.name, countryCode: p.countryCode, coordinates: p.coordinates,
             at: now, km: Geo.distanceKm(p.coordinates, Geo.kaaba))
    }

    /// What "I'm here" would do now: a new stop, the Haram, nothing (same place), or the Kaaba itself.
    enum Action { case stop, haram, same, kaaba }

    static func hereAction(_ j: Journey, _ here: Here) -> Action {
        let last = j.last
        if last.kind == .haram { return .kaaba }
        let km = Geo.distanceKm(here.coordinates, Geo.kaaba)
        if km <= haramKm { return .haram }
        let moved = Geo.distanceKm(here.coordinates, last.coordinates)
        if moved < samePlaceKm && !(km <= makkahKm && last.km > makkahKm) { return .same }
        return .stop
    }

    /// Marks where the person is. Returns a new journey.
    static func markHere(_ j: Journey, _ here: Here, now: Double) -> Journey {
        guard j.isActive else { return j }
        let act = hereAction(j, here)
        if act == .same { return j }
        var out = j
        if let code = here.countryCode, !out.asked.contains(code) { out.asked.append(code) }
        if act == .kaaba {
            out.doneAt = now
            out.stops.append(Stop(kind: .kaaba, name: "", countryCode: "SA", coordinates: Geo.kaaba, at: now, km: 0))
            return out
        }
        out.stops.append(stop(at: here, kind: act == .haram ? .haram : .stop, now: now))
        return out
    }

    /// Takes back the last stop, if it is not the start.
    static func undoLast(_ j: Journey) -> Journey {
        guard j.stops.count > 1 else { return j }
        var out = j
        out.doneAt = nil
        out.stops.removeLast()
        return out
    }

    /// A journey with no new stop for this long is treated as over (people forget to end it).
    private static let staleDays = 7.0

    /// Has this journey quietly finished? True when the last stop is more than a week old,
    /// or when the person is back in the country they started in after being somewhere else.
    static func shouldEnd(_ j: Journey?, _ here: Here, now: Double) -> Bool {
        guard let j, j.isActive else { return false }
        if now - j.last.at > staleDays * 86_400_000 { return true }
        guard let home = j.stops.first?.countryCode else { return false }
        return here.countryCode == home && j.stops.contains { $0.countryCode != nil && $0.countryCode != home }
    }

    /// Should the app ask "Mark this stop?" when it opens here? Once per new country,
    /// and once on arriving in Makkah, never for the place already marked.
    static func shouldAsk(_ j: Journey?, _ here: Here) -> Bool {
        guard let j, j.isActive else { return false }
        let last = j.last
        if last.kind == .haram { return false }
        let km = Geo.distanceKm(here.coordinates, Geo.kaaba)
        if km <= makkahKm && last.km > makkahKm { return hereAction(j, here) != .same }
        guard let code = here.countryCode, !j.asked.contains(code) else { return false }
        return hereAction(j, here) == .stop
    }

    /// Remembers that the app asked about this country (the answer was Not now).
    static func markAsked(_ j: Journey, _ code: String?) -> Journey {
        guard let code, !j.asked.contains(code) else { return j }
        var out = j
        out.asked.append(code)
        return out
    }

    struct Summary: Equatable {
        /// Kilometres between the stops, added up along great circles.
        var travelledKm: Double
        /// How far the qibla direction swung from home to the last stop before the Haram.
        var qiblaTurned: Int
        var stops: Int
        var countries: Int
        var days: Int
    }

    static func summary(_ j: Journey, now: Double) -> Summary {
        var travelled = 0.0
        for i in j.stops.indices.dropFirst() {
            travelled += Geo.distanceKm(j.stops[i - 1].coordinates, j.stops[i].coordinates)
        }
        let away = j.stops.enumerated().filter { $0.element.kind != .kaaba && $0.element.km > 5 }
        var turned = 0.0
        if let first = away.first, let last = away.last, first.offset != last.offset {
            turned = abs(Geo.angleDelta(Geo.qiblaBearing(from: last.element.coordinates),
                                        Geo.qiblaBearing(from: first.element.coordinates)))
        }
        let end = j.doneAt ?? now
        return Summary(
            travelledKm: travelled,
            qiblaTurned: Int(turned.rounded()),
            stops: max(0, j.stops.count - 1),
            countries: Set(j.stops.compactMap(\.countryCode)).count,
            days: max(1, Int(((end - j.startedAt) / 86_400_000).rounded(.up))))
    }

    /// Honest rounding for the distance to the Kaaba: whole tens far away, whole km nearer,
    /// and "about" in metres at the end, because a phone's location is only good to tens of metres.
    enum Rounded: Equatable { case km(Double), m(Int) }

    static func rounded(_ km: Double) -> Rounded {
        if km >= 1000 { return .km((km / 10).rounded() * 10) }
        if km >= 10 { return .km(km.rounded()) }
        if km >= 1 { return .km((km * 10).rounded() / 10) }
        return .m(max(50, Int((km * 1000 / 50).rounded()) * 50))
    }

    /// Share of the way done, 0 to 1, from the first stop's distance.
    static func progress(_ j: Journey, nowKm: Double? = nil) -> Double {
        if j.doneAt != nil { return 1 }
        let start = j.stops[0].km
        let km = nowKm ?? j.last.km
        return start <= 0 ? 1 : min(1, max(0, 1 - km / start))
    }

    /// Screenshots only: a made-up Umrah from Singapore, up to `step` (start, doha, jeddah, haram, done).
    static func demo(_ step: String?, now: Double) -> [Journey] {
        let order = ["start", "doha", "jeddah", "haram", "done"]
        guard let step, let upto = order.firstIndex(of: step) else { return [] }
        let t0 = now - 2 * 86_400_000
        let places = [
            Here(name: "Singapore", countryCode: "SG", coordinates: Coordinates(latitude: 1.3521, longitude: 103.8198)),
            Here(name: "Doha", countryCode: "QA", coordinates: Coordinates(latitude: 25.2731, longitude: 51.6081)),
            Here(name: "Jeddah", countryCode: "SA", coordinates: Coordinates(latitude: 21.6796, longitude: 39.1565)),
            Here(name: "Makkah", countryCode: "SA", coordinates: Coordinates(latitude: 21.4229, longitude: 39.8262)),
        ]
        var j = start(.umrah, from: places[0], now: t0, id: "demo")
        if upto >= 1 {
            for i in 1...min(upto, 3) { j = markHere(j, places[i], now: t0 + Double(i) * 12 * 3_600_000) }
        }
        if upto == 4 { j = markHere(j, places[3], now: t0 + 40 * 3_600_000) }
        return [j]
    }
}

/// The globe on the Journey to the Kaaba screens, as maths only: an orthographic view
/// turned so the whole route sits in the middle, the great circle between stops, and
/// where a point lands. Same as web/src/ui/kaabaGlobe.tsx and Android's KaabaGlobe.kt.
/// Land outlines: Natural Earth 110m, public domain (Resources/kaaba_land.json).
enum KaabaGlobe {
    private static let rad = Double.pi / 180

    struct View: Equatable { var lon0, lat0, r, cx, cy: Double }

    /// A point on the globe; `front` below 0 is the far side, pinned to the edge.
    struct Pt: Equatable { var x, y, front: Double }

    static func project(_ v: View, lon: Double, lat: Double) -> Pt {
        let p = lat * rad, l = (lon - v.lon0) * rad, p0 = v.lat0 * rad
        let front = sin(p0) * sin(p) + cos(p0) * cos(p) * cos(l)
        var x = cos(p) * sin(l)
        var y = cos(p0) * sin(p) - sin(p0) * cos(p) * cos(l)
        if front < 0 {
            let h = hypot(x, y)
            let n = h > 0 ? h : 1
            x /= n; y /= n
        }
        return Pt(x: v.cx + v.r * x, y: v.cy - v.r * y, front: front)
    }

    static func project(_ v: View, _ c: Coordinates) -> Pt { project(v, lon: c.longitude, lat: c.latitude) }

    private static func vec(_ c: Coordinates) -> (Double, Double, Double) {
        let p = c.latitude * rad, l = c.longitude * rad
        return (cos(p) * cos(l), cos(p) * sin(l), sin(p))
    }

    /// Points (lon, lat) along the great circle from `a` to `b`.
    static func greatCircle(_ a: Coordinates, _ b: Coordinates, steps: Int = 48) -> [(lon: Double, lat: Double)] {
        let va = vec(a), vb = vec(b)
        let dot = min(1, max(-1, va.0 * vb.0 + va.1 * vb.1 + va.2 * vb.2))
        let w = acos(dot)
        return (0...steps).map { i in
            let t = Double(i) / Double(steps)
            let s1 = w < 1e-9 ? 1 - t : sin((1 - t) * w) / sin(w)
            let s2 = w < 1e-9 ? t : sin(t * w) / sin(w)
            let x = s1 * va.0 + s2 * vb.0, y = s1 * va.1 + s2 * vb.1, z = s1 * va.2 + s2 * vb.2
            return (atan2(y, x) / rad, atan2(z, hypot(x, y)) / rad)
        }
    }

    /// Turns the globe so the route and the Kaaba sit in the middle of a `size` square.
    static func viewFor(_ points: [Coordinates], size: Double) -> View {
        var x = 0.0, y = 0.0, z = 0.0
        for c in points + [Geo.kaaba] {
            let v = vec(c)
            x += v.0; y += v.1; z += v.2
        }
        return View(lon0: atan2(y, x) / rad, lat0: atan2(z, hypot(x, y)) / rad + 6, r: size * 0.47, cx: size / 2, cy: size / 2)
    }

    /// Land rings that show on the near side, as screen points. Each ring is lon, lat, lon, lat...
    static func land(_ v: View, rings: [[Double]]) -> [[Pt]] {
        rings.compactMap { r in
            let pts = (0..<(r.count / 2)).map { project(v, lon: r[$0 * 2], lat: r[$0 * 2 + 1]) }
            return pts.contains { $0.front > 0 } ? pts : nil
        }
    }

    /// The light grid: runs of near-side points along every 30 degrees.
    static func grid(_ v: View) -> [[Pt]] {
        var out: [[Pt]] = []
        func line(_ pts: [(Double, Double)]) {
            var run: [Pt] = []
            for (lo, la) in pts {
                let p = project(v, lon: lo, lat: la)
                if p.front > 0.02 { run.append(p) } else { if run.count > 1 { out.append(run) }; run = [] }
            }
            if run.count > 1 { out.append(run) }
        }
        for la in stride(from: -60, through: 60, by: 30) { line((0...72).map { (Double($0 * 5 - 180), Double(la)) }) }
        for lo in stride(from: -180, to: 180, by: 30) { line((0...36).map { (Double(lo), Double($0 * 5 - 90)) }) }
        return out
    }

    /// The route: solid where the person has been, dashed where they are going.
    struct Route { var been: [[Pt]]; var toGo: [[Pt]] }

    static func route(_ v: View, stops: [Coordinates], arrived: Bool) -> Route {
        var r = Route(been: [], toGo: [])
        let all = stops + [Geo.kaaba]
        for i in all.indices.dropFirst() {
            let done = i < stops.count ? true : arrived
            let pts = greatCircle(all[i - 1], all[i]).map { project(v, lon: $0.lon, lat: $0.lat) }
            if done { r.been.append(pts) } else { r.toGo.append(pts) }
        }
        return r
    }

    /// Where to put a few country names, so the globe reads as a real map.
    static let countryLabels: [(code: String, lat: Double, lon: Double)] = [
        ("SA", 24.5, 44.5), ("IR", 32.5, 54.0), ("IQ", 33.0, 43.5), ("EG", 26.5, 30.0), ("TR", 39.0, 35.0),
        ("PK", 29.5, 69.0), ("IN", 22.0, 79.0), ("CN", 35.0, 103.0), ("TH", 15.5, 101.0), ("ID", -2.0, 117.0),
        ("MY", 4.5, 114.0), ("OM", 20.5, 56.5), ("YE", 15.5, 47.5), ("AF", 33.5, 66.0), ("SD", 15.0, 30.0),
        ("ET", 8.5, 39.5), ("KZ", 48.0, 67.0), ("MN", 46.5, 103.0), ("MM", 21.0, 96.0), ("VN", 14.0, 108.0),
        ("BD", 24.0, 90.0), ("PH", 12.5, 122.0), ("JP", 36.5, 138.0), ("AU", -25.0, 134.0), ("RU", 60.0, 95.0),
        ("UZ", 41.5, 64.0), ("LY", 27.0, 17.0), ("DZ", 28.0, 3.0), ("FR", 46.5, 2.5), ("GB", 53.0, -1.5),
        ("DE", 51.0, 10.0), ("SO", 6.0, 46.0), ("KE", 0.5, 38.0), ("LK", 7.8, 80.7), ("NG", 9.0, 8.0),
    ]

    /// Keeps names from overlapping each other, the Kaaba mark or the globe's edge.
    /// Boxes are (left, baseline, width, height) in the same units as the view.
    struct Labels {
        let v: View
        let size: Double
        private var taken: [(Double, Double, Double, Double)] = []

        init(v: View, size: Double) { self.v = v; self.size = size }

        mutating func reserve(_ x: Double, _ y: Double, _ w: Double, _ h: Double) { taken.append((x, y, w, h)) }

        mutating func fits(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Bool {
            if x < 4 || x + w > size - 4 || y - h < 4 || y > size - 4 { return false }
            for (px, py) in [(x, y), (x + w, y), (x, y - h), (x + w, y - h)] where hypot(px - v.cx, py - v.cy) > v.r - 6 {
                return false
            }
            let pad = 4.0
            for t in taken where x - pad < t.0 + t.2 && x + w + pad > t.0 && y - h - pad < t.1 && y + pad > t.1 - t.3 {
                return false
            }
            taken.append((x, y, w, h))
            return true
        }
    }
}
