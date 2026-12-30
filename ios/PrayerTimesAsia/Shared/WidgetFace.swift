import SwiftUI

/// What the person chose to see on a widget (Edit Widget > Show place, Show dates).
struct WidgetShow: Equatable, Sendable {
    var place = true
    var dates = true
}

/// The four shapes of the main widgets.
enum WidgetSize: Sendable {
    /// The prayer and its countdown.
    case small
    /// Small on the left, the six times going down on the right.
    case medium
    /// The six times in one row under the prayer.
    case strip
    /// The top of the strip, with bigger times below.
    case large
}

/// What a widget says, worked out once for every size and look: the prayer that is open and the time
/// left, or from Syuruk the coming one. In Ramadan it counts to Berbuka by day and Imsak at night.
/// The list lights the same prayer the countdown is about.
struct WidgetNow {
    let prayer: Prayer
    let name: String
    let until: Date
    /// True when the countdown runs to this prayer ("to go"), false when it is open ("left").
    let isNext: Bool
    /// Where the day stands on the list: the open prayer, or the coming one.
    private let base: Int

    init?(_ s: WidgetSnapshot, at date: Date) {
        guard let next = s.next(after: date), let lead = PrayerLead(current: s.current(at: date), next: next) else { return nil }
        base = Prayer.allCases.firstIndex(of: lead.prayer) ?? 0
        if let fast = s.fastMoment(at: date) {
            prayer = fast.kind == .berbuka ? .maghrib : .fajr
            (name, until, isNext) = (fast.label, fast.time, true)
        } else {
            prayer = lead.prayer
            (name, until) = (s.name(lead.prayer, at: lead.time), next.time)
            // Waiting for the second Jumaat: Zohor is open, but the countdown runs to Jumaat, so it is "to go".
            isNext = lead.isNext || next.prayer == lead.prayer
        }
    }

    /// Dimmed on the list: over, and not the one the countdown is about.
    func isPast(_ p: Prayer, day: PrayerDay, at date: Date) -> Bool {
        p != prayer && (Prayer.allCases.firstIndex(of: p) ?? 0) < base && day.time(p) <= date
    }

    /// The words around the time: ("", " left"), ("", " to go").
    var words: (before: String, after: String) { Wsplit(isNext ? "widget.timeToGo" : "widget.timeLeft") }
}

/// Every main widget (Next prayer in three sizes, Day strip, Today's timetable), in the five looks.
/// Laid out on a 338 by 158 point drawing (354 high for Large) and scaled to the real widget, so it
/// looks the same on every iPhone. Same rules everywhere: place and dates at the top left, the prayer
/// always with its countdown, each fact once, no prayer icons.
///
/// The parts are wrapped in AnyView on purpose: a widget draws on a small stack, and one deeply nested
/// SwiftUI type is enough to overflow it, which leaves grey placeholder bars on the Home Screen.
struct WidgetFace: View {
    let snapshot: WidgetSnapshot?
    let date: Date
    let style: TodayStyle
    let size: WidgetSize
    var show = WidgetShow()
    /// Large draws plain text only: live timers there once left the widget blank.
    private var live: Bool { size != .large }

