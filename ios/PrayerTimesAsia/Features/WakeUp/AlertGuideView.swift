import AVFoundation
import SwiftUI

/// The guided alerts setup: a welcome, up to six questions (Azan, Subuh alarm, Tahajjud, reminders, Jumaat and,
/// in Ramadan, the fast), then Try it now. Each question says why it is asked, ticks the usual choice and shows
/// the exact times on the same screen. Nothing is saved until Finish. Opened from the Alerts screen; the same
/// questions open one at a time from Your plan ("Change").
/// Mockup: alerts-apple/alerts-guided-v6-mockup.html.
struct AlertGuideView: View {
    /// 0 starts at the welcome, -1 at question 1, 1...6 is that question alone (from Your plan),
    /// 100 + k opens step k (screenshots).
    let start: Int
    @Binding var path: [AlertsPage]

    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    @State private var answers = AlertGuideAnswers()
    @State private var loaded = false
    /// -1 is the welcome, 0..<questions.count the questions, questions.count is Try it now.
    @State private var index = -1
    @State private var skipped: Set<AlertGuideAnswers.Question> = []
    @State private var moreSubuh = false
    @State private var player: AVAudioPlayer?
    @State private var sampleNote: String?

    private var single: AlertGuideAnswers.Question? { start > 0 && start < 100 ? AlertGuideAnswers.Question(rawValue: start) : nil }

    /// The questions asked: Ramadan only in Ramadan (or when opened on its own).
    private var questions: [AlertGuideAnswers.Question] {
        if let single { return [single] }
        return AlertGuideAnswers.Question.allCases.filter { $0 != .ramadan || model.ramadanGuideOpen }
    }

