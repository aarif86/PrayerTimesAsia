import SwiftUI

/// The sundial ring: the whole day as one ring, noon at the top and midnight at the
/// bottom. Each stretch between two prayers is painted the colour of the sky then
/// (dawn blue, sunrise gold, noon orange, Asr amber, Maghrib red, night indigo), cut
/// at each prayer's start so it follows the real times and shifts with the seasons.
/// A gold dot marks now. Used on the Watch app and on the watch face complications.
enum SundialSky {
    /// The sky from this prayer's start until the next prayer's start.
    static func color(_ prayer: Prayer) -> Color {
        switch prayer {
        case .fajr: Color(red: 0.50, green: 0.61, blue: 0.88)
        case .sunrise: Color(red: 0.95, green: 0.77, blue: 0.42)
        case .dhuhr: Color(red: 0.95, green: 0.60, blue: 0.20)
        case .asr: Color(red: 0.91, green: 0.50, blue: 0.25)
        case .maghrib: Color(red: 0.87, green: 0.36, blue: 0.33)
        case .isha: Color(red: 0.33, green: 0.31, blue: 0.70)
        }
    }

    /// After Isyak and before Subuh.
    static let night = Color(red: 0.16, green: 0.18, blue: 0.45)
    static let nowDot = Color(red: 0.96, green: 0.82, blue: 0.42)
}

/// One stretch of the ring. Start and end are fractions of the local day, 0 to 1,
/// where 0 is midnight (bottom) and 0.5 is noon (top).
struct SundialSegment: Equatable {
    var start: Double
    var end: Double
    var color: Color

    static func == (a: SundialSegment, b: SundialSegment) -> Bool { a.start == b.start && a.end == b.end }
}

enum Sundial {
    /// How far through the local day a moment is, 0 to 1.
    static func fraction(_ date: Date, in timeZone: TimeZone) -> Double {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.hour, .minute, .second], from: date)
        let seconds = (c.hour ?? 0) * 3600 + (c.minute ?? 0) * 60 + (c.second ?? 0)
        return Double(seconds) / 86_400
    }

    /// The day's stretches in order. Night wraps past midnight, so it comes as two pieces.
    static func segments(_ day: PrayerDay, in timeZone: TimeZone) -> [SundialSegment] {
        let order: [Prayer] = [.fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha]
        let starts = order.map { fraction(day.time($0), in: timeZone) }
        var out: [SundialSegment] = []
        for i in 0..<order.count {
            let start = starts[i]
            if i + 1 < order.count {
                if starts[i + 1] > start { out.append(.init(start: start, end: starts[i + 1], color: SundialSky.color(order[i]))) }
            } else {
                // Isyak runs to midnight, then the night carries on to Subuh.
                if start < 1 { out.append(.init(start: start, end: 1, color: SundialSky.color(.isha))) }
                if starts[0] > 0 { out.append(.init(start: 0, end: starts[0], color: SundialSky.night)) }
            }
        }
        return out
    }
}

/// A piece of the ring drawn as a line of short steps, so the angle maths is the same everywhere.
struct SundialArc: Shape {
    var from: Double
    var to: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard to > from else { return path }
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let steps = max(2, Int((to - from) * 240))
        for i in 0...steps {
            let f = from + (to - from) * Double(i) / Double(steps)
            let a = (f - 0.5) * 2 * Double.pi
            let p = CGPoint(x: c.x + r * CGFloat(sin(a)), y: c.y - r * CGFloat(cos(a)))
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }
}

struct SundialRing<Center: View>: View {
    let day: PrayerDay
    let timeZone: TimeZone
    let now: Date
    var lineWidth: CGFloat = 8
    @ViewBuilder var center: () -> Center

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let radius = (size - lineWidth) / 2
            let nowAngle = (Sundial.fraction(now, in: timeZone) - 0.5) * 2 * Double.pi
            let gap = 0.004
            ZStack {
                ForEach(Array(Sundial.segments(day, in: timeZone).enumerated()), id: \.offset) { _, seg in
                    SundialArc(from: seg.start + gap, to: seg.end - gap)
                        .stroke(seg.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                        .padding(lineWidth / 2)
                }
                Circle()
                    .fill(SundialSky.nowDot)
                    .overlay(Circle().stroke(Color.white, lineWidth: max(1, lineWidth / 6)))
                    .frame(width: lineWidth * 1.5, height: lineWidth * 1.5)
                    .offset(x: radius * CGFloat(sin(nowAngle)), y: -radius * CGFloat(cos(nowAngle)))
                center()
                    .padding(lineWidth * 1.6)
            }
            .frame(width: size, height: size)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