    var body: some View {
        if let s = snapshot, let day = s.day(containing: date), let now = WidgetNow(s, at: date) {
            GeometryReader { geo in
                AnyView(face(Parts(s: s, day: day, now: now, date: date, look: style.look, pal: .calm(style), k: scale(geo.size),
                                   show: show, live: live), geo.size))
            }
            // One VoiceOver stop.
            .accessibilityElement(children: .combine)
        } else {
            Text(W("widget.setLocation"))
                .font(.system(size: 14, weight: .medium)).multilineTextAlignment(.center)
                .foregroundStyle(WidgetPal.calm(style).fg)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// What goes behind the widget. Colour Bands' Small is the colour of its prayer.
    static func background(_ snapshot: WidgetSnapshot?, date: Date, style: TodayStyle, size: WidgetSize) -> AnyView {
        if style.look == .bands, size == .small, let s = snapshot, let now = WidgetNow(s, at: date) {
            return AnyView(BandsPalette.calm(now.prayer))
        }
        return AnyView(WidgetBackdrop(snapshot: snapshot, date: date, style: style))
    }

    private func scale(_ z: CGSize) -> CGFloat {
        switch size {
        case .small: min(z.width, z.height) / 158
        case .medium, .strip: min(z.width / 338, z.height / 158)
        case .large: min(z.width / 338, z.height / 354)
        }
    }

    private func face(_ p: Parts, _ z: CGSize) -> AnyView {
        let k = p.k
        switch size {
        case .small:
            return AnyView(WidgetSmallFace(p: p, bandsFill: true).frame(width: z.width, height: z.height))
        case .medium:
            return AnyView(HStack(spacing: 0) {
                AnyView(WidgetSmallFace(p: p, bandsFill: false)).frame(width: 158 * k, height: z.height)
                AnyView(WidgetRows(p: p, height: z.height - (p.look == .bands ? 0 : 16 * k), big: false))
                    .padding(.vertical, p.look == .bands ? 0 : 8 * k)
                    .padding(.trailing, p.look == .bands ? 0 : 8 * k)
            }
            .frame(width: z.width, height: z.height))
        case .strip:
            return AnyView(VStack(spacing: 0) {
                AnyView(WidgetTop(p: p, width: z.width)).frame(width: z.width, height: p.topHeight(large: false), alignment: .top)
                AnyView(WidgetCells(p: p, width: z.width)).frame(maxHeight: .infinity, alignment: p.look == .bands ? .center : .bottom)
            }
            .frame(width: z.width, height: z.height))
        case .large:
            let top = p.topHeight(large: true)
            let inset = p.look == .bands ? 0 : 10 * k
            return AnyView(VStack(spacing: 0) {
                AnyView(WidgetTop(p: p, width: z.width)).frame(width: z.width, height: top, alignment: .top)
                AnyView(WidgetRows(p: p, height: z.height - top - inset, big: true))
                    .padding(.horizontal, p.look == .gold ? 16 * k : inset)
                    .padding(.bottom, inset)
            }
            .frame(width: z.width, height: z.height))
        }
    }

    /// Everything the pieces need, passed as one.
    struct Parts {
        let s: WidgetSnapshot
        let day: PrayerDay
        let now: WidgetNow
        let date: Date
        let look: TodayStyle
        let pal: WidgetPal
        let k: CGFloat
        let show: WidgetShow
        let live: Bool

        func font(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size * k, weight: weight) }
        func time(_ p: Prayer) -> String { WidgetText.timeParts(s, day.time(p)).time }
        func name(_ p: Prayer) -> String { s.name(p, at: day.time(p)) }
        func isPast(_ p: Prayer) -> Bool { now.isPast(p, day: day, at: date) }

        /// "1h 34m left", the number bigger than its words when asked.
        func countLine(_ big: Font, _ small: Font? = nil) -> AnyView {
            let words = now.words
            let text = Text(words.before).font(small ?? big) + WidgetText.countdown(date, now.until, live: live).font(big)
                + Text(words.after).font(small ?? big)
            let left = now.until.timeIntervalSince(date)
            // A live timer takes all the width it is offered, so it must keep its own size.
            if live && left > 0 && left <= WidgetText.roomyWindow { return AnyView(text.lineLimit(1).fixedSize()) }
            return AnyView(text.lineLimit(1).minimumScaleFactor(0.6))
        }

        func topHeight(large: Bool) -> CGFloat {
            switch look {
            case .bands: 64 * k
            case .simple: (large ? 98 : 88) * k
            default: (large ? 126 : look == .sunPath ? 112 : 111) * k
            }
        }

        /// "30 Dec 2026", always the Gregorian year.
        var gregorian: String {
            let f = DateFormatter()
            f.calendar = Calendar(identifier: .gregorian)
            f.timeZone = s.timeZone
            f.dateFormat = "d MMM yyyy"
            return f.string(from: date)
        }
        var hijri: String { Hijri.format(date, timeZone: s.timeZone, style: s.naming, adjustment: s.hijriAdjustment ?? 0) }
    }
}

// MARK: Pieces

/// The place, and the two dates under it.
private struct WidgetWhere: View {
    let p: WidgetFace.Parts
    var dates: Bool
    var lines = 1
    /// How wide it may be before it shrinks or takes a second line.
    var width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if p.show.place {
                Text(p.s.placeName).font(p.font(14, .semibold)).foregroundStyle(p.pal.fg)
                    .lineLimit(lines).minimumScaleFactor(0.7)
            }
            if dates {
                VStack(alignment: .leading, spacing: 0) {
                    Text(p.gregorian).font(p.font(11)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(p.hijri).font(p.font(11)).lineLimit(1).minimumScaleFactor(0.7)
                }
                // Clear of the sun's curve.
                .frame(maxWidth: (p.look == .sunPath ? 104 : width) * p.k, alignment: .leading)
            }
        }
        .foregroundStyle(p.pal.fg2)
        .frame(width: width * p.k, alignment: .leading)
    }
}

