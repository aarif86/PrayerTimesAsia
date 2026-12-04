import SwiftUI

/// The prayer tracker: the streak, a pause for haid, nifas or illness, and a
/// month at a glance. Everything here stays on this phone.
struct TrackerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Months back from this one (0 = this month).
    @State private var monthsBack = 0
    /// The rug opened large. One cover for the whole screen, so rows being rebuilt cannot close it.
    @State private var viewing: RugViewing?
    /// A past day opened to tick prayers (from the yesterday line or a month circle).
    @State private var dayPick: DayPick?

    private static let pink = Color(red: 0.88, green: 0.42, blue: 0.54)

    var body: some View {
        if !model.prefs.trackerEnabled {
            TrackerOffCard()
        } else {
            trackerBody
        }
    }

    private var trackerBody: some View {
        NavigationStack {
            List {
                Section { HadithView(id: .river).hadithRow() }
                Section { ring }
                if let y = catchUp {
                    Section { catchUpRow(y) }
                }
                Section {
                    if model.trackerPaused {
                        Button { model.endTrackerPause() } label: { Label(W("tracker.endPause"), systemImage: "play.fill") }
                    } else {
                        Button { model.pauseTracker() } label: { Label(W("phone.tracker.pauseHaid"), systemImage: "pause.fill") }
                        Button { model.toggleExcused(.now) } label: {
                            Label(model.isExcused(.now) ? W("phone.tracker.restUndo") : W("phone.tracker.restToday"), systemImage: "moon.zzz.fill")
                        }
                        .tint(Self.pink)
                    }
                } footer: {
                    if let since = model.prefs.trackerPausedSince {
                        Text(W("tracker.pausedSince", ["date": Self.label(since)]))
                    } else {
                        Text(W("phone.tracker.pauseHaidHelp") + "\n\n" + W("phone.tracker.illness"))
                    }
                }
                if model.trackerPaused {
                    Section { HadithView(id: .illness, style: .line).hadithRow() }
                }

                RugSections(viewing: $viewing)

                Section {
                    month
                } footer: {
                    Text(W("tracker.dayTapHelp") + "\n\n" + W("phone.tracker.holdHelp") + "\n\n" + W("phone.tracker.howTo"))
                }
            }
            .navigationTitle(W("settings.trackerOn"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
        .sheet(item: $dayPick) { pick in
            TrackerDaySheet(key: pick.id).environment(model)
                .presentationDetents([.medium])
        }
        .fullScreenCover(item: $viewing) { v in
            RugViewer(rug: v.rug, year: v.year, fraction: v.fraction)
        }
    }

    // MARK: Ring

    private var todayPrayed: Int { model.trackerDay(model.dayKey(.now)).prayed }

    /// Today as five arcs, one for each prayer, with the streak as the big number.
    private var ring: some View {
        let n = todayPrayed
        let five = Prayer.obligatory.count
        return VStack(spacing: 8) {
            ZStack {
                ForEach(0..<five, id: \.self) { i in
                    RingArc(index: i)
                        .stroke(i < n ? Theme.accent : Color.primary.opacity(0.14), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                }
                VStack(spacing: 2) {
                    if model.trackerPaused {
                        Image(systemName: "pause.fill").font(.title3).foregroundStyle(Theme.accent)
                    } else if n >= five {
                        Image(systemName: "checkmark").font(.title3.bold()).foregroundStyle(Theme.accent)
                    }
                    Text("\(model.streak)").font(.system(size: 52, weight: .bold, design: .rounded)).monospacedDigit()
                    Text(W("tracker.streakLabel")).font(.subheadline).foregroundStyle(.secondary)
                    Text(W("tracker.todayOfFive", ["n": n])).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(width: 190, height: 190)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.streak) \(W("tracker.streakLabel")). \(W("tracker.todayOfFive", ["n": n]))")
            if n >= five { Text(W("tracker.allFiveToday")).font(.caption).foregroundStyle(Theme.accent) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: Yesterday

    private var yesterdayKey: String { model.dayKey(model.noon(.now, plus: -1)) }

    /// Yesterday, when it is not complete and not a rest day. Not shown to someone with no history yet.
    private var catchUp: (key: String, prayed: Int)? {
        guard !model.trackerPaused else { return nil }
        let key = yesterdayKey
        let d = model.trackerDay(key)
        guard !d.excused, d.prayed < Prayer.obligatory.count else { return nil }
        guard d.prayed > 0 || model.prefs.prayedLog.keys.contains(where: { $0 < key }) else { return nil }
        return (key, d.prayed)
    }

    private func catchUpRow(_ y: (key: String, prayed: Int)) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(W("tracker.catchupTitle", ["n": y.prayed])).font(.subheadline.weight(.semibold))
                Text(W("tracker.catchupHint")).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button(W("tracker.catchupButton")) { dayPick = DayPick(id: y.key) }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .controlSize(.small)
                .fixedSize()
        }
        .padding(.vertical, 4)
    }

    // MARK: Month

    private var shown: (year: Int, month: Int) {
        let today = model.dayKey(.now).split(separator: "-").compactMap { Int($0) }
        let total = today[0] * 12 + (today[1] - 1) - monthsBack
        return (total / 12, total % 12 + 1)
    }

    private var month: some View {
        let (y, m) = shown
        let today = model.dayKey(.now)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let first = cal.date(from: DateComponents(year: y, month: m, day: 1))!
        let count = cal.range(of: .day, in: .month, for: first)!.count
        let lead = (cal.component(.weekday, from: first) + 5) % 7 // Monday first
        let keys: [String?] = Array(repeating: nil, count: lead) + (1...count).map { String(format: "%04d-%02d-%02d", y, m, $0) }
        let past = keys.compactMap { $0 }.filter { $0 <= today }
        let days = past.map { model.trackerDay($0) }
        let excused = days.filter { $0.excused }.count
        let prayed = days.filter { !$0.excused }.reduce(0) { $0 + $1.prayed }
        let counted = (past.count - excused) * Prayer.obligatory.count
        return VStack(spacing: 12) {
            HStack {
                Button { monthsBack += 1 } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel(W("tracker.prevMonth"))
                Spacer()
                Text(first.formatted(.dateTime.month(.wide).year().locale(AppWords.formatLocale))).font(.headline)
                Spacer()
                Button { monthsBack -= 1 } label: { Image(systemName: "chevron.right") }
                    .disabled(monthsBack == 0)
                    .accessibilityLabel(W("tracker.nextMonth"))
            }
            .buttonStyle(.borderless)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(.caption).foregroundStyle(.secondary)
                }
                ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                    if let key { dayCell(key, today: today) } else { Color.clear.frame(height: 38) }
                }
            }
            HStack(spacing: 14) {
                Label(W("tracker.allFive"), systemImage: "circle.fill").foregroundStyle(.green)
                Label(W("tracker.some"), systemImage: "circle.lefthalf.filled").foregroundStyle(.green)
                Label(W("phone.tracker.legendMadeUp"), systemImage: "circle.dashed").foregroundStyle(.green)
                Label(W("phone.tracker.legendRest"), systemImage: "moon.zzz.fill").foregroundStyle(Self.pink)
            }
            .font(.caption)
            Group {
                if counted > 0 {
                    Text(W("tracker.tickedOf", ["n": prayed, "total": counted])) + Text(excused > 0 ? " · " + W("tracker.excusedDays", ["n": excused]) : "").foregroundColor(.secondary)
                } else {
                    Text(W("tracker.nothing"))
                }
            }
            .font(.subheadline)
        }
        .padding(.vertical, 6)
    }

    private func dayCell(_ key: String, today: String) -> some View {
        let d = model.trackerDay(key)
        let n = Int(key.suffix(2)) ?? 0
        let future = key > today
        let full = d.prayed >= Prayer.obligatory.count
        let made = model.madeUpCount(key)
        return ZStack {
            if future {
                Text("\(n)").foregroundStyle(.tertiary)
            } else if full {
                Circle().fill(.green)
                Text("\(n)").fontWeight(.semibold).foregroundStyle(.white)
            } else if d.excused {
                Circle().fill(Self.pink.opacity(0.28))
                Image(systemName: "moon.zzz.fill").font(.caption).foregroundStyle(Self.pink)
            } else {
                Circle().stroke(Color.primary.opacity(0.14), lineWidth: 3)
                Circle().trim(from: 0, to: CGFloat(d.prayed) / CGFloat(Prayer.obligatory.count))
                    .stroke(.green, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                Text("\(n)")
            }
            if !future && !d.excused && made > 0 {
                Circle().strokeBorder(full ? Color.white.opacity(0.85) : Color.green, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).padding(4)
            }
            if key == today { Circle().stroke(.orange, lineWidth: 2).padding(-3) }
        }
        .font(.footnote.monospacedDigit())
        .frame(width: 38, height: 38)
        .contentShape(Circle())
        .onTapGesture { if !future && key < today { dayPick = DayPick(id: key) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(n): \(future ? W("tracker.notYet") : d.excused ? W("phone.tracker.restDayLabel") : made > 0 ? W("phone.tracker.ofFiveToday", ["n": d.prayed, "m": made]) : W("tracker.ofFive", ["n": d.prayed]))")
    }

    private static func label(_ key: String) -> String {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return key }
        let months = { () -> [String] in let f = DateFormatter(); f.locale = AppWords.formatLocale; return f.shortMonthSymbols }()
        return "\(p[2]) \(months[p[1] - 1])"
    }
}

/// One of the five arcs of today's ring.
private struct RingArc: Shape {
    let index: Int
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2 - 6
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: .degrees(-90 + Double(index) * 72 + 7),
                 endAngle: .degrees(-90 + Double(index + 1) * 72 - 7), clockwise: false)
        return p
    }
}


/// Shown instead of the tracker while it is switched off: tick the five prayers, and a rug is the reward for
/// staying consistent. A real-looking Fajr row ticks, then the sample rug weaves itself. Nothing here is saved.
struct TrackerOffCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ticked = false
    @State private var woven = 0.06

    private var rug: RugInfo? { Rugs.order(RugCatalog.all, country: model.rugCountry).first }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack(alignment: .center, spacing: 16) {
                    if let rug {
                        RugImage(rug: rug, fraction: woven).frame(width: 104)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(W("rug.pitchTick")).font(.title3)
                        fajrRow
                        Text(W("rug.pitchEarn")).font(.title3.weight(.semibold))
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Text(W("rug.pitchPrivate")).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                Button { model.prefs.trackerEnabled = true } label: {
                    Text(W("common.turnOn")).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                Button { dismiss() } label: {
                    Text(W("common.notNow")).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                Spacer(minLength: 0)
            }
            .padding(20)
            .navigationTitle(W("settings.trackerOn"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .task {
            if reduceMotion { ticked = true; woven = 0.62; return }
            try? await Task.sleep(nanoseconds: 900_000_000)
            withAnimation(.spring(duration: 0.35)) { ticked = true }
            try? await Task.sleep(nanoseconds: 400_000_000)
            withAnimation(.easeOut(duration: 2.4)) { woven = 0.62 }
        }
    }

    /// The same look as a Prayer screen row: the prayer's colour bar, its name, the gold tick and the time.
    private var fajrRow: some View {
        let time = model.day(containing: .now)?.time(.fajr)
        return HStack(spacing: 8) {
            Capsule().fill(Prayer.fajr.tint).frame(width: 3, height: 26)
            Text(Prayer.fajr.name(model.naming)).font(.headline)
            Image(systemName: ticked ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(ticked ? Theme.accentText : Color.secondary)
                .symbolEffect(.bounce, value: ticked)
            Spacer(minLength: 4)
            if let time { Text(model.formatted(time)).font(.title3.weight(.semibold)).monospacedDigit() }
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .background(Prayer.fajr.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Prayer.fajr.tint.opacity(0.45), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// A day picked in the tracker.
struct DayPick: Identifiable { let id: String }

/// One past day with its five prayers: tap to tick, press and hold for made up.
struct TrackerDaySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let key: String

    private var date: Date {
        let p = key.split(separator: "-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = model.timeZone
        return cal.date(from: DateComponents(year: p.count == 3 ? p[0] : 2000, month: p.count == 3 ? p[1] : 1, day: p.count == 3 ? p[2] : 1, hour: 12)) ?? .now
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Prayer.obligatory, id: \.self) { prayer in row(prayer) }
                } footer: {
                    Text(W("phone.tracker.holdHelp"))
                }
            }
            .navigationTitle(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(AppWords.formatLocale)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
    }

    private func row(_ prayer: Prayer) -> some View {
        let d = date
        let prayed = model.isPrayed(prayer, on: d)
        let madeUp = model.isMadeUp(prayer, on: d)
        return HStack {
            Text(prayer.name(model.naming, isFriday: model.isFriday(d))).font(.title3)
            Spacer()
            Image(systemName: prayed ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(prayed ? Color.green : Color.secondary)
                .overlay { if madeUp { Circle().strokeBorder(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).padding(3) } }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.snappy) { model.togglePrayed(prayer, on: d) } }
        .onLongPressGesture { model.toggleMadeUp(prayer, on: d) }
        .sensoryFeedback(.success, trigger: prayed) { _, new in new }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(prayed ? W("tracker.allFive") : "")
        .accessibilityAction(named: prayed ? W("phone.tracker.markNot") : W("phone.tracker.mark")) { model.togglePrayed(prayer, on: d) }
        .accessibilityAction(named: W("phone.tracker.madeUp")) { model.toggleMadeUp(prayer, on: d) }
    }
}
