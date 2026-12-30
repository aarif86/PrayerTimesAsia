import SwiftUI

// The Watch's drawings. All are the whole day, so they are right at any hour, and none stands alone:
// each always goes with the prayer's name and its countdown.

/// The day as a ring with noon at the top: each prayer's period in its calm colour (Centre Dial), or one
/// thin gold line (Calm Gold), and a dot for now.
struct WatchRing: View {
    let day: PrayerDay
    let now: Date
    let timeZone: TimeZone
    /// Set for Calm Gold.
    var gold: Color?
    /// The Centre Dial's soft glow, on the main page.
    var glow = false
    /// On a watch face with one colour, only the open prayer's period stays bright.
    var lit: Prayer?
    var thickness: CGFloat = 0.088

    var body: some View {
        ZStack {
            if glow {
                Canvas { ctx, size in draw(ctx, size, dot: false) }
                    .shadow(color: Color(hex6: 0xFFBE78, 0.55), radius: 6)
            }
            Canvas { ctx, size in draw(ctx, size, dot: true) }
        }
        .accessibilityHidden(true)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, dot: Bool) {
        let midnight = day.midnight(timeZone)
        // Degrees from three o'clock, clockwise: midnight at the bottom.
        func angle(_ d: Date) -> Double { d.timeIntervalSince(midnight) / 86_400 * 360 + 90 }
        let side = min(size.width, size.height)
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let stroke = gold == nil ? side * thickness : max(1.5, side * 0.013)
        let k = gold == nil ? stroke * 0.6 : max(3, side * 0.032)
        let r = side / 2 - max(stroke / 2, k) - 1
        func arc(_ a0: Double, _ a1: Double) -> Path {
            var path = Path()
            path.addArc(center: c, radius: r, startAngle: .degrees(a0), endAngle: .degrees(a1), clockwise: false)
            return path
        }
        if let gold {
            ctx.stroke(arc(0, 360), with: .color(gold.opacity(0.5)), lineWidth: stroke)
        } else {
            let order = Prayer.allCases
            // The gap stays about the same on a small ring.
            let gap = min(3, 60 / Double(max(20, side)))+0.6
            for (i, prayer) in order.enumerated() {
                let end = i + 1 < order.count ? angle(day.time(order[i + 1])) : angle(day.time(.fajr)) + 360
                let start = angle(day.time(prayer))
                guard end - start > gap * 2 else { continue }
                let shade = lit == nil || lit == prayer ? 1 : 0.4
                ctx.stroke(arc(start + gap, end - gap), with: .color(prayer.calm.opacity(shade)), lineWidth: stroke)
            }
        }
        guard dot else { return }
        let a = angle(now) * .pi / 180
        WatchDot.draw(ctx, CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r), radius: k, color: gold ?? .white)
    }
}

/// The dot for now. A thin gap is cut round it, so it also stands out on a face with one colour.
enum WatchDot {
    static func draw(_ ctx: GraphicsContext, _ p: CGPoint, radius k: CGFloat, color: Color) {
        func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)) }
        var cut = ctx
        cut.blendMode = .clear
        cut.fill(circle(k + max(1, k * 0.25)), with: .color(.black))
        ctx.fill(circle(k), with: .color(color))
    }
}