/// The ring with the prayer, the countdown and its word inside. Never empty.
private struct WidgetRing: View {
    let p: WidgetFace.Parts
    /// Its width on the drawing: 98 to 138.
    let z: CGFloat

    var body: some View {
        let words = p.now.words
        let gold = p.look == .gold
        let big = z > 120, mid = z > 105
        ZStack {
            CalmRing(day: p.day, now: p.date, timeZone: p.s.timeZone, gold: gold ? p.pal.acc : nil)
            VStack(spacing: 0) {
                Text(p.now.name)
                    .font(p.font(big ? 18 : mid ? 16 : 15, gold ? .semibold : .bold))
                    .foregroundStyle(gold ? p.pal.acc : p.pal.fg)
                WidgetText.countdown(p.date, p.now.until, live: p.live)
                    .font(p.font(big ? 23 : mid ? 19 : 17, gold ? .medium : .semibold)).monospacedDigit()
                    .foregroundStyle(p.pal.fg)
                Text((words.before + words.after).trimmingCharacters(in: .whitespaces))
                    .font(p.font(big ? 12 : 11)).foregroundStyle(p.pal.fg2)
            }
            .multilineTextAlignment(.center)
            .lineLimit(1).minimumScaleFactor(0.6)
            .frame(width: z * p.k * 0.72)
        }
        .frame(width: z * p.k, height: z * p.k)
    }
}

/// The Small widget, and the left half of Medium.
private struct WidgetSmallFace: View {
    let p: WidgetFace.Parts
    /// Small in Colour Bands stands on the prayer's own colour, so its words are white.
    let bandsFill: Bool

    var body: some View {
        let k = p.k
        ZStack(alignment: .topLeading) {
            content
            if p.show.place {
                WidgetWhere(p: p, dates: false, width: 134)
                    .padding(.leading, 16 * k).padding(.top, 12 * k)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var content: AnyView {
        let k = p.k
        let ink = p.look == .bands && bandsFill ? Color.white : p.pal.fg
        switch p.look {
        case .sunPath:
            return AnyView(ZStack(alignment: .topLeading) {
                SunStrip(day: p.day, now: p.date, timeZone: p.s.timeZone, pal: p.pal, small: true)
                    .frame(height: 52 * k)
                    .padding(.bottom, 4 * k)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                VStack(alignment: .leading, spacing: 3 * k) {
                    Text(p.now.name).font(p.font(27, .bold)).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.6)
                    WidgetPill(p: p)
                }
                .padding(.leading, 16 * k).padding(.trailing, 8 * k).padding(.top, 33 * k)
            })
        case .simple:
            return AnyView(VStack(alignment: .leading, spacing: 0) {
                Text(p.now.name).font(p.font(33, .bold)).foregroundStyle(p.pal.hero).lineLimit(1).minimumScaleFactor(0.6)
                p.countLine(p.font(25, .semibold), p.font(14)).foregroundStyle(ink)
            }
            .padding(.leading, 16 * k).padding(.trailing, 8 * k).padding(.top, 38 * k))
        case .bands:
            return AnyView(VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                Text(p.now.name).font(p.font(27, .bold)).lineLimit(1).minimumScaleFactor(0.6)
                p.countLine(p.font(15))
                    .padding(.bottom, 14 * k)
                // Medium shows the six bands beside this, so only Small has the strip.
                HStack(spacing: 0) {
                    ForEach(Prayer.allCases) { bandsFill ? BandsPalette.calm($0) : Color.clear }
                }
                .frame(height: 8 * k)
                .padding(.leading, -16 * k).padding(.trailing, -8 * k)
            }
            .foregroundStyle(ink)
            .padding(.leading, 16 * k).padding(.trailing, 8 * k))
        default:
            // The place switched off gives the ring the whole widget.
            let z: CGFloat = p.show.place ? 114 : 138
            return AnyView(WidgetRing(p: p, z: z)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 10 * k)
                .frame(maxHeight: .infinity, alignment: .bottom))
        }
    }
}

