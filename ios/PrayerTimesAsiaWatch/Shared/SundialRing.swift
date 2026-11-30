import SwiftUI

/// The sky through the day as colour stops, midnight (0) to midnight (1). The same
/// stops and colours as the Prayer screen's Centre Dial (V12Sky in the app).
enum SundialSky {
    typealias RGB = (Double, Double, Double)
    static let night: RGB = (0.13, 0.15, 0.36)
    static let dawnPeach: RGB = (0.96, 0.70, 0.58)
    static let tint: [Prayer: RGB] = [
        .fajr: (0.50, 0.61, 0.88), .sunrise: (0.95, 0.77, 0.42), .dhuhr: (0.95, 0.60, 0.20),
        .asr: (0.91, 0.50, 0.25), .maghrib: (0.87, 0.36, 0.33), .isha: (0.42, 0.37, 0.76),
    ]

    static func prayerColor(_ prayer: Prayer) -> Color {
        let c = tint[prayer] ?? night
        return Color(red: c.0, green: c.1, blue: c.2)
    }

    static func stops(day: PrayerDay, midnight: Date) -> [(Double, RGB)] {
        func f(_ p: Prayer) -> Double { min(1, max(0, day.time(p).timeIntervalSince(midnight) / 86_400)) }
        let t = { (p: Prayer) -> RGB in tint[p] ?? night }
        return [
            (0, night),
            (max(0, f(.fajr) - 0.06), t(.isha)),
            (f(.fajr), t(.fajr)),
            (f(.sunrise), dawnPeach),
            ((f(.sunrise) + f(.dhuhr)) / 2, t(.sunrise)),
            (f(.dhuhr), t(.dhuhr)),
            (f(.asr), t(.asr)),
            (f(.maghrib), t(.maghrib)),
            (f(.isha), t(.isha)),
            (1, night),
        ]
    }

    static func color(_ stops: [(Double, RGB)], _ x: Double) -> Color {
        let f = (x.truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1)
        var i = 0
        while i < stops.count - 2 && f > stops[i + 1].0 { i += 1 }
        let (a, ca) = stops[i]
        let (b, cb) = stops[i + 1]
        let k = b > a ? min(1, max(0, (f - a) / (b - a))) : 0
        return Color(red: ca.0 + (cb.0 - ca.0) * k, green: ca.1 + (cb.1 - ca.1) * k, blue: ca.2 + (cb.2 - ca.2) * k)
    }
}

/// The Centre Dial's ring, the same drawing as the Prayer screen on the phone: the day as
/// one ring with noon at the top and midnight at the bottom, the sky colours blending from
/// prayer to prayer with a thin gap at each prayer's start, a white dot with a soft glow for
/// now, and a sun at noon and a moon at midnight inside the ring.
struct SundialRing<Center: View>: View {
    let day: PrayerDay
    /// Tomorrow's Subuh, so Isyak's stretch runs through the night.
    let nextFajr: Date
    let timeZone: TimeZone
    let now: Date
    var accent: Color = Color(red: 0.97, green: 0.74, blue: 0.56)
    var track: Color = .white
    /// The ring's thickness as a share of the dial. The phone uses 10 in 190.
    var thickness: CGFloat = 10.0 / 190
    var glyphs: Bool = true
    @ViewBuilder var center: () -> Center

    private var midnight: Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.startOfDay(for: day.time(.dhuhr))
    }

    /// Degrees clockwise from the top, with noon at the top and midnight at the bottom.
    private func angle(_ date: Date) -> Double { date.timeIntervalSince(midnight) / 3600 / 24 * 360 + 180 }

    private func arc(_ c: CGPoint, _ r: CGFloat, _ a0: Double, _ a1: Double) -> Path {
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: .degrees(a0 - 90), endAngle: .degrees(a1 - 90), clockwise: false)
        return p
    }

    private func point(_ c: CGPoint, _ r: CGFloat, _ a: Double) -> CGPoint {
        let rad = a * .pi / 180
        return CGPoint(x: c.x + CGFloat(sin(rad)) * r, y: c.y - CGFloat(cos(rad)) * r)
    }

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                ringCanvas(size)
                if glyphs {
                    let glyph = size * 0.079
                    let fromEdge = size * thickness + size * 0.037
                    ZStack {
                        Image(systemName: "sun.max").font(.system(size: glyph))
                            .offset(y: -(size / 2 - fromEdge))
                        Image(systemName: "moon").font(.system(size: glyph * 0.9))
                            .offset(y: size / 2 - fromEdge)
                    }
                    .foregroundStyle(accent)
                }
                center()
                    .padding(.horizontal, size * 0.16)
            }
            .frame(width: size, height: size)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func ringCanvas(_ size: CGFloat) -> some View {
        let stops = SundialSky.stops(day: day, midnight: midnight)
        let ring = size * thickness
        return Canvas { ctx, sz in
            let r = size / 2 - ring / 2
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            ctx.stroke(arc(c, r, 0, 360), with: .color(track.opacity(0.1)), lineWidth: ring)
            let order = Prayer.allCases
            for (i, prayer) in order.enumerated() {
                let a0 = angle(day.time(prayer)) + 0.9
                let a1 = (i + 1 < order.count ? angle(day.time(order[i + 1])) : angle(nextFajr)) - 0.9
                guard a1 > a0 else { continue }
                let n = max(1, Int(((a1 - a0) / 2.5).rounded(.up)))
                let step = (a1 - a0) / Double(n)
                for j in 0..<n {
                    let s = a0 + Double(j) * step
                    let e = min(a1, s + step + (j < n - 1 ? 0.4 : 0))
                    let mid = (s + min(a1, s + step)) / 2
                    ctx.stroke(arc(c, r, s, e), with: .color(SundialSky.color(stops, (mid - 180) / 360)), lineWidth: ring)
                }
            }
            let dot = point(c, r, angle(now))
            let glow = ring * 1.3, white = ring * 0.9
            ctx.fill(Path(ellipseIn: CGRect(x: dot.x - glow, y: dot.y - glow, width: glow * 2, height: glow * 2)), with: .color(accent.opacity(0.5)))
            ctx.fill(Path(ellipseIn: CGRect(x: dot.x - white, y: dot.y - white, width: white * 2, height: white * 2)), with: .color(.white))
        }
        // The glow reaches past the ring, so the drawing area is a little larger than the dial.
        .frame(width: size * 1.2, height: size * 1.2)
        .frame(width: size, height: size)
    }
}