    var body: some View {
        ZStack {
            SkyNow().ignoresSafeArea()
            content
        }
        .tint(look.palette.accent)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar { toolbar }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            answers = AlertGuideAnswers(model.prefs)
            index = single != nil ? 0 : (start == 0 ? -1 : (start >= 100 ? start - 100 : 0))
        }
        .onDisappear { stopSample() }
    }

    // MARK: Navigation bar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text(title).font(.headline).foregroundStyle(look.palette.tx)
        }
        ToolbarItem(placement: .navigationBarLeading) {
            Button { back() } label: {
                Image(systemName: "chevron.left").font(.body.weight(.semibold))
            }
            .accessibilityLabel(W("guide.back"))
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            if single == nil, index >= 0, index < questions.count {
                Button(W("guide.skip")) { skip() }
            }
        }
    }

    private var title: String {
        if single != nil { return W("guide.planTitle") }
        if index >= 0 && index < questions.count { return W("guide.questionOf", ["n": index + 1, "t": questions.count]) }
        if index >= questions.count { return W("guide.tryTitle") }
        return W("settings.alertsAlarms")
    }

    private func back() {
        if single == nil && index > -1 && !(start != 0 && index == 0) { withAnimation { index -= 1 } } else { path.removeLast() }
    }

    private func skip() {
        skipped.insert(questions[index])
        withAnimation { index += 1 }
    }

    // MARK: Pages

    @ViewBuilder
    private var content: some View {
        if index < 0 {
            welcome
        } else if index < questions.count {
            VStack(spacing: 0) {
                if single == nil { GuideProgress(total: questions.count, current: index + 1) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        questionPage(questions[index])
                        primaryButton
                        if single == nil {
                            Text(W("guide.hint")).font(.footnote).foregroundStyle(look.palette.tx2)
                                .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.horizontal, 8)
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 28)
                }
            }
        } else {
            tryIt
        }
    }

    private var primaryButton: some View {
        GuideButton(title: single != nil ? W("guide.done") : W("guide.continue")) {
            if let single {
                var p = model.prefs
                answers.apply(to: &p, questions: [single])
                withAnimation { model.prefs = p }
                Task { await askForAlerts() }
                path.removeLast()
            } else {
                // Answered after all (Back, then Continue): it counts.
                skipped.remove(questions[index])
                withAnimation { index += 1 }
            }
        }
        .padding(.top, 6)
    }

    private var welcome: some View {
        let p = look.palette
        return ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "speaker.wave.2.fill").font(.system(size: 54, weight: .medium)).foregroundStyle(p.onBtn)
                    .frame(width: 110, height: 110).background(p.btn, in: RoundedRectangle(cornerRadius: 32))
                    .padding(.top, 40).padding(.bottom, 10)
                    .accessibilityHidden(true)
                Text(W("guide.introTitle")).font(.system(size: 30, weight: .bold)).foregroundStyle(p.tx)
                    .multilineTextAlignment(.center)
                Text(W("guide.introBody")).font(.system(size: 18)).foregroundStyle(p.tx2).multilineTextAlignment(.center)
                    .padding(.bottom, 14)
                GuideButton(title: W("guide.guideMe")) { withAnimation { index = 0 } }
                GuideButton(title: W("guide.setMyself"), quiet: true) { finishWithout() }
                Button { finishWithout() } label: {
                    Text(W("guide.notNow")).font(.system(size: 16)).foregroundStyle(p.tx2).frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20).padding(.bottom, 28)
        }
    }

    /// "I will set it up myself" and "Not now": the guide is out of the way and nothing changes.
    private func finishWithout() {
        model.prefs.alertGuideDone = true
        path.removeLast()
    }

    // MARK: The questions

    @ViewBuilder
    private func questionPage(_ q: AlertGuideAnswers.Question) -> some View {
        let fajr = Prayer.fajr.name(model.naming)
        switch q {
        case .azan:
            GuideQuestion(text: W("guide.q1"))
            GuideWhy(text: W("guide.q1Why", ["fajr": fajr]), onWords: { path.append(.words) })
            azanQuestion
        case .subuhAlarm:
            GuideQuestion(text: W("guide.q2", ["fajr": fajr]))
            GuideWhy(text: W("guide.q2Why", ["fajr": fajr]), onWords: { path.append(.words) })
            subuhQuestion
        case .tahajjud:
            GuideQuestion(text: W("guide.q3"))
            GuideWhy(text: W("guide.q3Why", ["fajr": fajr]), onWords: { path.append(.words) })
            tahajjudQuestion(fajr)
        case .reminders:
            GuideQuestion(text: W("guide.q4"))
            GuideWhy(text: W("guide.q4Why"), onWords: { path.append(.words) })
            reminderQuestion
        case .jumaat:
            GuideQuestion(text: W("guide.q5", ["friday": Prayer.dhuhr.name(model.naming, isFriday: true)]))
            GuideWhy(text: W("guide.q5Why"), onWords: { path.append(.words) })
            jumaatQuestion
        case .ramadan:
            GuideQuestion(text: W("guide.q6"))
            GuideWhy(text: W("guide.q6Why"), onWords: { path.append(.words) })
            ramadanQuestion
        }
    }

    private func yesNo(_ yes: Bool, yesTitle: String, noTitle: String, usualYes: Bool?, set: @escaping (Bool) -> Void) -> some View {
        GuideRadioGroup(
            items: [
                GuideRadioItem(id: "yes", title: yesTitle, tag: usualYes == true ? W("guide.usual") : nil),
                GuideRadioItem(id: "no", title: noTitle, tag: usualYes == false ? W("guide.usual") : nil),
            ],
            selected: yes ? "yes" : "no") { set($0 == "yes") }
    }

    // 1. Azan, prayer by prayer
    private var azanQuestion: some View {
        VStack(alignment: .leading, spacing: 10) {
            GuideRadioGroup(
                items: [
                    GuideRadioItem(id: "all", title: W("guide.q1All"), tag: W("guide.usual")),
                    GuideRadioItem(id: "each", title: W("guide.q1Each")),
                ],
                selected: answers.chooseEach ? "each" : "all") { id in
                    withAnimation {
                        answers.chooseEach = id == "each"
                        if id == "all" { for prayer in Prayer.obligatory { answers.azan[prayer] = .azan } }
                    }
                }
            if answers.chooseEach {
                GuideCardColumn {
                    ForEach(Array(Prayer.obligatory.enumerated()), id: \.element) { i, prayer in
                        prayerRow(prayer)
                        if i < Prayer.obligatory.count - 1 { GuideDivider() }
                    }
                }
                Text(W("guide.q1Foot")).font(.footnote).foregroundStyle(look.palette.tx3).padding(.horizontal, 6)
            }
        }
    }

    private func prayerRow(_ prayer: Prayer) -> some View {
        let p = look.palette
        let choices: [AlertChoice] = [.azan, .notification, .off]
        return HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(prayer.name(model.naming)).font(.system(size: 16.5, weight: .semibold)).foregroundStyle(p.tx)
                Text(model.nextTime { $0.time(prayer) } ?? "").font(.system(size: 13)).foregroundStyle(p.tx2).monospacedDigit()
            }
            Spacer(minLength: 4)
            HStack(spacing: 0) {
                ForEach(choices) { c in
                    let on = answers.azan[prayer] == c
                    Button { withAnimation { answers.azan[prayer] = c } } label: {
                        Text(c.word).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            .foregroundStyle(on ? p.onBtn : p.tx)
                            .padding(.horizontal, 7).frame(minHeight: 44)
                            .background(on ? p.btn : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityLabel("\(prayer.name(model.naming)), \(c.word)")
                }
            }
            .padding(2).background(p.tint, in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .frame(minHeight: 58)
    }

    // 2. The Subuh alarm
    private var subuhQuestion: some View {
        VStack(alignment: .leading, spacing: 10) {
            yesNo(answers.subuhAlarm, yesTitle: W("guide.q2Yes"), noTitle: W("guide.q2No"), usualYes: nil) { yes in
                withAnimation { answers.subuhAlarm = yes }
            }
            if answers.subuhAlarm {
                GuideSub(text: W("guide.whenRing"))
                let shown = moreSubuh || AlertGuideAnswers.subuhMore.contains(answers.subuhTiming)
                    ? AlertGuideAnswers.subuhMain + AlertGuideAnswers.subuhMore : AlertGuideAnswers.subuhMain
                GuideRadioGroup(
                    items: shown.map { t in
                        GuideRadioItem(id: t.rawValue, title: t.label(model.naming), detail: model.nextTime { t.date(in: $0) })
                    },
                    selected: answers.subuhTiming.rawValue) { id in
                        if let t = WakeUpTiming(rawValue: id) { answers.subuhTiming = t }
                    }
                if !moreSubuh && !AlertGuideAnswers.subuhMore.contains(answers.subuhTiming) {
                    Button { withAnimation { moreSubuh = true } } label: {
                        Text(W("guide.moreTimes")).font(.system(size: 15, weight: .semibold)).foregroundStyle(look.palette.actx)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // 3. The Tahajjud alarm
    private func tahajjudQuestion(_ fajr: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            yesNo(answers.tahajjud, yesTitle: W("guide.yes"), noTitle: W("guide.q3No", ["fajr": fajr]), usualYes: false) { yes in
                withAnimation { answers.tahajjud = yes }
            }
            if answers.tahajjud {
                GuideSub(text: W("guide.ifYesWhen"))
                GuideRadioGroup(
                    items: TahajjudTiming.allCases.map { t in
                        GuideRadioItem(id: t.rawValue, title: t.label(model.naming), detail: model.nextTime { t.date(in: $0) })
                    },
                    selected: answers.tahajjudTiming.rawValue) { id in
                        if let t = TahajjudTiming(rawValue: id) { answers.tahajjudTiming = t }
                    }
            }
        }
    }

    // 4. Reminders before each prayer
    private var reminderQuestion: some View {
        VStack(alignment: .leading, spacing: 10) {
            yesNo(answers.remind, yesTitle: W("guide.q4Yes"), noTitle: W("guide.q4No"), usualYes: true) { yes in
                withAnimation { answers.remind = yes }
            }
            if answers.remind {
                GuideSub(text: W("guide.how"))
                GuideRadioGroup(
                    items: [
                        GuideRadioItem(id: "notification", title: W("guide.byNotification"), detail: W("guide.byNotificationSub"), tag: W("guide.usual")),
                        GuideRadioItem(id: "alarm", title: W("guide.byAlarm"), detail: W("guide.byAlarmSub")),
                    ],
                    selected: answers.remindByAlarm ? "alarm" : "notification") { id in
                        withAnimation {
                            answers.remindByAlarm = id == "alarm"
                            // An alarm can only ring 5, 15, 30 or 60 minutes before.
                            if answers.remindByAlarm && AlertGuideAnswers.alarmTiming(minutesBefore: answers.remindMinutes) == nil {
                                answers.remindMinutes = AlertGuideAnswers.remindChoices.min { abs($0 - answers.remindMinutes) < abs($1 - answers.remindMinutes) } ?? 15
                            }
                        }
                    }
                GuideSub(text: W("guide.howLong"))
                GuideChips(
                    chips: answers.remindOptions().map { GuideChips.Chip(id: String($0), title: minutesWord($0)) },
                    columns: 4,
                    selected: [String(answers.remindMinutes)]) { id in
                        if let m = Int(id) { answers.remindMinutes = m }
                    }
                if answers.remindByAlarm {
                    let n = PrayerAlarmTiming.prayers.map { $0.name(model.naming) }
                    Text(W("guide.alarmNote", ["a": n[0], "b": n[1], "c": n[2], "d": n[3], "fajr": Prayer.fajr.name(model.naming)]))
                        .font(.footnote).foregroundStyle(look.palette.tx2).padding(.horizontal, 6)
                }
            }
        }
    }

    private func minutesWord(_ m: Int) -> String { m == 60 ? W("early.hour") : W("early.min", ["n": m]) }

    // 5. Leave for Jumaat
    private var jumaatQuestion: some View {
        let sg = model.activePlace.map { MasjidExtras.inSingapore($0.coordinates, countryCode: $0.countryCode) } ?? false
        return VStack(alignment: .leading, spacing: 10) {
            yesNo(answers.jumaat, yesTitle: W("guide.q5Yes"), noTitle: W("guide.q5No"), usualYes: true) { yes in
                withAnimation { answers.jumaat = yes }
            }
            if answers.jumaat {
                GuideSub(text: W("guide.how"))
                GuideRadioGroup(
                    items: [
                        GuideRadioItem(id: "notification", title: W("guide.byNotification"), tag: W("guide.usual")),
                        GuideRadioItem(id: "alarm", title: W("guide.byAlarm")),
                    ],
                    selected: answers.jumaatByAlarm ? "alarm" : "notification") { answers.jumaatByAlarm = $0 == "alarm" }
                GuideSub(text: W("guide.beforeKhutbah"))
                GuideChips(
                    chips: answers.jumaatOptions().map { GuideChips.Chip(id: String($0), title: JumuahLeave.span($0, model.appLang)) },
                    columns: 3,
                    selected: [String(answers.jumaatMinutes)]) { id in
                        if let m = Int(id) { answers.jumaatMinutes = m }
                    }
                if sg {
                    GuideSub(text: W("guide.whichSession"))
                    GuideRadioGroup(
                        items: [
                            GuideRadioItem(id: JumuahSession.first.rawValue, title: W("jumuah.first")),
                            GuideRadioItem(id: JumuahSession.second.rawValue, title: W("jumuah.second"), detail: secondClock),
                        ],
                        selected: answers.jumaatSession.rawValue) { id in
                            if let s = JumuahSession(rawValue: id) { answers.jumaatSession = s }
                        }
                }
            }
        }
    }

    private var secondClock: String {
        let parts = JumuahLeave.secondSessionFrom.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? model.clock(parts[0] * 60 + parts[1]) : JumuahLeave.secondSessionFrom
    }

    // 6. Ramadan
    private var ramadanQuestion: some View {
        VStack(alignment: .leading, spacing: 10) {
            yesNo(answers.ramadan, yesTitle: W("guide.q6Yes"), noTitle: W("guide.q6No"), usualYes: true) { yes in
                withAnimation { answers.ramadan = yes }
            }
            if answers.ramadan {
                GuideSub(text: W("guide.sahurAlarm"))
                GuideChips(
                    chips: SahurTiming.allCases.map { GuideChips.Chip(id: $0.rawValue, title: sahurWord($0)) },
                    columns: 3,
                    selected: [answers.sahur.rawValue]) { id in
                        if let t = SahurTiming(rawValue: id) { answers.sahur = t }
                    }
                GuideSub(text: W("guide.alsoRemind"))
                GuideCardColumn {
                    switchRow(W("guide.imsak"), isOn: Binding(get: { answers.imsak }, set: { answers.imsak = $0 }))
                    GuideDivider()
                    switchRow(W("guide.iftar"), isOn: Binding(get: { answers.iftar }, set: { answers.iftar = $0 }))
                }
            }
        }
    }

    private func sahurWord(_ t: SahurTiming) -> String {
        t.minutes == 60 ? W("early.hour") : JumuahLeave.span(t.minutes, model.appLang)
    }

    private func switchRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(look.palette.tx)
        }
        .padding(.horizontal, 16).frame(minHeight: 56)
    }

    // MARK: Try it now

    private var tryIt: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                GuideProgress(total: max(questions.count, 1), current: questions.count)
                GuideQuestion(text: W("guide.tryHead"))
                GuideWhy(text: W("guide.tryWhy"))
                GuideBigRow(symbol: player == nil ? "speaker.wave.2.fill" : "stop.fill", title: W("guide.tryAzan"), detail: W("guide.tryAzanSub"), showsChevron: false) { toggleSample() }
                GuideBigRow(symbol: "bell.fill", title: W("guide.tryNotification"), detail: sampleNote ?? W("guide.tryNotificationSub"), showsChevron: false) {
                    Task { sampleNote = await sendSampleAlert(model: model) ? W("guide.tryNotificationSub") : W("guide.tryAllowFirst") }
                }
                Button { path.append(.check) } label: {
                    Text(W("chk.didntHear")).font(.system(size: 16, weight: .semibold)).foregroundStyle(look.palette.actx)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.plain)
                GuideButton(title: W("guide.finish")) { finish() }.padding(.top, 8)
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
    }

    private func finish() {
        stopSample()
        var p = model.prefs
        answers.apply(to: &p, questions: Set(questions).subtracting(skipped))
        withAnimation { model.prefs = p }
        Task { await askForAlerts() }
        path = [.plan]
    }

    private func toggleSample() {
        if player != nil { stopSample(); return }
        let voice = Azan.voiceOrDefault(model.prefs.azanVoice) ?? model.prefs.azanVoice
        guard let url = Azan.url(voice, Azan.kind(for: voice, full: false, fajr: false)),
              let p = try? AVAudioPlayer(contentsOf: url) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player = p
        p.play()
        // A short sample is enough to hear it.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(min(p.duration, 8) + 0.2))
            if player === p { stopSample() }
        }
    }

    private func stopSample() {
        player?.stop()
        player = nil
    }
}

/// A rounded card around a column of rows, in the look's colours.
struct GuideCardColumn<Content: View>: View {
    @Environment(\.look) private var look
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        let p = look.palette
        VStack(spacing: 0) { content }
            .background(p.card)
            .clipShape(RoundedRectangle(cornerRadius: p.radius))
            .overlay(RoundedRectangle(cornerRadius: p.radius).strokeBorder(p.stroke, lineWidth: 1))
    }
}