/// Sun Path's countdown pill.
private struct WidgetPill: View {
    let p: WidgetFace.Parts
    var body: some View {
        p.countLine(p.font(13, .semibold))
            .foregroundStyle(p.pal.fg)
            .padding(.horizontal, 10 * p.k).padding(.vertical, 2 * p.k)
            .background(p.pal.cur, in: Capsule())
    }
}

/// The top of Day strip and Large: place and dates on the left, the prayer on the right. With the dates
/// off, a ring moves to the middle.
private struct WidgetTop: View {
    let p: WidgetFace.Parts
    let width: CGFloat

    var body: some View {
        let k = p.k
        let ring = p.look == .centre || p.look == .gold
        let middle = ring && !p.show.dates
        ZStack(alignment: .topLeading) {
            if p.look == .sunPath {
                SunStrip(day: p.day, now: p.date, timeZone: p.s.timeZone, pal: p.pal, small: false)
                    .frame(width: width, height: 60 * k)
                    .padding(.top, 52 * k)
            }
            AnyView(prayer)
                .frame(maxWidth: .infinity, alignment: middle ? .center : .trailing)
            if p.show.place || p.show.dates {
                WidgetWhere(p: p, dates: p.show.dates, lines: p.show.dates ? 1 : 2, width: middle ? 98 : ring ? 190 : 130)
                    .padding(.leading, 16 * k).padding(.top, 12 * k)
            }
        }
    }

    private var prayer: AnyView {
        let k = p.k
        switch p.look {
        case .sunPath:
            return AnyView(VStack(alignment: .trailing, spacing: 2 * k) {
                Text(p.now.name).font(p.font(25, .semibold)).foregroundStyle(p.pal.fg).lineLimit(1).minimumScaleFactor(0.6)
                WidgetPill(p: p)
            }
            .frame(maxWidth: 170 * k, alignment: .trailing)
            .padding(.top, 10 * k).padding(.trailing, 16 * k))
        case .simple:
            return AnyView(VStack(alignment: .trailing, spacing: 0) {
                Text(p.now.name).font(p.font(38, .bold)).foregroundStyle(p.pal.hero).lineLimit(1).minimumScaleFactor(0.6)
                p.countLine(p.font(25, .semibold), p.font(15)).foregroundStyle(p.pal.fg)
            }
            .frame(maxWidth: 172 * k, alignment: .trailing)
            .padding(.top, 5 * k).padding(.trailing, 16 * k))
        case .bands:
            return AnyView(VStack(alignment: .trailing, spacing: 0) {
                Text(p.now.name).font(p.font(23, .bold)).foregroundStyle(p.pal.fg).lineLimit(1).minimumScaleFactor(0.6)
                p.countLine(p.font(14)).foregroundStyle(p.pal.fg2)
            }
            .frame(maxWidth: 170 * k, alignment: .trailing)
            .padding(.top, 9 * k).padding(.trailing, 16 * k))
        case .gold:
            return AnyView(WidgetRing(p: p, z: 98).padding(.top, 7 * k)
                .padding(.trailing, p.show.dates ? 14 * k : 0))
        default:
            return AnyView(WidgetRing(p: p, z: 102).padding(.top, 7 * k)
                .padding(.trailing, p.show.dates ? 16 * k : 0))
        }
    }
}

