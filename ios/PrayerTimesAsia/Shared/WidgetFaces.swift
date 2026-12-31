import SwiftUI

/// Words every widget face shares.
enum WidgetText {
    /// "19m" or "1h 5m", the same words as the Prayer screen list, rounded up to the minute. The
    /// widget gets a new picture every minute, so there are no ticking seconds.
    static func short(_ from: Date, _ until: Date) -> String {
        let s = max(0, Int(until.timeIntervalSince(from).rounded(.up)))
        let minutes = max(1, (s + 59) / 60)
        let h = minutes / 60, m = minutes % 60
        return h > 0 ? "\(h)\(W("phone.unit.h")) \(m)\(W("phone.unit.m"))" : "\(m)\(W("phone.unit.m"))"
    }

    /// Where the number ticks live ("16:42"): the last hour before a prayer. Outside it the hours and
    /// minutes read "1h 5m". iPhone often delays a widget's refresh, and a number drawn per minute then
    /// stays behind the app (28m on the widget, 16m in the app); a live timer never does.
    /// A live timer cannot show a stale number, even when iPhone delays a widget refresh.
    static let roomyWindow: TimeInterval = 3600
    static let tightWindow: TimeInterval = 3600

    static func countdown(_ from: Date, _ until: Date, window: TimeInterval = roomyWindow, live: Bool = true,
                          counts: Bool = true) -> Text {
        let left = until.timeIntervalSince(from)
        if live && left > 0 && left <= window {
            return Text(timerInterval: from...until, pauseTime: nil, countsDown: true, showsHours: false).monospacedDigit()
        }
        if counts, countsItself, left > 0, #available(iOS 18.0, macCatalyst 18.0, *) {
            // Rounded up to the minute like `short`. Not `.durationOffset`: that writes "-1h 15m".
            return Text(.dateRange(endingAt: until.addingTimeInterval(59)),
                        format: .components(style: .narrow, fields: [.hour, .minute]).locale(AppWords.formatLocale))
        }
        return Text(short(from, until))
    }

    /// From iOS 18 iPhone's own clock counts "1h 15m" down, so it is right even when a redraw comes late (it was up
    /// to five minutes behind). Before iOS 18 it can only count with running seconds. Urdu and Bengali keep our own
    /// short words, because iPhone writes theirs out in full and they do not fit. Turkish does too: iPhone's short
    /// forms differ from ours and can look like seconds.
    ///
    /// iPhone writes the count in the phone's own language and digits, whatever we ask for (seen on a simulator).
    /// When the app is set to another language it would mix two, so then our own words stay.
    static var countsItself: Bool {
        guard #available(iOS 18.0, macCatalyst 18.0, *) else { return false }
        return sameWords(app: AppWords.formatLocale, phone: Locale(identifier: Locale.preferredLanguages.first ?? "en"))
    }

    static func sameWords(app: Locale, phone: Locale) -> Bool {
        let code = app.language.languageCode?.identifier ?? "en"
        return code == phone.language.languageCode?.identifier && app.numberingSystem == phone.numberingSystem
            && !["ur", "bn", "tr"].contains(code)
    }

    static func timeParts(_ s: WidgetSnapshot, _ date: Date) -> (time: String, suffix: String?) {
        let time = WidgetDates.text(date, s.use24Hour ? "HH:mm" : "h:mm", s.timeZone)
        return (time, s.use24Hour ? nil : WidgetDates.text(date, "a", s.timeZone))
    }

    /// The prayer that carries the live "in 1:23:45": the next prayer's, or once the
    /// next is tomorrow's Subuh, the one we are in ("Subuh in 7:12:03").
    static func countdownRow(_ s: WidgetSnapshot, day: PrayerDay, date: Date) -> (prayer: Prayer, label: String, until: Date)? {
        guard let next = s.next(after: date) else { return nil }
        if abs(day.time(next.prayer).timeIntervalSince(next.time)) < 60 { return (next.prayer, "in", next.time) }
        guard let current = s.current(at: date)?.prayer else { return nil }
        return (current, "\(s.name(next.prayer, at: next.time)) in", next.time)
    }

    /// Ticks by itself between timeline entries.
    static func countdown(_ label: String, _ date: Date, _ until: Date, live: Bool = true, counts: Bool = true) -> Text {
        Text("\(label) ") + WidgetText.countdown(date, until, window: WidgetText.tightWindow, live: live, counts: counts).monospacedDigit()
    }
}

