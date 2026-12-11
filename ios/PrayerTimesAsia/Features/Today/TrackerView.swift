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
    /// The day opened from the month, to see or fix its prayers.
    @State private var openDay: DayPick?

    private static let pink = Color(red: 0.88, green: 0.42, blue: 0.54)
    private static let amber = Color(red: 0.76, green: 0.46, blue: 0.10)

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
                Section {
                    if model.prefs.musafirEnabled, model.musafirStatus?.isTraveller == true { travellingNote }
                    today
                    if let y = catchUp { catchUpRow(y) }
                    madeUpRows
                    restRow
                    fastsRow
                } header: {
                    Text(W("tracker.sectionToday"))
                } footer: {
                    if !model.trackerPaused { Text(W("cal.madeUpHelp")) }
                }
                RugSections(viewing: $viewing)
                Section {
                    month
                } header: {
                    Text(W("tracker.sectionMonth"))
                }
                Section {
                    NavigationLink { TrackerHowPage() } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(W("tracker.howItWorks"))
                            Text(W("tracker.howSub")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    NavigationLink { TrackerPage() } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(W("tracker.settingsTitle"))
                            Text(W("tracker.settingsSub")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(W("tracker.sectionHelp"))
                }
            }
            .task { model.ensureTrackerStart() }
            .navigationTitle(W("settings.trackerOn"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
        .sheet(item: $openDay) { d in TrackerDaySheet(key: d.key) }
        .fullScreenCover(item: $viewing) { v in
            RugViewer(rug: v.rug, year: v.year, fraction: v.fraction, note: v.note, allowShare: v.allowShare,
                      onWeave: v.canWeave ? { model.chooseRug(v.rug.id) } : nil)
        }
    }

    // MARK: Today

    /// Only while someone is a traveller: tick as usual, joined prayers count as on time.
    private var travellingNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "suitcase.rolling.fill").foregroundStyle(.secondary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(W("journey.trackerTitle")).font(.subheadline.weight(.semibold))
                Text(W("journey.trackerBody")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var todayPrayed: Int { model.trackerDay(model.dayKey(.now)).prayed }

    /// Yesterday, when it can still be fixed, is not complete and is not a rest day. Never shown before the count started.
    private var catchUp: (key: String, prayed: Int)? {
        guard !model.trackerPaused else { return nil }
        let key = model.dayKey(model.noon(.now, plus: -1))
        guard model.canEditDay(key) else { return nil }
        let d = model.trackerDay(key)
        guard !d.excused, d.prayed < Prayer.obligatory.count else { return nil }
        return (key, d.prayed)
    }

    private func catchUpRow(_ y: (key: String, prayed: Int)) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(W("tracker.catchupTitle", ["n": y.prayed])).font(.subheadline.weight(.semibold))
                Text(W("tracker.catchupHint")).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button(W("tracker.catchupButton")) { openDay = DayPick(key: y.key) }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .controlSize(.small)
                .fixedSize()
        }
        .padding(.vertical, 4)
    }

    /// The streak ring with today's five prayers beside it, ticked right here.
    private var today: some View {
        let n = todayPrayed
        let five = Prayer.obligatory.count
        let day = model.day(containing: .now)
        return HStack(alignment: .center, spacing: 16) {
            ZStack {
                ForEach(0..<five, id: \.self) { i in
                    RingArc(index: i)
                        .stroke(i < n ? Theme.accent : Color.primary.opacity(0.14), style: StrokeStyle(lineWidth: 7, lineCap: .round))
                }
                VStack(spacing: 0) {
                    Text("\(model.streak)").font(.system(size: 32, weight: .bold, design: .rounded)).monospacedDigit()
                    Text(W("tracker.streakLabel")).font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 96, height: 96)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.streak) \(W("tracker.streakLabel"))")
            VStack(alignment: .leading, spacing: 8) {
                Text(model.trackerPaused ? W("tracker.pausedShort") : W("tracker.todayOfFive", ["n": n])).font(.subheadline.weight(.semibold))
                HStack(spacing: 6) {
                    ForEach(Prayer.obligatory, id: \.self) { p in
                        let time = day?.time(p) ?? .distantFuture
                        TrackerTick(prayer: p, date: time, enabled: time <= Date.now)
                    }
                }
                Text(W("tracker.tickHint")).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: Month

    private var shown: (year: Int, month: Int) {
        let today = model.trackerToday.split(separator: "-").compactMap { Int($0) }
        let total = today[0] * 12 + (today[1] - 1) - monthsBack
        return (total / 12, total % 12 + 1)
    }

    private var month: some View {
        let (y, m) = shown
        let today = model.trackerToday
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let first = cal.date(from: DateComponents(year: y, month: m, day: 1))!
        let count = cal.range(of: .day, in: .month, for: first)!.count
        let lead = (cal.component(.weekday, from: first) + 5) % 7 // Monday first
        let keys: [String?] = Array(repeating: nil, count: lead) + (1...count).map { String(format: "%04d-%02d-%02d", y, m, $0) }
        // Days before the count started are not counted at all, so nothing reads as unticked.
        let past = keys.compactMap { $0 }.filter { $0 <= today && model.fairState($0) != .beforeStart }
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
            Group {
                if counted > 0 {
                    Text(W("tracker.tickedOf", ["n": prayed, "total": counted]) + (excused > 0 ? " · " + W("tracker.excusedDays", ["n": excused]) : ""))
                } else {
                    Text(W("tracker.nothing"))
                }
            }
            .font(.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(.caption).foregroundStyle(.secondary)
                }
                ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                    if let key { dayCell(key, today: today) } else { Color.clear.frame(height: 38) }
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 8) {
                Label(W("tracker.allFive"), systemImage: "circle.fill").foregroundStyle(Theme.accent)
                Label(W("tracker.some"), systemImage: "circle.dashed").foregroundStyle(Self.amber)
                if !model.prefs.restDaysHidden {
                    Label(W("phone.tracker.legendRest"), systemImage: "moon.zzz.fill").foregroundStyle(Self.pink)
                }
                Label(W("cal.canFix"), systemImage: "circle").foregroundStyle(Theme.accent)
                Label(W("cal.beforeStart"), systemImage: "circle.dotted").foregroundStyle(.secondary)
            }
            .font(.caption)
            Text(W("tracker.forgot") + (model.prefs.trackerStart.map { " " + W("cal.startNote", ["date": Self.label($0)]) } ?? ""))
                .font(.footnote).multilineTextAlignment(.leading)
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.vertical, 6)
    }

    private func dayCell(_ key: String, today: String) -> some View {
        let state = model.fairState(key)
        let d = model.trackerDay(key)
        let n = Int(key.suffix(2)) ?? 0
        let future = state == .future
        let before = state == .beforeStart
        let full = d.prayed >= Prayer.obligatory.count
        let made = model.madeUpCount(key)
        let partial = !full && !d.excused && d.prayed > 0 && key != today
        let cell = ZStack {
            if future {
                Text("\(n)").foregroundStyle(.tertiary)
            } else if before {
                // Before the count started: greyed, nothing to tick.
                Circle().strokeBorder(Color.primary.opacity(0.10), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                Text("\(n)").foregroundStyle(.tertiary)
            } else if full {
                Circle().fill(made > 0 ? Theme.accent.opacity(0.35) : Theme.accent)
                Text("\(n)").fontWeight(.semibold).foregroundStyle(made > 0 ? Color.primary : Color.white)
            } else if d.excused {
                Circle().fill(Self.pink.opacity(0.28))
                Image(systemName: "moon.zzz.fill").font(.caption).foregroundStyle(Self.pink)
            } else if partial {
                Circle().strokeBorder(Self.amber, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                Text("\(n)").fontWeight(.semibold).foregroundStyle(Self.amber)
            } else {
                Circle().fill(Color.primary.opacity(0.06))
                Text("\(n)")
            }
            if !future && !before && !d.excused && made > 0 {
                Circle().strokeBorder(full ? Color.white.opacity(0.85) : Color.green, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])).padding(4)
            }
            // A thin gold ring marks the days that can still be fixed. Today has a stronger one.
            if state == .open { Circle().strokeBorder(Theme.accent, lineWidth: key == today ? 3 : 1.5).padding(-3) }
        }
        .font(.footnote.monospacedDigit())
        .frame(width: 38, height: 38)
        let label = "\(n): \(future || before ? W("tracker.notYet") : d.excused ? W("phone.tracker.restDayLabel") : made > 0 ? W("phone.tracker.ofFiveToday", ["n": d.prayed, "m": made]) : W("tracker.ofFive", ["n": d.prayed]))"
        return Group {
            if future || before {
                cell.accessibilityElement(children: .ignore).accessibilityLabel(label)
            } else {
                Button { openDay = DayPick(key: key) } label: { cell.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
                    .accessibilityHint(W("tracker.openDayHint"))
                    .accessibilityAddTraits(.isButton)
            }
        }
    }

    /// "Made up today": an earlier prayer prayed today. Weaves a thread only while today has room. Never shown as missed.
    @ViewBuilder
    private var madeUpRows: some View {
        if !model.trackerPaused {
            Button { withAnimation(.snappy) { model.addMadeUpToday() } } label: {
                Text(W("cal.madeUpButton")).font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(CalmButtonStyle())
            .disabled(model.madeUpTodayCount(model.trackerToday) >= Prayer.obligatory.count)
            let n = model.madeUpTodayCount(model.trackerToday)
            if n > 0 {
                HStack {
                    Text(W("cal.madeUpCount", ["n": n])).font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Button { withAnimation(.snappy) { model.removeMadeUpToday() } } label: { Text(W("phone.tracker.madeUpUndo")) }
                        .font(.subheadline).buttonStyle(.borderless)
                }
            }
        }
    }

    /// Fasts still to make up, one number. Open to everyone, since travel and illness owe fasts too.
    private var fastsRow: some View {
        let n = model.fastsToMakeUp.total
        return NavigationLink { TrackerFastsPage() } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(W("fasts.title"))
                Text(n == 0 ? W("fasts.rowNone") : W(n == 1 ? "fasts.rowSome_one" : "fasts.rowSome", ["n": n])).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// One row for haid and nifas, with what it means right now. Gone for good when the person hides rest days.
    @ViewBuilder
    private var restRow: some View {
        if !model.prefs.restDaysHidden {
            NavigationLink { TrackerRestPage() } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(W("tracker.restDays"))
                    if let since = model.prefs.trackerPausedSince {
                        Text(W("tracker.restRowNow", ["date": Self.label(since)])).font(.caption).foregroundStyle(Self.pink)
                    } else {
                        Text(W("tracker.restRowNot")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    static func label(_ key: String) -> String {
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


/// A day picked in the month.
struct DayPick: Identifiable { let key: String; var id: String { key } }

/// One prayer circle: tap for on time, press and hold for made up.
struct TrackerTick: View {
    @Environment(AppModel.self) private var model
    let prayer: Prayer
    let date: Date
    let enabled: Bool

    var body: some View {
        let on = enabled && model.isPrayed(prayer, on: date)
        let made = on && model.isMadeUp(prayer, on: date)
        VStack(spacing: 3) {
            ZStack {
                if on && !made { Circle().fill(Theme.accent) }
                Circle().strokeBorder(on ? Theme.accent : Color.primary.opacity(0.2), style: StrokeStyle(lineWidth: 2, dash: made ? [3, 3] : []))
                if on { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(made ? Theme.accent : Color.white) }
            }
            .frame(width: 30, height: 30)
            Text(prayer.name(model.naming)).font(.system(size: 10)).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(.secondary)
        }
        .frame(minWidth: 40, minHeight: 44)
        .contentShape(Rectangle())
        .opacity(enabled ? 1 : 0.45)
        .onTapGesture { if enabled { withAnimation(.snappy) { model.togglePrayed(prayer, on: date) } } }
        .madeUpMenu(prayer, date, enabled: enabled, model: model)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(prayer.name(model.naming)), \(on ? (made ? W("phone.tracker.madeUpUndo") : W("tracker.allFive")) : "")")
        .accessibilityAddTraits(.isButton)
    }
}

/// One day of the month: its five prayers. Days inside the window (today and the 2 before) can be ticked and fixed.
/// Older days are closed: the ticks are kept and nothing new can be added. Never red, never "missed".
struct TrackerDaySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let key: String

    var body: some View {
        let state = model.fairState(key)
        let open = state == .open
        NavigationStack {
            List {
                Section {
                    ForEach(Prayer.obligatory, id: \.self) { prayer in
                        let prayed = model.prefs.prayedLog[key]?.contains(prayer) ?? false
                        let made = model.prefs.madeUpLog[key]?.contains(prayer) ?? false
                        let started = model.hasStarted(prayer, onKey: key)
                        Button { cycle(prayer, prayed: prayed, made: made, started: started) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(prayer.name(model.naming)).font(.headline)
                                    Text(prayed ? (made ? W("tracker.madeUp") : W("cal.onTime")) : (open ? (started ? W("cal.tapHint") : Self.sentence(W("tracker.notYet"))) : " "))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: prayed ? (made ? "checkmark.circle.badge.questionmark.fill" : "checkmark.circle.fill") : "circle")
                                    .font(.title3)
                                    .foregroundStyle(prayed ? Theme.accentText : Color.secondary)
                            }
                        }
                        .disabled(!open || model.isExcused(key: key) || (!prayed && !started))
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text(TrackerView.label(key))
                } footer: {
                    if state == .closed { Text(W("cal.closedNote")) }
                    else if model.isExcused(key: key) { Text(W("phone.tracker.restDayLabel")) }
                }
                if open && !model.trackerPaused && !model.prefs.restDaysHidden {
                    Section {
                        Button { withAnimation(.snappy) { model.setRest(onKey: key, rest: !model.prefs.excusedDays.contains(key)) } } label: {
                            Label(model.prefs.excusedDays.contains(key) ? W("phone.tracker.restUndo") : W("tracker.restToday"), systemImage: "moon.zzz.fill")
                        }
                    }
                }
            }
            .navigationTitle(TrackerView.label(key))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    /// "not yet" with a capital first letter, for a line on its own.
    private static func sentence(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    /// Not ticked, then on time, then made up, then off again.
    private func cycle(_ prayer: Prayer, prayed: Bool, made: Bool, started: Bool) {
        withAnimation(.snappy) {
            // A tick on a prayer whose time has not come (made by mistake) can only be taken off.
            if prayed && !started { model.setPrayer(prayer, onKey: key, prayed: false) }
            else if !prayed { model.setPrayer(prayer, onKey: key, prayed: true, madeUp: false) }
            else if !made { model.setPrayer(prayer, onKey: key, prayed: true, madeUp: true) }
            else { model.setPrayer(prayer, onKey: key, prayed: false) }
        }
    }
}

/// The rug collection and, near Ramadan, the Ramadan rug pick.
struct TrackerRugsPage: View {
    @Binding var viewing: RugViewing?
    var body: some View {
        List { RugSections(viewing: $viewing, mode: .collection) }
            .navigationTitle(W("tracker.myRugs"))
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Pause for haid or nifas, a rest day today, and the note on illness.
struct TrackerRestPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List {
            if !model.trackerPaused {
                Section {
                    Picker(W("fasts.reason"), selection: Binding(get: { model.prefs.restReason }, set: { model.prefs.restReason = $0 })) {
                        Text(W("tracker.reasonHaid")).tag("haid")
                        Text(W("tracker.reasonNifas")).tag("nifas")
                    }
                }
            }
            Section {
                if model.trackerPaused {
                    Button { model.endTrackerPause() } label: { Label(W("tracker.endPause"), systemImage: "play.fill") }
                } else {
                    Button { model.pauseTracker() } label: { Label(W("phone.tracker.pauseHaid"), systemImage: "pause.fill") }
                    Button { model.toggleExcused(.now) } label: {
                        Label(model.isExcused(.now) ? W("phone.tracker.restUndo") : W("phone.tracker.restToday"), systemImage: "moon.zzz.fill")
                    }
                    .tint(Color(red: 0.88, green: 0.42, blue: 0.54))
                }
            } footer: {
                if let since = model.prefs.trackerPausedSince {
                    Text(W("tracker.pausedSince", ["date": TrackerView.label(since)]))
                } else {
                    Text(W("phone.tracker.pauseHaidHelp") + "\n\n" + W("phone.tracker.illness"))
                }
            }
            if model.trackerPaused {
                Section { HadithView(id: .illness, style: .line).hadithRow() }
            }
            Section {
                Toggle(W("tracker.restQuiet"), isOn: Binding(get: { model.prefs.restQuiet }, set: { model.prefs.restQuiet = $0 }))
            } footer: {
                Text(W("tracker.restQuietSub"))
            }
            // For anyone who will never use this: it goes away everywhere, and comes back in Tracker settings.
            Section {
                Button { model.prefs.restDaysHidden = true; dismiss() } label: {
                    Text(W("tracker.hideRest")).frame(maxWidth: .infinity)
                }
                .disabled(model.trackerPaused)
            } footer: {
                Text(model.trackerPaused ? W("tracker.hideRestEndFirst") : W("tracker.hideRestSub"))
            }
        }
        .navigationTitle(W("tracker.restDays"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The long explanations and the hadith, kept off the main page.
struct TrackerHowPage: View {
    var body: some View {
        List {
            Section { HadithView(id: .river).hadithRow() }
            Section {
                Text(W("phone.tracker.holdHelp"))
                Text(W("phone.tracker.howTo"))
                Text(W("rug.help"))
            }
        }
        .navigationTitle(W("tracker.howItWorks"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One number for the fasts still to make up, carried across years. Only on this phone.
struct TrackerFastsPage: View {
    @Environment(AppModel.self) private var model
    @State private var reason = "other"
    @State private var days = 1

    private func name(_ r: String) -> String {
        switch r {
        case "haid": W("fasts.reasonHaid")
        case "pregnant": W("fasts.reasonPregnant")
        case "nursing": W("fasts.reasonNursing")
        case "ill": W("fasts.reasonIll")
        case "travel": W("fasts.reasonTravel")
        default: W("fasts.reasonOther")
        }
    }

    private var reasons: [String] { FastOwed.reasons.filter { !(model.prefs.restDaysHidden && $0 == "haid") } }

    var body: some View {
        let s = model.fastsToMakeUp
        List {
            Section {
                VStack(spacing: 2) {
                    Text("\(s.total)").font(.system(size: 48, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.calm)
                    Text(W("fasts.toMakeUp")).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                Button { withAnimation(.snappy) { model.prefs.fastMadeUp += 1 } } label: {
                    Text(W("fasts.madeUpToday")).font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(CalmButtonStyle())
                .disabled(s.total == 0)
                if model.prefs.fastMadeUp > 0 {
                    Button { withAnimation(.snappy) { model.prefs.fastMadeUp = max(0, model.prefs.fastMadeUp - 1) } } label: { Text(W("fasts.takeOff")) }
                        .font(.subheadline).buttonStyle(.borderless)
                }
            }
            Section {
                Picker(W("fasts.reason"), selection: $reason) {
                    ForEach(reasons, id: \.self) { Text(name($0)).tag($0) }
                }
                CalmStepper(value: $days, range: 1...1000) { Text("\(W("fasts.days")) \(days)") }
                Button {
                    withAnimation(.snappy) { model.prefs.fastOwed.append(FastOwed(id: UUID().uuidString, reason: reason, days: days)) }
                    days = 1
                } label: { Text(W("fasts.add")).frame(maxWidth: .infinity) }
                .buttonStyle(CalmSoftButtonStyle())
            } header: {
                Text(W("fasts.addTitle"))
            }
            Section {
                if s.record > 0 {
                    HStack { Text(W("fasts.fromRecord")); Spacer(); Text("\(s.record)").foregroundStyle(.secondary) }
                }
                ForEach(model.prefs.fastOwed) { e in
                    HStack { Text(name(e.reason)); Spacer(); Text("\(e.days)").foregroundStyle(.secondary) }
                        .swipeActions { Button(role: .destructive) { model.prefs.fastOwed.removeAll { $0.id == e.id } } label: { Text(W("fasts.remove")) } }
                }
                HStack { Text(W("fasts.madeUpSoFar")); Spacer(); Text("\(s.madeUp)").foregroundStyle(.secondary) }
            } header: {
                Text(W("fasts.inside"))
            } footer: {
                Text(W("fasts.private") + "\n\n" + W("fasts.authority"))
            }
        }
        .navigationTitle(W("fasts.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