/// Day strip's six times in a straight row.
private struct WidgetCells: View {
    let p: WidgetFace.Parts
    let width: CGFloat

    var body: some View {
        let k = p.k
        switch p.look {
        case .bands:
            // The prayer that counts is wider.
            let unit = width / (CGFloat(Prayer.allCases.count) + 0.45)
            HStack(spacing: 0) {
                ForEach(Prayer.allCases) { x in
                    AnyView(band(x, on: x == p.now.prayer)).frame(width: x == p.now.prayer ? unit * 1.45 : unit)
                }
            }
        case .simple:
            row { x, on in
                AnyView(cell(x, time: 17, weight: .semibold, name: 12, on: on)
                    .padding(.vertical, 5 * k)
                    .frame(maxWidth: .infinity)
                    .background(on ? p.pal.cur : .clear, in: RoundedRectangle(cornerRadius: 13 * k, style: .continuous)))
            }
            .padding(4 * k)
            .background(p.pal.card, in: RoundedRectangle(cornerRadius: 17 * k, style: .continuous))
            .padding(.horizontal, 8 * k).padding(.bottom, 8 * k)
        case .gold:
            row { x, on in
                AnyView(cell(x, time: 14, weight: .medium, name: 11, on: on)
                    .padding(.top, 6 * k)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .top) {
                        Circle().fill(on ? p.pal.acc : .clear).frame(width: 6 * k, height: 6 * k).offset(y: -3 * k)
                    })
            }
            .overlay(alignment: .top) { Rectangle().fill(p.pal.bar).frame(height: 1) }
            .padding(.horizontal, 12 * k).padding(.bottom, 9 * k)
        case .sunPath:
            row { x, on in AnyView(cell(x, time: 14, weight: .semibold, name: 11, on: on)) }
                .padding(.horizontal, 7 * k).padding(.bottom, 9 * k)
        default:
            row { x, on in
                AnyView(VStack(spacing: 1 * k) {
                    Capsule().fill(x.calm).frame(width: 22 * k, height: 3 * k).opacity(p.isPast(x) ? 0.68 : 1)
                    cell(x, time: 13, weight: .semibold, name: 10.5, on: on)
                }
                .padding(.top, 3 * k).padding(.bottom, 4 * k)
                .frame(maxWidth: .infinity)
                .background(on ? p.pal.cur : .clear, in: RoundedRectangle(cornerRadius: 9 * k, style: .continuous)))
            }
            .padding(.horizontal, 7 * k).padding(.bottom, 6 * k)
        }
    }

    private func row(_ content: @escaping (Prayer, Bool) -> AnyView) -> some View {
        HStack(spacing: 0) {
            ForEach(Prayer.allCases) { x in content(x, x == p.now.prayer).frame(maxWidth: .infinity) }
        }
    }

    private func cell(_ x: Prayer, time: CGFloat, weight: Font.Weight, name: CGFloat, on: Bool) -> some View {
        let accent = on && (p.look == .gold || p.look == .sunPath)
        return VStack(spacing: 0) {
            Text(p.time(x)).font(p.font(time, weight)).monospacedDigit().foregroundStyle(accent ? p.pal.acc : p.pal.fg)
            Text(p.name(x)).font(p.font(name, on ? .semibold : .medium))
                .foregroundStyle(accent ? p.pal.acc : on ? p.pal.fg : p.pal.fg2)
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .padding(.horizontal, 1)
        .opacity(p.isPast(x) ? 0.68 : 1)
    }

    private func band(_ x: Prayer, on: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(p.name(x)).font(p.font(on ? 15 : 11.5, .bold))
            Text(p.time(x)).font(p.font(on ? 27 : 18)).monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .foregroundStyle(.white)
        .padding(.leading, (on ? 10 : 5) * p.k).padding(.trailing, 2 * p.k).padding(.bottom, 11 * p.k)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .background(BandsPalette.calm(x))
    }
}

/// The six times going down: the right of Medium, and the lower part of Large.
private struct WidgetRows: View {
    let p: WidgetFace.Parts
    let height: CGFloat
    let big: Bool