/// The prayer list: six rows, the next prayer highlighted with its live countdown.
/// Colour Bands draws full-width bands instead of a card.
struct WidgetList: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let date: Date
    let style: TodayStyle
    var size: CGFloat
    var compact: Bool
    /// False where live timers must not run.
    var live: Bool = true
    /// False on the Lock Screen card: nothing redraws it when a prayer ends, and the count would run on past zero.
    var counts: Bool = true

    var body: some View {
        let pal = WidgetPal.of(style)
        let hit = WidgetText.countdownRow(snapshot, day: day, date: date)
        if style.look == .bands {
            VStack(spacing: 0) {
                ForEach(Prayer.allCases) { prayer in
                    AnyView(band(prayer, hit: hit?.prayer == prayer ? hit : nil))
                }
            }
        } else {
            VStack(spacing: 0) {
                ForEach(Prayer.allCases) { prayer in
                    AnyView(row(prayer, pal: pal, hit: hit?.prayer == prayer ? hit : nil))
                }
            }
            .background(pal.card, in: RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: compact ? 12 : 16, style: .continuous))
        }
    }

    private func row(_ prayer: Prayer, pal: WidgetPal, hit: (prayer: Prayer, label: String, until: Date)?) -> some View {
        let time = day.time(prayer)
        let parts = WidgetText.timeParts(snapshot, time)
        let passed = time <= date && hit == nil
        let gold = style.look == .gold
        return HStack(spacing: 8) {
            if gold {
                Circle().fill(pal.acc).frame(width: 7, height: 7).opacity(hit == nil ? 0 : 1)
            } else {
                Capsule().fill(prayer.tint).frame(width: 3, height: size + 3)
            }
            Text(snapshot.name(prayer, at: time))
                .font(.system(size: size, weight: hit == nil ? .medium : .bold)).lineLimit(1)
            if let hit, !compact {
                WidgetText.countdown(hit.label, date, hit.until, live: live, counts: counts)
                    .font(.system(size: size * 0.72, weight: .bold)).foregroundStyle(pal.acc).lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 2)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(parts.time).font(.system(size: size, weight: .medium, design: .rounded)).monospacedDigit()
                if let suffix = parts.suffix {
                    Text(suffix).font(.system(size: size * 0.62, weight: .bold, design: .rounded)).foregroundStyle(pal.fg2)
                }
            }
            .fixedSize()
        }
        .padding(.horizontal, compact ? 8 : 12)
        .frame(maxHeight: .infinity)
        .background(hit == nil ? Color.clear : pal.cur)
        .opacity(passed ? 0.6 : 1)
    }

    private func band(_ prayer: Prayer, hit: (prayer: Prayer, label: String, until: Date)?) -> some View {
        let time = day.time(prayer)
        let parts = WidgetText.timeParts(snapshot, time)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(snapshot.name(prayer, at: time)).font(.system(size: size, weight: .bold)).lineLimit(1)
            if let hit, !compact {
                WidgetText.countdown(hit.label, date, hit.until, live: live, counts: counts)
                    .font(.system(size: size * 0.6, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 2)
            Text(parts.time).font(.system(size: size * 1.2, weight: .light)).monospacedDigit()
            if let suffix = parts.suffix { Text(suffix).font(.system(size: size * 0.75, weight: .light)) }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, compact ? 10 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BandsPalette.color(prayer))
    }
}