/// Sun Path: the sun's height from midnight to midnight as one smooth curve that crosses the horizon at
/// Syuruk and Maghrib, a dot at each time and the sun where it is now. The same curve as on Wear OS.
struct WatchSunPath: View {
    let day: PrayerDay
    let now: Date
    let timeZone: TimeZone
    var ink: Color
    var line: Color
    /// The two crossings' clock times, on the main page only.
    var labels: (rise: String, set: String)?
    /// The six dots; a small watch face has no room for them.
    var dots = true
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        Canvas { ctx, size in draw(ctx, size) }
            .accessibilityHidden(true)
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize) {
        let zero = day.midnight(timeZone)
        let rise = day.time(.sunrise), set = day.time(.maghrib)
        let noon = rise.addingTimeInterval(set.timeIntervalSince(rise) / 2)
        func height(_ d: Date) -> Double { cos(d.timeIntervalSince(noon) / 86_400 * 2 * .pi) }
        let level = height(rise)
        let sun: CGFloat = dots ? 6 : size.height < 30 ? 3.2 : 4.5
        // Room for the sun, and for its glow on the main page.
        let pad = sun + (dots ? 5 : 1)
        // The curve fills its box: the top at noon, the bottom at midnight.
        let amp = (size.height - pad * 2) / 2
        func y(_ d: Date) -> CGFloat { pad + amp * CGFloat(1 - height(d)) }
        func x(_ d: Date) -> CGFloat {
            let f = CGFloat(min(1, max(0, d.timeIntervalSince(zero) / 86_400)))
            return pad + (direction == .rightToLeft ? 1 - f : f) * (size.width - pad * 2)
        }
        func circle(_ p: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)) }
        let horizon = pad + amp * CGFloat(1 - level)
        var flat = Path()
        flat.move(to: CGPoint(x: 0, y: horizon))
        flat.addLine(to: CGPoint(x: size.width, y: horizon))
        ctx.stroke(flat, with: .color(ink.opacity(0.35)), lineWidth: 1)
        var path = Path()
        path.addLines((0...96).map { zero.addingTimeInterval(Double($0) * 900) }.map { CGPoint(x: x($0), y: y($0)) })
        ctx.stroke(path, with: .color(line), style: StrokeStyle(lineWidth: dots ? 2.4 : 2, lineCap: .round))
        if dots {
            for prayer in Prayer.allCases {
                let d = circle(CGPoint(x: x(day.time(prayer)), y: y(day.time(prayer))), 3.4)
                ctx.fill(d, with: .color(prayer.calm))
                ctx.stroke(d, with: .color(ink), lineWidth: 1)
            }
        }
        let p = CGPoint(x: x(now), y: y(now))
        if let labels {
            // Clear of the curve: just inside the crossings and under the horizon, or on a short winter day,
            // with no room for both there, just outside and above it.
            let short = abs(x(set) - x(rise)) < 66
            let inside: CGFloat = (direction == .rightToLeft ? -17 : 17) * (short ? -1.1 : 1)
            for (text, at) in [(labels.rise, x(rise) + inside), (labels.set, x(set) - inside)] {
                let spot = CGPoint(x: at, y: horizon + (short ? -9 : 10))
                // Not under the sun itself, just after Maghrib and just before Syuruk.
                guard abs(p.x - spot.x) > 26 || abs(p.y - spot.y) > 17 else { continue }
                ctx.draw(Text(text).font(.system(size: 11, weight: .medium)).foregroundColor(ink.opacity(0.8)), at: spot)
            }
        }
        if dots { ctx.fill(circle(p, sun + 4), with: .color(line.opacity(0.28))) }
        WatchDot.draw(ctx, p, radius: sun, color: dots ? line : .white)
    }
}

/// The day as one straight line, midnight to midnight, for the wide watch face widget: six colours
/// (Centre Dial) or one gold line (Calm Gold), and a dot for now.
struct WatchDayLine: View {
    let day: PrayerDay
    let now: Date
    let timeZone: TimeZone
    var gold: Color?
    var lit: Prayer?

    var body: some View {
        Canvas { ctx, size in
            let zero = day.midnight(timeZone)
            let k: CGFloat = gold == nil ? 5 : 4
            func x(_ d: Date) -> CGFloat {
                k + CGFloat(min(1, max(0, d.timeIntervalSince(zero) / 86_400))) * (size.width - k * 2)
            }
            let mid = size.height / 2
            if let gold {
                ctx.fill(Path(CGRect(x: 0, y: mid - 0.75, width: size.width, height: 1.5)), with: .color(gold.opacity(0.6)))
            } else {
                // Isyak runs past midnight, so its colour is at both ends.
                let order = Prayer.allCases
                let starts = [0] + order.map { x(day.time($0)) } + [size.width]
                for (i, prayer) in ([.isha] + order).enumerated() {
                    let w = starts[i + 1] - starts[i] - 1.5
                    guard w > 0 else { continue }
                    let shade = lit == nil || lit == prayer ? 1 : 0.4
                    ctx.fill(Path(roundedRect: CGRect(x: starts[i], y: mid - 2.5, width: w, height: 5), cornerRadius: min(2.5, w / 2)),
                             with: .color(prayer.calm.opacity(shade)))
                }
            }
            WatchDot.draw(ctx, CGPoint(x: x(now), y: mid), radius: k, color: gold ?? .white)
        }
        .frame(height: 11)
        .flipsForRightToLeftLayoutDirection(true)
        .accessibilityHidden(true)
    }
}

/// Colour Bands' six bars, the prayer that counts wider and solid.
struct WatchBands: View {
    let on: Prayer
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Prayer.allCases) { p in
                Capsule().fill(.white.opacity(p == on ? 1 : 0.45))
                    .frame(maxWidth: p == on ? .infinity : 16)
                    .frame(height: p == on ? 9 : 6)
            }
        }
        .accessibilityHidden(true)
    }
}