    var body: some View {
        let k = p.k
        let count = CGFloat(Prayer.allCases.count)
        let bands = p.look == .bands
        // In Colour Bands the prayer that counts is taller.
        let unit = bands ? height / (count + 0.5) : height / count
        let list = VStack(spacing: 0) {
            ForEach(Prayer.allCases) { x in
                AnyView(row(x, on: x == p.now.prayer)).frame(height: bands && x == p.now.prayer ? unit * 1.5 : unit)
            }
        }
        if bands {
            list
        } else if p.look == .gold {
            list.overlay(alignment: big ? .top : .leading) {
                if big { Rectangle().fill(p.pal.bar).frame(height: 1) } else { Rectangle().fill(p.pal.bar).frame(width: 1) }
            }
        } else {
            list.background(p.pal.card).clipShape(RoundedRectangle(cornerRadius: 16 * k, style: .continuous))
        }
    }

    /// Name size, time size, for this look and size.
    private func sizes(_ on: Bool) -> (CGFloat, CGFloat) {
        switch p.look {
        case .bands: big ? (on ? (25, 33) : (20, 23)) : (on ? (16, 20) : (13, 15))
        case .simple: big ? (20, 22) : (14, 15.5)
        default: big ? (17, 18) : (13, 14)
        }
    }

    private func row(_ x: Prayer, on: Bool) -> some View {
        let k = p.k
        let bands = p.look == .bands, gold = p.look == .gold
        let (n, t) = sizes(on)
        let ink: Color = bands ? .white : gold && on ? p.pal.acc : p.pal.fg
        return HStack(spacing: 8 * k) {
            if gold {
                // On Medium the dot sits on the thin line itself.
                Circle().fill(on ? p.pal.acc : .clear).frame(width: 6 * k, height: 6 * k)
                    .padding(.leading, big ? 0 : -13 * k)
            } else if p.look != .simple && !bands {
                Capsule().fill(x.calm).frame(width: 3 * k, height: (big ? 19 : 14) * k)
            }
            Text(p.name(x)).font(p.font(n, bands ? .bold : on ? (gold ? .semibold : .bold) : .medium))
                .lineLimit(1).minimumScaleFactor(0.65)
            Spacer(minLength: 2)
            Text(p.time(x)).font(p.font(t, bands || gold ? .medium : .semibold)).monospacedDigit().fixedSize()
        }
        .foregroundStyle(ink)
        .opacity(!bands && p.isPast(x) ? 0.68 : 1)
        .padding(.leading, (bands ? (big ? 16 : 10) : 10) * k).padding(.trailing, (big ? 16 : 12) * k)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(bands ? BandsPalette.calm(x) : on && !gold ? p.pal.cur : .clear)
    }
}

// MARK: Drawings

/// The day as a ring with noon at the top: each prayer's period in its calm colour with a soft glow
/// (Centre Dial), or one thin gold line (Calm Gold), and a dot for now.
struct CalmRing: View {
    let day: PrayerDay
    let now: Date
    let timeZone: TimeZone
    /// Set for Calm Gold.
    var gold: Color?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if gold != nil {
            Canvas { ctx, size in draw(ctx, size, line: true, dot: true) }
        } else {
            ZStack {
                Canvas { ctx, size in draw(ctx, size, line: true, dot: false) }
                    .shadow(color: scheme == .dark ? Color(hex6: 0xFFBE78, 0.55) : Color(hex6: 0xBE783C, 0.38), radius: 5)
                Canvas { ctx, size in draw(ctx, size, line: false, dot: true) }
            }
        }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, line: Bool, dot: Bool) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let midnight = cal.startOfDay(for: day.time(.dhuhr))
        // Degrees from three o'clock, clockwise: midnight at the bottom.
        func angle(_ d: Date) -> Double { d.timeIntervalSince(midnight) / 86_400 * 360 + 90 }
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let stroke = gold == nil ? size.width * 0.088 : 1.6
        let r = size.width / 2 - (gold == nil ? stroke / 2 + 1 : 5)
        func arc(_ a0: Double, _ a1: Double) -> Path {
            var path = Path()
            path.addArc(center: c, radius: r, startAngle: .degrees(a0), endAngle: .degrees(a1), clockwise: false)
            return path
        }
        if line, let gold {
            ctx.stroke(arc(0, 360), with: .color(gold.opacity(0.5)), lineWidth: stroke)
        } else if line {
            let order = Prayer.allCases
            for (i, prayer) in order.enumerated() {
                let end = i + 1 < order.count ? angle(day.time(order[i + 1])) : angle(day.time(.fajr)) + 360
                ctx.stroke(arc(angle(day.time(prayer)) + 1, end - 1), with: .color(prayer.calm), lineWidth: stroke)
            }
        }
        guard dot else { return }
        let a = angle(now) * .pi / 180
        let k = gold == nil ? stroke * 0.56 : 4.5
        let circle = Path(ellipseIn: CGRect(x: c.x + cos(a) * r - k, y: c.y + sin(a) * r - k, width: k * 2, height: k * 2))
        ctx.fill(circle, with: .color(gold ?? .white))
        if gold == nil { ctx.stroke(circle, with: .color(Color(hex6: 0x3B4470)), lineWidth: 1.3) }
    }
}