/// The ring with the countdown inside: the rainbow Day Dial (Centre Dial) or Calm Gold's
/// thin gold ring.
struct WidgetDialFace: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let date: Date
    let pal: WidgetPal
    let gold: Bool
    let size: CGFloat
    /// Overrides what the ring says (Ramadan: "Berbuka"); nil is the next prayer.
    var title: String? = nil
    var target: Date? = nil
    var live: Bool = true
    var counts: Bool = true

    var body: some View {
        let next = snapshot.next(after: date)
        let lead = PrayerLead(current: snapshot.current(at: date), next: next)
        ZStack {
            if gold {
                GoldRing(day: day, now: date, timeZone: snapshot.timeZone, gold: pal.acc)
                    .shadow(color: pal.acc.opacity(0.55), radius: 7)
            } else {
                DialRing(day: day, now: date, timeZone: snapshot.timeZone, ink: pal.fg)
                    .shadow(color: pal.acc.opacity(0.5), radius: 6)
            }
            if let until = target ?? next?.time, let lead {
                let isNext = title != nil || lead.isNext
                let name = title ?? snapshot.name(lead.prayer, at: lead.time)
                let timer = WidgetText.countdown(date, until, window: size >= 140 ? WidgetText.roomyWindow : WidgetText.tightWindow, live: live, counts: counts)
                VStack(spacing: 0) {
                    Text(isNext ? "Next prayer" : "Now \(name)")
                        .font(.system(size: size * 0.075, weight: .medium)).foregroundStyle(pal.fg2)
                    timer.font(.system(size: size * 0.22, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(gold ? pal.acc : pal.fg)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(isNext ? "until \(name)" : W("today.leftLabel"))
                        .font(.system(size: size * 0.075, weight: .medium)).foregroundStyle(pal.fg2)
                }
                .multilineTextAlignment(.center)
                .frame(width: size * 0.72)
                .foregroundStyle(pal.fg)
                .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Sun Path's top: the prayer with a coloured dot, and the countdown in a pill.
struct WidgetSunHero: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let date: Date
    let pal: WidgetPal
    var big: Bool
    var title: String? = nil
    var target: Date? = nil
    var live: Bool = true
    var counts: Bool = true

    var body: some View {
        let next = snapshot.next(after: date)
        let lead = PrayerLead(current: snapshot.current(at: date), next: next)
        VStack(alignment: .leading, spacing: 3) {
            if let lead {
                HStack(spacing: 6) {
                    Circle().fill(lead.prayer.tint).frame(width: big ? 10 : 8, height: big ? 10 : 8)
                    Text(title ?? snapshot.name(lead.prayer, at: lead.time))
                        .font(.system(size: big ? 30 : 24, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            if let until = target ?? next?.time {
                let label = title != nil || lead?.isNext == true ? "in" : "\(snapshot.name(next?.prayer ?? .fajr, at: until)) in"
                WidgetText.countdown(label, date, until, live: live, counts: counts)
                    .font(.system(size: big ? 14 : 12, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(pal.card, in: Capsule())
                    .shadow(color: pal.acc.opacity(0.35), radius: 5)
            }
        }
    }
}

/// Big and Simple's hero: the prayer in big violet, the countdown under it.
struct WidgetSimpleHero: View {
    let snapshot: WidgetSnapshot
    let date: Date
    let pal: WidgetPal
    var nameSize: CGFloat
    var countSize: CGFloat
    var title: String? = nil
    var target: Date? = nil
    var live: Bool = true
    var counts: Bool = true

    var body: some View {
        let next = snapshot.next(after: date)
        let lead = PrayerLead(current: snapshot.current(at: date), next: next)
        VStack(spacing: 0) {
            if let lead {
                Text(title ?? snapshot.name(lead.prayer, at: lead.time))
                    .font(.system(size: nameSize, weight: .bold, design: .rounded)).foregroundStyle(pal.hero)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            if let until = target ?? next?.time {
                let label = title != nil || lead?.isNext == true ? "in" : "\(snapshot.name(next?.prayer ?? .fajr, at: until)) in"
                WidgetText.countdown(label, date, until, live: live, counts: counts)
                    .font(.system(size: countSize, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    // A live timer would otherwise stretch the pill across the whole widget.
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 14).padding(.vertical, 3)
                    .background(pal.cur, in: Capsule())
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}