struct GuideDivider: View {
    @Environment(\.look) private var look
    var body: some View { Rectangle().fill(look.palette.sep).frame(height: 1) }
}

// MARK: - Helpers shared with the Alerts screen

extension AppModel {
    /// Ramadan, or the weeks just before it: the guide asks its sixth question and the Alerts screen offers the Ramadan card.
    var ramadanGuideOpen: Bool {
        let h = hijri(of: Date.now)
        return h.month == 9 || (h.month == 8 && h.day >= 9)
    }

    /// The Hijri year of the Ramadan the card is about (the coming one in Shaban).
    var ramadanGuideHijriYear: Int { hijri(of: Date.now).year }
}

/// A sample alert about 3 seconds from now, the way a real one arrives. False when alerts are not allowed.
@MainActor
func sendSampleAlert(model: AppModel) async -> Bool {
    let now = Date.now
    let name = model.current(at: now).map { $0.prayer.name(model.naming) } ?? W("tab.prayer")
    let quiet = model.prefs.buzzOnly
    let sound: Azan.Sound = model.prefs.azanSound && Azan.isAvailable ? .azan(voice: model.prefs.azanVoice, full: model.prefs.azanFull, fajr: false) : .standard
    return await NotificationScheduler.sendTest(title: W("notify.testTitle", ["name": name]), body: W("notify.testBody"), sound: sound, silent: quiet, timeSensitive: model.prefs.breakThroughFocus)
}