/// Sun Path's curve: each prayer's dot sits above its own column in the row of times, and the sun
/// moves from one to the next.
struct SunStrip: View {
    let day: PrayerDay
    let now: Date
    let timeZone: TimeZone
    let pal: WidgetPal
    var small: Bool

    var body: some View {
        Canvas { ctx, size in
            let sx = size.width / WidgetSunCurve.width, sy = size.height / WidgetSunCurve.height
            func at(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * sx, y: p.y * sy) }
            func dot(_ p: CGPoint, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)) }
            var horizon = Path()
            horizon.move(to: at(CGPoint(x: 0, y: WidgetSunCurve.horizon)))
            horizon.addLine(to: at(CGPoint(x: WidgetSunCurve.width, y: WidgetSunCurve.horizon)))
            ctx.stroke(horizon, with: .color(pal.fg2.opacity(0.35)), lineWidth: 1)
            var path = Path()
            path.addLines(WidgetSunCurve.points.map(at))
            ctx.stroke(path, with: .color(pal.acc), lineWidth: 2.2)
            for (i, prayer) in Prayer.allCases.enumerated() {
                let d = dot(at(CGPoint(x: WidgetSunCurve.column(i), y: WidgetSunCurve.heights[i])), small ? 3 : 4)
                ctx.fill(d, with: .color(prayer.calm))
                ctx.stroke(d, with: .color(pal.fg), lineWidth: small ? 1 : 1.2)
            }
            let sun = at(WidgetSunCurve.sun(day: day, now: now, timeZone: timeZone))
            ctx.fill(dot(sun, small ? 10 : 13), with: .color(pal.acc.opacity(0.28)))
            ctx.fill(dot(sun, small ? 5.5 : 7), with: .color(pal.acc))
        }
        // The columns turn around in Arabic and Urdu, so the curve does too.
        .flipsForRightToLeftLayoutDirection(true)
        .accessibilityHidden(true)
    }
}

/// The shape of the Sun Path curve, on a 338 by 60 drawing. The same numbers are used on Android.
enum WidgetSunCurve {
    static let width: CGFloat = 338, height: CGFloat = 60, horizon: CGFloat = 33
    static let heights: [CGFloat] = [44, 33, 3, 17, 33, 44]
    static func column(_ i: Int) -> CGFloat { 7 + 54 * (CGFloat(i) + 0.5) }

