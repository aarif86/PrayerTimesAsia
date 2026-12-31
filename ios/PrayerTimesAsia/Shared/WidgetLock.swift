import SwiftUI

// The Lock Screen widgets. iPhone draws them in one colour that the person picks, so there are no looks here,
// only strong and faint. No prayer icons. The app's "See the widgets" page draws these same faces.

struct LockLineFace: View {
    let snapshot: WidgetSnapshot
    let date: Date
    let line: LockLine
    var ticks = false

    var body: some View {
        if let w = line.words(snapshot, at: date) {
            let short = Text(w.text)
            // Too long for a small iPhone: the countdown or the Hijri date goes, never half a word.
            if let until = w.until {
                ViewThatFits {
                    Text("\(w.text) · ") + WidgetText.countdown(date, until, live: ticks)
                    short
                }
            } else if let hijri = w.hijri {
                ViewThatFits {
                    Text("\(w.text) · \(hijri)")
                    short
                }
            } else {
                short
            }
        }
    }
}

/// "17 min" in the last hour, "2h 4m" before it. A picture that has to stand longer than a minute (`ticks`)
/// shows the live timer in the last hour instead, so it can never be behind.
private func lockCount(_ from: Date, _ until: Date, ticks: Bool) -> Text {
    let left = until.timeIntervalSince(from)
    if ticks || left > 3540 { return WidgetText.countdown(from, until, live: ticks) }
    return Text(W("early.min", ["n": max(1, Int((left / 60).rounded(.up)))]))
}

/// All six times in two columns, with a soft pill on the next one. Drawn on 172 by 76 points and scaled.
struct LockGridFace: View {
    let snapshot: WidgetSnapshot
    let date: Date

    var body: some View {
        if let (day, next) = LockNext.grid(snapshot, at: date) {
            GeometryReader { geo in
                let k = min(geo.size.width / 172, geo.size.height / 76)
                HStack(spacing: 2 * k) {
                    column([.fajr, .sunrise, .dhuhr], day, next, k).frame(width: 84 * k)
                    column([.asr, .maghrib, .isha], day, next, k).frame(width: 86 * k)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
    }

    private func column(_ prayers: [Prayer], _ day: PrayerDay, _ next: (prayer: Prayer, time: Date), _ k: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(prayers) { p in
                let on = p == next.prayer
                // The second Jumaat when that is the one they are going to.
                let time = on ? next.time : day.time(p)
                HStack(spacing: 2 * k) {
                    Text(snapshot.name(p, at: time)).font(.system(size: 10.5 * k, weight: .medium)).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Text(WidgetText.timeParts(snapshot, time).time).font(.system(size: 12 * k, weight: .bold)).monospacedDigit().fixedSize()
                }
                .lineLimit(1)
                .opacity(on ? 1 : 0.78)
                .padding(.horizontal, 5.5 * k)
                .frame(height: 22 * k)
                .background(Color.primary.opacity(on ? 0.24 : 0), in: RoundedRectangle(cornerRadius: 7 * k, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// The name and the countdown inside a ring that fills up as the prayer comes close.
struct LockRingFace: View {
    let snapshot: WidgetSnapshot
    let date: Date
    var ticks = false

    var body: some View {
        if let next = LockNext(snapshot, at: date) {
            GeometryReader { geo in
                let z = min(geo.size.width, geo.size.height), k = z / 76
                ZStack {
                    Circle().stroke(Color.primary.opacity(0.28), lineWidth: 6 * k)
                    // Never quite empty.
                    Circle().trim(from: 0, to: CGFloat(max(0.03, next.done(at: date))))
                        .stroke(Color.primary, style: StrokeStyle(lineWidth: 6 * k, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .padding(5.5 * k)
                .overlay {
                    VStack(spacing: 0) {
                        Text(next.name).font(.system(size: 11 * k, weight: .semibold))
                        lockCount(date, next.time, ticks: ticks).font(.system(size: 14.5 * k, weight: .bold)).monospacedDigit()
                    }
                    .multilineTextAlignment(.center)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(width: 55 * k)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// The name, the countdown, the time and the place, over the day as one line with a dot for each time.
struct LockDayLineFace: View {
    let snapshot: WidgetSnapshot
    let date: Date
    var ticks = false
    @Environment(\.layoutDirection) private var direction

    /// Where a time stands between Subuh (0) and Isyak (1).
    static func place(_ d: Date, in day: PrayerDay) -> Double {
        let start = day.time(.fajr), whole = day.time(.isha).timeIntervalSince(start)
        return whole > 0 ? min(1, max(0, d.timeIntervalSince(start) / whole)) : 0
    }

    var body: some View {
        if let next = LockNext(snapshot, at: date), let day = snapshot.day(containing: date) {
            GeometryReader { geo in
                let k = min(geo.size.width / 172, geo.size.height / 76)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6 * k) {
                        Text(next.name).minimumScaleFactor(0.6)
                        Spacer(minLength: 0)
                        lockCount(date, next.time, ticks: ticks).monospacedDigit().fixedSize()
                    }
                    .font(.system(size: 17 * k, weight: .bold))
                    .frame(height: 20 * k)
                    Text("\(snapshot.format(next.time)) · \(snapshot.placeName)")
                        .font(.system(size: 11 * k, weight: .medium)).opacity(0.8)
                        .frame(height: 14 * k)
                        .padding(.top, 4 * k)
                    line(day, k)
                        .frame(height: 10 * k)
                        .padding(.top, 7.5 * k)
                        .accessibilityHidden(true)
                }
                .lineLimit(1)
                .padding(.horizontal, 12 * k)
                .frame(width: 172 * k, height: 76 * k)
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func line(_ day: PrayerDay, _ k: CGFloat) -> some View {
        let now = Self.place(date, in: day)
        let mirrored = direction == .rightToLeft
        return Canvas { ctx, size in
            let inset = 5 * k, y = size.height / 2
            func x(_ part: Double) -> CGFloat {
                let left = inset + (size.width - inset * 2) * part
                return mirrored ? size.width - left : left
            }
            func bar(_ to: Double, _ strength: Double) {
                var path = Path()
                path.move(to: CGPoint(x: x(0), y: y))
                path.addLine(to: CGPoint(x: x(to), y: y))
                ctx.stroke(path, with: .color(.primary.opacity(strength)), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
            }
            func dot(_ at: Double, _ r: CGFloat, _ strength: Double) {
                ctx.fill(Path(ellipseIn: CGRect(x: x(at) - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.primary.opacity(strength)))
            }
            bar(1, 0.3)
            if now > 0 { bar(now, 1) }
            for p in Prayer.allCases {
                let at = Self.place(day.time(p), in: day)
                // A small dot under the big one only makes a smudge.
                if abs(at - now) >= 0.04 { dot(at, 3 * k, day.time(p) <= date ? 1 : 0.5) }
            }
            dot(now, 5 * k, 1)
        }
    }
}