/// Calm Gold's ring: one thin gold line from midnight to now with a white dot, as on the phone.
struct GoldDayRing<Center: View>: View {
    let day: PrayerDay
    let timeZone: TimeZone
    let now: Date
    var gold: Color = Color(red: 0.89, green: 0.71, blue: 0.35)
    @ViewBuilder var center: () -> Center

    /// Degrees clockwise from the top where now is, with noon at the top.
    private var nowAngle: Double {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let midnight = cal.startOfDay(for: day.time(.dhuhr))
        let fraction = now.timeIntervalSince(midnight) / 86_400
        return 180 + min(359.5, max(0.5, fraction * 360))
    }

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let a1 = nowAngle
            ZStack {
                Canvas { ctx, sz in
                    let k = size / 214
                    let r = 98 * k, w = 3 * k
                    let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
                    func arc(_ x0: Double, _ x1: Double) -> Path {
                        var p = Path()
                        p.addArc(center: c, radius: r, startAngle: .degrees(x0 - 90), endAngle: .degrees(x1 - 90), clockwise: false)
                        return p
                    }
                    ctx.stroke(arc(0, 360), with: .color(Color.white.opacity(0.08)), lineWidth: w)
                    ctx.stroke(arc(180, a1), with: .color(gold), style: StrokeStyle(lineWidth: w, lineCap: .round))
                    let rad = a1 * .pi / 180
                    let dot = CGPoint(x: c.x + CGFloat(sin(rad)) * r, y: c.y - CGFloat(cos(rad)) * r)
                    let rect = CGRect(x: dot.x - 7 * k, y: dot.y - 7 * k, width: 14 * k, height: 14 * k)
                    ctx.fill(Path(ellipseIn: rect), with: .color(.white))
                    ctx.stroke(Path(ellipseIn: rect), with: .color(gold), lineWidth: w)
                }
                center().padding(.horizontal, size * 0.16)
            }
            .frame(width: size, height: size)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Sun Path's smooth arc for the day: above the horizon between sunrise and Maghrib,
/// each prayer a dot in its sky colour, the sun where it is now.
struct SunPathArc: View {
    let day: PrayerDay
    let now: Date
    var ink: Color = .white
    var line: Color = Color(red: 0.97, green: 0.74, blue: 0.56)

    var body: some View {
        Canvas { ctx, size in
            let start = day.time(.fajr).addingTimeInterval(-3600), end = day.time(.isha).addingTimeInterval(3600)
            let rise = day.time(.sunrise), set = day.time(.maghrib)
            let horizon = size.height * 0.68
            func x(_ d: Date) -> Double { d.timeIntervalSince(start) / end.timeIntervalSince(start) * size.width }
            func y(_ d: Date) -> Double {
                let f = d.timeIntervalSince(rise) / set.timeIntervalSince(rise)
                let h = sin(.pi * f)
                return horizon - h * (h > 0 ? horizon - 6 : size.height - horizon - 4)
            }
            var path = Path()
            for i in 0...60 {
                let d = start.addingTimeInterval(end.timeIntervalSince(start) * Double(i) / 60)
                let p = CGPoint(x: x(d), y: y(d))
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            var horizonLine = Path()
            horizonLine.move(to: CGPoint(x: 0, y: horizon)); horizonLine.addLine(to: CGPoint(x: size.width, y: horizon))
            ctx.stroke(horizonLine, with: .color(ink.opacity(0.25)), lineWidth: 1)
            ctx.stroke(path, with: .color(line.opacity(0.9)), lineWidth: 2.5)
            for prayer in Prayer.allCases {
                let p = CGPoint(x: x(day.time(prayer)), y: y(day.time(prayer)))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)), with: .color(SundialSky.prayerColor(prayer)))
            }
            if now > start && now < end {
                let p = CGPoint(x: x(now), y: y(now))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 10, y: p.y - 10, width: 20, height: 20)),
                         with: .color(Color(red: 1, green: 0.8, blue: 0.5).opacity(0.35)))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10)),
                         with: .color(Color(red: 1, green: 0.85, blue: 0.6)))
            }
        }
    }
}