    /// A smooth line through the edge, the six dots and the other edge.
    static let points: [CGPoint] = {
        let knots = [CGPoint(x: 0, y: 47)] + heights.enumerated().map { CGPoint(x: column($0.offset), y: $0.element) }
            + [CGPoint(x: width, y: 47)]
        var out = [knots[0]]
        for i in 0..<(knots.count - 1) {
            let a = knots[max(0, i - 1)], b = knots[i], c = knots[i + 1], d = knots[min(knots.count - 1, i + 2)]
            let h1 = CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6)
            let h2 = CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6)
            for step in 1...16 {
                let t = CGFloat(step) / 16, u = 1 - t
                let w0 = u * u * u, w1 = 3 * u * u * t, w2 = 3 * u * t * t, w3 = t * t * t
                out.append(CGPoint(x: w0 * b.x + w1 * h1.x + w2 * h2.x + w3 * c.x,
                                   y: w0 * b.y + w1 * h1.y + w2 * h2.y + w3 * c.y))
            }
        }
        return out
    }()

    /// Where the sun is: between the last prayer's column and the next one's, by the time gone.
    static func sun(day: PrayerDay, now: Date, timeZone: TimeZone) -> CGPoint {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let midnight = cal.startOfDay(for: day.time(.dhuhr))
        let stops = [midnight] + Prayer.allCases.map { day.time($0) } + [midnight.addingTimeInterval(86_400)]
        let xs = [0] + Prayer.allCases.indices.map(column) + [width]
        let i = min(stops.lastIndex { $0 <= now } ?? 0, stops.count - 2)
        let span = max(1, stops[i + 1].timeIntervalSince(stops[i]))
        let part = min(1, max(0, now.timeIntervalSince(stops[i]) / span))
        let x = xs[i] + (xs[i + 1] - xs[i]) * CGFloat(part)
        let j = max(1, points.firstIndex { $0.x >= x } ?? points.count - 1)
        let a = points[j - 1], b = points[j]
        let f = b.x > a.x ? (x - a.x) / (b.x - a.x) : 0
        return CGPoint(x: x, y: a.y + (b.y - a.y) * f)
    }
}

// MARK: Calm colours

extension Prayer {
    /// The prayer's colour on the widgets: the same hues, softer, with no bright orange.
    var calm: Color {
        switch self {
        case .fajr: Color(hex6: 0x809BE0)
        case .sunrise: Color(hex6: 0xECC778)
        case .dhuhr: Color(hex6: 0xDBA960)
        case .asr: Color(hex6: 0xCD8F66)
        case .maghrib: Color(hex6: 0xCF6B66)
        case .isha: Color(hex6: 0x7568CC)
        }
    }
}

extension BandsPalette {
    static func calm(_ prayer: Prayer) -> Color {
        switch prayer {
        case .fajr: Color(hex6: 0x336B5E)
        case .sunrise: Color(hex6: 0x7F8F47)
        case .dhuhr: Color(hex6: 0xA18431)
        case .asr: Color(hex6: 0xBD7237)
        case .maghrib: Color(hex6: 0xC9674F)
        case .isha: Color(hex6: 0xC04F59)
        }
    }
}

extension WidgetPal {
    /// The colours of the main widgets. `bar` is the thin gold line of Calm Gold.
    static func calm(_ style: TodayStyle) -> WidgetPal {
        let night = Color.white
        switch style.look {
        case .bands:
            return WidgetPal(fg: .wdyn(0x1D1D20, 0xF4F2EE), fg2: .wdyn(0x55555C, 0xC7C7CC), card: .clear, cur: .clear,
                             acc: .wdyn(0x1D1D20, 0xF4F2EE), bar: .clear, hero: .wdyn(0x1D1D20, 0xF4F2EE))
        case .gold:
            return WidgetPal(fg: .wdyn(0x151A45, 0xEEF0FA), fg2: .wdyn(0x5B6188, 0xA9B2D6), card: .clear, cur: .clear,
                             acc: .wdyn(0x8A6A14, 0xD4B25A), bar: .wdyn(Color(hex6: 0x8A6A14, 0.3), Color(hex6: 0xD4B25A, 0.3)),
                             hero: .wdyn(0x151A45, 0xEEF0FA))
        default:
            return WidgetPal(fg: .wdyn(Color(hex6: 0x151A45), night), fg2: .wdyn(Color(hex6: 0x454B78), night.opacity(0.86)),
                             card: .wdyn(night.opacity(0.62), night.opacity(0.12)),
                             cur: .wdyn(Color(hex6: 0x151A45, 0.11), night.opacity(0.2)),
                             acc: .wdyn(0x96603A, 0xF7CFA8), bar: .clear, hero: .wdyn(0x4B3CBF, 0xCDC6FF))
        }
    }
}
