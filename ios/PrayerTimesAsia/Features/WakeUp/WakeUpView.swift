import Accessibility
import AudioToolbox
import AVFoundation
import Intents
import Observation
import SwiftUI
import UserNotifications
#if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
import AlarmKit
#endif

/// The pages inside Alerts and alarms.
enum AlertsPage: Hashable {
    case prayer(Prayer)
    /// The Azan, Notification, Alarm, Off choice for one prayer (a page, not a sheet over the sheet).
    case choose(Prayer)
    case friday
    case check
    case all
    case words
    /// The guided setup. 0 starts at the welcome, -1 at question 1, 1...6 is that question on its own (from Your plan).
    case guide(Int)
    case plan
    /// One short page for one topic: Alerts, Azan, Alarms, Reminders, Ramadan and fasting, Quiet and Focus.
    case topic(AlertsTopic)
}

/// The six doors on the main page of Alerts and alarms. Each opens one short page.
enum AlertsTopic: String, Hashable, CaseIterable {
    case alerts, azan, alarms, reminders, ramadan, quiet
}

/// Alerts and alarms: one screen for every sound the app makes. Each prayer is
/// Off, Notify or Alarm, then the extras, then how it all sounds. Opened from
/// Settings, the alarm clock on the Prayer screen, and by holding a bell.
/// Same as web ui/WakeUp.tsx and Android WakeUp.kt.
/// "Allahumma barik li ummati fi bukuriha" (Abu Dawud, Tirmidhi).
struct WakeUpView: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var path: [AlertsPage] = []
    /// A prayer just switched to Alarm: the list says when it rings.
    @State private var justSet: Prayer?

    var body: some View {
        NavigationStack(path: $path) {
            AlertsMainList(path: $path, justSet: $justSet)
                .navigationTitle(W("settings.alertsAlarms"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } }
                }
                .navigationDestination(for: AlertsPage.self) { page in
                    AlertsPageView(page: page, path: $path, justSet: $justSet)
                }
        }
        .onAppear {
            if let start = model.alertsStart { path = [start]; model.alertsStart = nil }
            // Screenshots: -alerts-guide N opens the guide (0 welcome, 100 + k at step k), -alerts-plan opens Your plan.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-alerts-guide"), i + 1 < args.count, let n = Int(args[i + 1]) { path = [.guide(n)] }
            if args.contains("-alerts-plan") { path = [.plan] }
            if args.contains("-alerts-friday-row") { path = [.topic(.alerts)] }
            // Screenshots: -alerts-topic alerts|azan|alarms|reminders|ramadan|quiet opens that page.
            if let i = args.firstIndex(of: "-alerts-topic"), i + 1 < args.count, let t = AlertsTopic(rawValue: args[i + 1]) { path = [.topic(t)] }
        }
        .tint(look.palette.accent)
        .onDisappear { AlarmPreview.stop() }
    }
}

/// One page, kept apart so the main list stays a small view.
private struct AlertsPageView: View {
    let page: AlertsPage
    @Binding var path: [AlertsPage]
    @Binding var justSet: Prayer?
    var body: some View {
        switch page {
        case .prayer(let prayer): AnyView(PrayerAlertPage(prayer: prayer))
        case .choose(let prayer): AnyView(PrayerChoiceSheet(prayer: prayer, justSet: $justSet))
        case .friday: AnyView(FridayAlertPage())
        case .check: AnyView(CheckPhonePage())
        case .all: AnyView(AllFivePage())
        case .words: AnyView(AlertWordsPage())
        case .guide(let start): AnyView(AlertGuideView(start: start, path: $path))
        case .plan: AnyView(AlertPlanView(path: $path))
        case .topic(let t): AnyView(AlertsTopicPage(topic: t, path: $path, justSet: $justSet))
        }
    }
}

/// Ask once for notifications (and alarms on iOS 26) the first time anything is on.
@MainActor
func askForAlerts() async {
    _ = await NotificationScheduler.requestPermission()
}

/// Off, Notify, Alarm in a row.
struct AlertModePicker: View {
    let name: String
    let modes: [AlertMode]
    let value: AlertMode
    let pick: (AlertMode) -> Void

    var body: some View {
        Picker(name, selection: Binding(get: { value }, set: { pick($0) })) {
            ForEach(modes) { Text($0.word).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .accessibilityLabel(name)
    }
}

/// Changes one prayer, asking for permission or stopping a ringing alarm as needed.
@MainActor
func applyAlertMode(_ mode: AlertMode, _ prayer: Prayer, model: AppModel, surprise: Bool = true) {
    withAnimation { model.prefs.setAlertMode(mode, prayer) }
    // Little surprise: a warm word when the Fajr alert is switched on. A bell tap puts it in its own note instead.
    if surprise, prayer == .fajr, mode != .off, model.prefs.littleSurprises {
        NotificationCenter.default.post(name: .ptaToast, object: W("alerts.fajrSet", ["name": prayer.name(model.naming)]))
    }
    Task {
        if mode == .off { await WakeUpAlarm.stopRinging() } else { await askForAlerts() }
    }
}

extension Notification.Name {
    /// A short line for the Prayer screen's note at the bottom (see TodayView). The object is a String,
    /// or a PrayerToast when the note comes with Undo.
    static let ptaToast = Notification.Name("ptaToast")
}

/// A note for the bottom of the Prayer screen, with Undo when a bell tap made the change.
struct PrayerToast {
    let line: String
    var undo: (@MainActor () -> Void)? = nil
}

@MainActor
func applyAlertChoice(_ choice: AlertChoice, _ prayer: Prayer, model: AppModel) {
    withAnimation { model.prefs.setAlertChoice(choice, prayer) }
    Task {
        if choice == .off { await WakeUpAlarm.stopRinging() } else { await askForAlerts() }
    }
}

/// The page that opens from a prayer row: Azan, Notification, Alarm or Off, then Done.
/// A page inside Alerts and alarms, not a sheet over the sheet.
private struct PrayerChoiceSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.look) private var look
    let prayer: Prayer
    @Binding var justSet: Prayer?
    /// Hear it under Azan, Notification and Alarm: one sound at a time.
    @State private var hear = HearIt()

    private func pick(_ new: AlertChoice) {
        let was = model.prefs.alertMode(prayer)
        applyAlertChoice(new, prayer, model: model)
        withAnimation { justSet = (new == .alarm && was != .alarm) ? prayer : nil }
    }

    var body: some View {
        let current = model.prefs.alertChoice(prayer)
        let p = look.palette
        VStack(spacing: 0) {
            VStack(spacing: 2) {
                Text(prayer.name(model.naming)).font(.headline)
                Text(model.formatted(model.nextDate { $0.time(prayer) } ?? .now)).font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.top, 22).padding(.bottom, 8)
            List {
                ForEach(AlertChoice.choices(for: prayer, azanAvailable: Azan.isAvailable)) { choice in
                    VStack(alignment: .leading, spacing: 2) {
                        Button { pick(choice) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: current == choice ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(current == choice ? p.ac : Color.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(choice.word).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                    Text(choice.help).font(.footnote).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(current == choice ? .isSelected : [])
                        // Its own button, so hearing a sound never changes the choice.
                        HearItButton(choice: choice, hear: hear).padding(.leading, 32)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparatorTint(p.sep)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            Button { dismiss() } label: {
                Text(W("common.done")).font(.headline).foregroundStyle(p.onBtn)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(p.btn, in: RoundedRectangle(cornerRadius: look == .bands ? 0 : 14))
            }
            .padding(.horizontal, 20).padding(.bottom, 16)
        }
        .background(SkyNow())
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { hear.stop() }
    }
}

/// Azan, Notification, Alarm: what each one is, in plain words. Linked from the Alerts list.
private struct AlertWordsPage: View {
    @Environment(\.look) private var look
    var body: some View {
        Form {
            Section(W("alerts.threeWordsSub")) {
                ForEach([AlertChoice.azan, .notification, .alarm]) { c in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: c.symbol).frame(width: 24).foregroundStyle(look.palette.actx)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.word).font(.headline)
                            Text(c.help).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .padding(.vertical, 2)
                }
            }.lookRows(look)
        }
        .scrollContentBackground(.hidden)
        .background(SkyNow())
        .tint(look.palette.accent)
        .navigationTitle(W("alerts.threeWords"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

@MainActor
func applyFridayMode(_ mode: AlertMode, model: AppModel) {
    withAnimation { model.prefs.setFridayMode(mode) }
    Task {
        if mode == .off { await WakeUpAlarm.stopRinging() } else { await askForAlerts() }
    }
}

/// When a prayer's alert next comes: the alarm's own time, or the prayer's start for Notify.
@MainActor
func alertNextDate(_ prayer: Prayer, model: AppModel) -> Date? {
    let p = model.prefs
    switch p.alertMode(prayer) {
    case .off: return nil
    case .notify: return model.nextDate { $0.time(prayer) }
    case .alarm:
        if prayer == .fajr { return p.wakeUp.flatMap { w in model.nextDate { w.date(in: $0) } } }
        guard let timing = p.alarm(for: prayer) else { return nil }
        return model.nextDate { timing.date(start: $0.time(prayer), end: PrayerAlarmTiming.end(of: prayer, in: $0)) }
    }
}

/// The bar under a prayer that is on: "Alarm 6:20 AM" in bold, then what it is.
@MainActor
func alertChipWords(_ prayer: Prayer, model: AppModel) -> (lead: String, rest: String) {
    let p = model.prefs
    let at = alertNextDate(prayer, model: model).map { " " + model.formatted($0) } ?? ""
    switch p.alertMode(prayer) {
    case .off: return (W("common.off"), "")
    case .notify:
        if prayer == .sunrise { return (W("alerts.chipNotify", ["time": at]), W("alerts.whenEnds", ["name": Prayer.fajr.name(model.naming)])) }
        var parts: [String] = []
        if Azan.isAvailable && p.azanPlays(prayer) { parts.append(W("alerts.withAzan")) }
        if p.reminderMinutesBefore > 0 { parts.append(W("alerts.earlyN", ["n": p.reminderMinutesBefore])) }
        return (W("alerts.chipNotify", ["time": at]), parts.isEmpty ? W("alerts.whenBegins") : parts.joined(separator: ", "))
    case .alarm:
        let label = prayer == .fajr ? (p.wakeUp?.label(model.naming) ?? "") : (p.alarm(for: prayer)?.label ?? "")
        var rest = label.prefix(1).lowercased() + label.dropFirst()
        if p.notifies(prayer) && !p.alarmAtStart(prayer) { rest += (rest.isEmpty ? "" : ", ") + W("alerts.notifAtTime") }
        return (W("alerts.alarmWhen", ["when": at]), rest)
    }
}

// MARK: - The main list

private struct AlertsMainList: View {
    @Binding var path: [AlertsPage]
    /// A prayer just switched to Alarm here: a short line says when it rings, with Change time.
    @Binding var justSet: Prayer?
    @Environment(\.look) private var look

    var body: some View {
        Form {
            GuideEntrySection(path: $path).lookRows(look)
            CheckCardSection(path: $path).lookRows(look)
            AlertsDoorsSection(path: $path).lookRows(look)
            ResetAlertsSection(path: $path).lookRows(look)
        }
        .scrollContentBackground(.hidden)
        .background(SkyNow())
        .tint(look.palette.accent)
        .justSetBar(path: $path, justSet: $justSet)
    }
}

/// The short line at the bottom after a prayer is set to Alarm, with Change time.
private struct JustSetBar: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    @Binding var path: [AlertsPage]
    @Binding var justSet: Prayer?

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom) {
            if let prayer = justSet, let at = alertNextDate(prayer, model: model) {
                HStack(spacing: 10) {
                    Image(systemName: "alarm.fill").foregroundStyle(look.palette.actx)
                    Text(W("alerts.alarmSet", ["name": prayer.name(model.naming), "time": model.formatted(at)]))
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 4)
                    Button(W("alerts.changeTime")) { justSet = nil; path.append(.prayer(prayer)) }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(look.palette.actx)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 16).padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: prayer) {
                    try? await Task.sleep(for: .seconds(6))
                    withAnimation { justSet = nil }
                }
            }
        }
    }
}

private extension View {
    func justSetBar(path: Binding<[AlertsPage]>, justSet: Binding<Prayer?>) -> some View {
        modifier(JustSetBar(path: path, justSet: justSet))
    }
}

/// The six doors. Each shows what is set right now, so often there is no need to open it.
private struct AlertsDoorsSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    @Binding var path: [AlertsPage]

    private func door(_ topic: AlertsTopic, _ icon: String, _ title: String, _ sub: String, _ value: String) -> some View {
        Button { path.append(.topic(topic)) } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 26).foregroundStyle(look.palette.actx)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                    Text(sub).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if !value.isEmpty { Text(value).font(.subheadline).foregroundStyle(.secondary) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func count(_ n: Int) -> String { n == 0 ? W("common.off") : W("alerts.doorOn", ["n": n]) }

    var body: some View {
        let p = model.prefs
        let on = Prayer.allCases.filter { p.alertMode($0) != .off }.count
        let alarms = Prayer.allCases.filter { p.alertMode($0) == .alarm }.count + (p.sahurAlarm != nil ? 1 : 0) + (p.tahajjudAlarm != nil ? 1 : 0)
        let reminders = EndReminder.prayers.filter { (p.endMinutes[$0.rawValue] ?? 0) > 0 }.count
            + (p.awayReminder ? 1 : 0) + (p.trackerEnabled && p.windowNudge ? 1 : 0)
        Section {
            door(.alerts, "bell.fill", W("alerts.doorAlerts"), W("alerts.doorAlertsSub"), count(on))
            door(.azan, "mic.fill", W("alerts.doorAzan"), W("alerts.doorAzanSub"), p.azanSound && Azan.isAvailable ? "" : W("common.off"))
            door(.alarms, "alarm.fill", W("alerts.doorAlarms"), W("alerts.doorAlarmsSub"), count(alarms))
            door(.reminders, "hourglass", W("alerts.doorReminders"), W("alerts.doorRemindersSub"), count(reminders))
        }
        Section {
            door(.ramadan, "moon.stars.fill", W("alerts.doorRamadan"), W("alerts.doorRamadanSub"), "")
            door(.quiet, "moon.fill", W("alerts.doorQuiet"), W("alerts.doorQuietSub"), "")
        }
    }
}

/// One short page for one topic. The rows are the same ones that used to sit in the one long list.
private struct AlertsTopicPage: View {
    let topic: AlertsTopic
    @Binding var path: [AlertsPage]
    @Binding var justSet: Prayer?
    @Environment(\.look) private var look
    /// The one See it drawing open on the Reminders page, so the page stays calm.
    @State private var preview: ReminderPreview?

    private var title: String {
        switch topic {
        case .alerts: W("alerts.doorAlerts")
        case .azan: W("alerts.doorAzan")
        case .alarms: W("alerts.doorAlarms")
        case .reminders: W("alerts.doorReminders")
        case .ramadan: W("alerts.doorRamadan")
        case .quiet: W("alerts.doorQuiet")
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                switch topic {
                case .alerts:
                    EachPrayerSection(path: $path, justSet: $justSet).lookRows(look)
                case .azan:
                    AzanSection().lookRows(look)
                case .alarms:
                    NextAlarmSection().lookRows(look)
                    TahajjudAlarmSection().lookRows(look)
                    AlarmSoundSection().lookRows(look)
                    WakeHadithSection(part: .morning).lookRows(look)
                case .reminders:
                    EndReminderSection(preview: $preview).lookRows(look)
                    ExtrasSection(part: .nudge, preview: $preview).lookRows(look)
                    AwayReminderSection(preview: $preview).lookRows(look)
                    FunRemindersRow().lookRows(look)
                case .ramadan:
                    ExtrasSection(part: .fasting).lookRows(look)
                    WakeHadithSection(part: .sahur).lookRows(look)
                case .quiet:
                    FocusSection().lookRows(look)
                    QuietSection().lookRows(look)
                }
            }
            .scrollContentBackground(.hidden)
            .background(SkyNow())
            .tint(look.palette.accent)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // Screenshot helper: jump to the Friday leave row.
                if topic == .alerts, ProcessInfo.processInfo.arguments.contains("-alerts-friday-row") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { proxy.scrollTo("fridayRow", anchor: .center) }
                }
            }
            .justSetBar(path: $path, justSet: $justSet)
        }
    }
}

/// At the top of Alerts: the guide (until it was used or put aside), the Ramadan card in the season, and Your plan.
private struct GuideEntrySection: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    @Binding var path: [AlertsPage]

    var body: some View {
        let p = look.palette
        let ramadanCard = model.ramadanGuideOpen && model.prefs.ramadanGuideYear != model.ramadanGuideHijriYear
        Section {
            if ramadanCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(W("guide.ramadanCard").uppercased()).font(.caption2.weight(.bold)).tracking(0.4).foregroundStyle(p.actx)
                    Text(W("guide.ramadanCardTitle")).font(.headline).foregroundStyle(p.tx)
                    Text(W("guide.ramadanCardSub")).font(.footnote).foregroundStyle(p.tx2)
                    HStack(spacing: 10) {
                        Button { path.append(.guide(AlertGuideAnswers.Question.ramadan.rawValue)) } label: {
                            Text(W("guide.ramadanCardGo")).font(.footnote.weight(.bold))
                                .padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 44)
                                .background(Capsule().fill(p.btn)).foregroundStyle(p.onBtn)
                        }
                        .buttonStyle(.plain)
                        Button { model.prefs.ramadanGuideYear = model.ramadanGuideHijriYear } label: {
                            Text(W("guide.notNow")).font(.footnote.weight(.semibold)).foregroundStyle(p.tx2)
                                .padding(.horizontal, 8).frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !model.prefs.alertGuideDone {
                Button { path.append(.guide(0)) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(W("guide.cardTitle"), systemImage: "wand.and.stars").font(.subheadline.weight(.semibold)).foregroundStyle(p.tx)
                        Text(W("guide.cardSub")).font(.footnote).foregroundStyle(p.tx2)
                        Text(W("guide.guideMe")).font(.footnote.weight(.bold))
                            .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 44)
                            .background(Capsule().fill(p.btn)).foregroundStyle(p.onBtn)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Button { path.append(.plan) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "checklist").foregroundStyle(look.palette.actx)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("guide.planTitle")).font(.headline).foregroundStyle(.primary)
                        Text(W("guide.planRowSub")).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// Far down Alerts: Reset my configuration.
private struct ResetAlertsSection: View {
    @Binding var path: [AlertsPage]
    @State private var ask = false
    var body: some View {
        Section {
            Button(role: .destructive) { ask = true } label: {
                Text(W("guide.reset")).frame(maxWidth: .infinity, minHeight: 36)
            }
        }
        .resetAlertsDialog(isPresented: $ask, path: $path)
    }
}

private struct CheckCardSection: View {
    @Environment(\.look) private var look
    @Binding var path: [AlertsPage]
    var body: some View {
        Section {
            Button { path.append(.check) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "bell.badge").frame(width: 26).foregroundStyle(look.palette.actx)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("alerts.checkPhone")).font(.headline).foregroundStyle(.primary)
                        Text(W("alerts.nfTitle")).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// Set for all prayers: one level and an optional early reminder, applied to the five prayers.
private struct AllFivePage: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    @State private var level: AllLevel = .notify
    @State private var early: Int?
    @State private var fajrToo = true
    @State private var done = false
    @State private var started = false

    private var levels: [AllLevel] { AllLevel.allCases.filter { $0 != .azan || Azan.isAvailable } }

    var body: some View {
        let fajrOwn = model.prefs.wakeUp != nil
        Form {
            Section {
                ForEach(levels) { l in
                    Button { level = l; done = false } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name(l)).foregroundStyle(.primary)
                                Text(detail(l)).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            if level == l { Image(systemName: "checkmark").foregroundStyle(look.palette.actx) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text(W("all.step1"))
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(W("phone.alerts.noFullAzan"))
                    if level == .azan || level == .notify {
                        Text(W("all.azanFoot"))
                    }
                }
            }.lookRows(look)
            if level == .notify || level == .azan {
                Section(W("all.step2")) {
                    Picker(W("early.row"), selection: Binding(get: { early ?? -1 }, set: { early = $0 < 0 ? nil : $0; done = false })) {
                        Text(W("all.keep")).tag(-1)
                        Text(W("common.off")).tag(0)
                        ForEach(Preferences.reminderChoices, id: \.self) { Text(W("common.minBefore", ["n": $0])).tag($0) }
                    }
                    .pickerStyle(.menu)
                }.lookRows(look)
            }
            if fajrOwn {
                Section {
                    Toggle(W("all.fajrToo", ["name": Prayer.fajr.name(model.naming)]), isOn: Binding(get: { fajrToo }, set: { fajrToo = $0; done = false })).lookSwitch()
                } footer: {
                    Text(W("all.fajrTooSub"))
                }.lookRows(look)
            }
            Section {
                Button {
                    apply()
                } label: {
                    Label(done ? W("all.applied") : W("all.apply"), systemImage: done ? "checkmark.circle.fill" : "bell.badge.fill")
                }
            }.lookRows(look)
        }
        .scrollContentBackground(.hidden)
        .background(SkyNow())
        .tint(look.palette.accent)
        .navigationTitle(W("all.row"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !started else { return }
            started = true
            fajrToo = model.prefs.wakeUp == nil
            switch model.prefs.alertMode(.dhuhr) {
            case .alarm: level = .alarm
            case .notify: level = model.prefs.alertChoice(.dhuhr) == .azan ? .azan : .notify
            case .off: level = .off
            }
        }
    }

    private func apply() {
        let mins = (level == .notify || level == .azan) ? early : nil
        withAnimation { model.prefs.applyToAllFive(level, early: mins, includeFajr: fajrToo) }
        Task {
            if level == .off { await WakeUpAlarm.stopRinging() } else { await askForAlerts(); await model.refreshNotificationStatus() }
            done = true
        }
    }

    private func name(_ l: AllLevel) -> String {
        switch l {
        case .off: W("common.off")
        case .notify: W("phone.alerts.notification")
        case .azan: W("all.azanName")
        case .alarm: W("alerts.modeAlarm")
        }
    }

    private func detail(_ l: AllLevel) -> String {
        switch l {
        case .off: W("all.offDesc")
        case .notify: W("all.notifyDesc")
        case .azan: W("all.azanDesc")
        case .alarm: W("all.alarmDesc")
        }
    }
}

private struct EachPrayerSection: View {
    @Environment(AppModel.self) private var model
    @Binding var path: [AlertsPage]
    @Binding var justSet: Prayer?
    @State private var demoOpened = false
    @Environment(\.look) private var look

    var body: some View {
        let friday = Prayer.dhuhr.name(model.naming, isFriday: true)
        Section {
            Button { path.append(.all) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "bell.badge.fill").foregroundStyle(look.palette.actx)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("all.row")).font(.headline).foregroundStyle(.primary)
                        Text(W("all.rowSub")).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ForEach(Prayer.allCases) { prayer in
                let mode = model.prefs.alertMode(prayer)
                let chip = alertChipWords(prayer, model: model)
                row(name: prayer.name(model.naming), mode: mode, lead: chip.lead, rest: chip.rest,
                    open: { path.append(.prayer(prayer)) },
                    control: {
                        Button { path.append(.choose(prayer)) } label: {
                            HStack(spacing: 4) {
                                Text(model.prefs.alertChoice(prayer).word).font(.subheadline.weight(.semibold))
                                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(look.palette.actx)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Capsule().fill(look.palette.tint))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(prayer.name(model.naming))
                        .accessibilityValue(model.prefs.alertChoice(prayer).word)
                        .accessibilityHint(W("alerts.pickHint"))
                    })
            }
            let fridayMode = model.prefs.fridayMode
            row(name: W("alerts.fridayLeave", ["friday": friday]), mode: fridayMode,
                lead: fridayMode == .off ? W("common.off") : (fridayMode == .alarm ? W("alerts.modeAlarm") : W("phone.alerts.notification")),
                rest: W("alerts.fridayStarts", ["when": JumuahLeave.label(model.prefs.jumuahReminderMinutes).lowercased()]),
                open: { path.append(.friday) },
                control: {
                    AlertModePicker(name: friday, modes: AlertMode.allCases, value: fridayMode, pick: { applyFridayMode($0, model: model) })
                })
            .id("fridayRow")
            HeadsUpPicker()
            Button { path.append(.words) } label: {
                HStack {
                    Label(W("alerts.threeWords"), systemImage: "questionmark.circle").foregroundStyle(look.palette.actx)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } header: {
            Text(W("alerts.eachPrayer"))
        } footer: {
            Text(W("phone.alerts.pickOff"))
        }
        .onAppear {
            // Screenshots: -alerts-sheet opens Asar's choice page, once.
            if !demoOpened && ProcessInfo.processInfo.arguments.contains("-alerts-sheet") { demoOpened = true; path.append(.choose(.asr)) }
        }
    }

    private func row<Control: View>(name: String, mode: AlertMode, lead: String, rest: String,
                     open: @escaping () -> Void, @ViewBuilder control: () -> Control) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Name and control share a line only when the name fits on one line.
            // Otherwise (long name like "Jumaat, leave for the masjid", Malay or
            // Indonesian words, big text) the control drops under the name, so the
            // name is never squeezed into a narrow column.
            let label = VStack(alignment: .leading, spacing: 2) {
                Text(name).foregroundStyle(.primary)
                if mode == .off { Text(W("common.off")).font(.footnote).foregroundStyle(.secondary) }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    label.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    control()
                }
                VStack(alignment: .leading, spacing: 8) {
                    label.frame(maxWidth: .infinity, alignment: .leading)
                    control().frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if mode != .off {
                Button(action: open) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: mode.symbol)
                            .foregroundStyle(mode == .alarm ? look.palette.actx : Color.primary)
                            .font(.footnote)
                        (Text(lead).fontWeight(.semibold) + Text(rest.isEmpty ? "" : ", \(rest)"))
                            .font(.footnote)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(W("alerts.change"))
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(look.palette.actx)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(look.palette.actx)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.15)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name), \(lead), \(rest)")
                .accessibilityHint(W("phone.alerts.changeTime"))
            }
        }
        .padding(.vertical, 2)
    }
}

/// "Heads up before": one time for every prayer set to Notify.
private struct HeadsUpPicker: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Picker(selection: Binding(
            get: { model.prefs.reminderMinutesBefore },
            set: { minutes in
                model.prefs.reminderMinutesBefore = minutes
                if minutes > 0 { Task { await askForAlerts() } }
            })) {
            Text(W("common.off")).tag(0)
            ForEach(Preferences.reminderChoices, id: \.self) { Text(W("common.minBefore", ["n": $0])).tag($0) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(W("alerts.headsUp"))
                Text(W("alerts.headsUpSub")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .pickerStyle(.menu)
    }
}

private struct NextAlarmSection: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    /// A prayer alarm is ringing or snoozed right now (checked every few seconds).
    @State private var ringing = false

    var body: some View {
        Section {
            if ringing {
                Button {
                    Task {
                        await WakeUpAlarm.stopRinging()
                        ringing = WakeUpAlarm.isRingingOrSnoozed
                    }
                } label: {
                    Label(W("phone.stopSnoozed"), systemImage: "stop.circle.fill")
                        .font(.body.weight(.semibold))
                }
            }
            if let next = model.nextWakeUp(after: .now) {
                LabeledContent(W("wake.next"), value: nextText(next))
            } else {
                Text(W("wake.noneOn")).foregroundStyle(.secondary)
            }
            if model.prefs.anyAlarm {
                Button(role: .destructive) { turnOffAll() } label: {
                    Label(W("wake.allOff"), systemImage: "alarm.waves.left.and.right")
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(look.palette.actx)
                }
            }
        } footer: {
            Text(alarmNote)
        }
        .task {
            while !Task.isCancelled {
                ringing = WakeUpAlarm.isRingingOrSnoozed
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private var alarmNote: String {
        if #available(iOS 26.0, *) {
            return Device.words(W("alerts.alarmNote26"))
        }
        return W("phone.alerts.alarmAsNotification")
    }

    private func nextText(_ w: AppModel.WakeUp) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = model.timeZone
        let f = DateFormatter()
        f.timeZone = model.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEEE"
        f.locale = AppWords.formatLocale
        let when = cal.isDateInToday(w.date) ? W("common.today") : cal.isDateInTomorrow(w.date) ? W("common.tomorrow") : f.string(from: w.date)
        let what = w.isSahur ? " " + W("phone.alerts.forSahurWord") : w.prayer.map { " " + W("phone.alerts.forNameWord", ["name": $0.name(model.naming, isFriday: model.isFriday(w.date))]) } ?? ""
        return "\(when) \(model.formatted(w.date))\(what)"
    }

    /// Every alarm Off, and anything ringing or snoozed stops now.
    private func turnOffAll() {
        withAnimation {
            model.prefs.wakeUp = nil
            model.prefs.sahurAlarm = nil
            model.prefs.tahajjudAlarm = nil
            for prayer in PrayerAlarmTiming.prayers { model.prefs.setAlarm(nil, for: prayer) }
            model.prefs.jumuahLeaveAlarm = false
        }
        Task {
            await WakeUpAlarm.stopRinging()
            ringing = WakeUpAlarm.isRingingOrSnoozed
        }
    }
}

/// Fun reminders moved here from Settings: one home for everything that makes a sound or a buzz.
private struct FunRemindersRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            NavigationLink { FunRemindersPage() } label: {
                LabeledContent(W("settings.funReminders"), value: funModeName(model.prefs.funReminders))
            }
            .accessibilityIdentifier("alerts-fun-reminders-row")
        } header: {
            Text(W("alerts.extras"))
        }
    }
}

private struct ExtrasSection: View {
    @Environment(AppModel.self) private var model
    /// Fasting: Sahur alarm and the Ramadan reminders. Nudge: the tracker nudge, shown under Reminders.
    enum Part { case fasting, nudge }
    var part: Part = .fasting
    /// The open See it drawing on the Reminders page (the nudge has one).
    var preview: Binding<ReminderPreview?> = .constant(nil)

    var body: some View {
        if part == .fasting { fasting }
        else if model.prefs.trackerEnabled { nudge }
    }

    @ViewBuilder private var fasting: some View {
        Section {
            Toggle(isOn: Binding(
                get: { model.prefs.sahurAlarm != nil },
                set: { setSahur($0 ? SahurTiming.allCases.first : nil) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(W("wake.sahur"))
                    Text(W("wake.sahurSub", ["name": Prayer.fajr.name(model.naming)])).font(.footnote).foregroundStyle(.secondary)
                }
            }.lookSwitch()
            if model.prefs.sahurAlarm != nil {
                ForEach(SahurTiming.allCases) { timing in
                    AlarmChoiceRow(title: timing.label(model.naming), detail: model.nextTime(timing.date), selected: model.prefs.sahurAlarm == timing) {
                        setSahur(timing)
                    }
                }
            }
        } header: {
            Text(W("alerts.fasting"))
        }
        if model.prefs.sahurAlarm != nil {
            Section {
                ForEach(SahurDay.allCases) { day in
                    Toggle(day.label, isOn: Binding(
                        get: { model.prefs.sahurDays.contains(day) },
                        set: { on in
                            if on { model.prefs.sahurDays.insert(day) } else { model.prefs.sahurDays.remove(day) }
                            if model.prefs.sahurDays.isEmpty { model.prefs.sahurDays = [.everyDay] }
                        })).lookSwitch()
                    .disabled(day != .everyDay && model.prefs.sahurDays.contains(.everyDay))
                }
            } header: {
                Text(W("wake.sahurOn"))
            } footer: {
                Text(W("wake.hijriNote"))
            }
        }
        let maghrib = Prayer.maghrib.name(model.naming)
        Section {
            ramadanSwitch(W("settings.imsakAlert"), W("phone.alerts.imsakBody", ["extra": about { model.imsak($0).addingTimeInterval(-600) }]), \.imsakAlert)
            ramadanSwitch(W("settings.berbukaAlert"), W("phone.alerts.berbukaBody", ["time": maghrib, "extra": about { $0.time(.maghrib) }]), \.berbukaAlert)
            ramadanSwitch(W("settings.qiyam"),
                          W("settings.qiyamSub") + (model.nextLastThird().map { " " + W("settings.qiyamAbout", ["time": model.formatted($0)]) } ?? ""),
                          \.qiyamAlert)
        } header: {
            Text(W("alerts.ramadanOnly"))
        } footer: {
            Text(W("alerts.ramadanFoot"))
        }
    }

    @ViewBuilder private var nudge: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: Binding(get: { model.prefs.windowNudge }, set: { model.prefs.windowNudge = $0 })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("settings.nudge"))
                        Text(W("phone.alerts.nudgeSub")).font(.footnote).foregroundStyle(.secondary)
                    }
                }.lookSwitch()
                SeeItButton(which: .nudge, open: preview, hint: W("settings.nudge"))
                if preview.wrappedValue == .nudge {
                    ReminderTimeline(which: .nudge).padding(.bottom, 4).transition(.opacity)
                }
            }
        }
    }

    /// " About 5:23 AM here." when the app knows the time.
    private func about(_ date: (PrayerDay) -> Date) -> String {
        model.nextTime(date).map { W("alerts.aboutHere", ["time": $0]) } ?? ""
    }

    private func ramadanSwitch(_ title: String, _ detail: String, _ key: WritableKeyPath<Preferences, Bool>) -> some View {
        Toggle(isOn: Binding(
            get: { model.prefs[keyPath: key] },
            set: { on in
                model.prefs[keyPath: key] = on
                if on { Task { await askForAlerts() } }
            })) {
            VStack(alignment: .leading, spacing: 2) { Text(title); Text(detail).font(.footnote).foregroundStyle(.secondary) }
        }.lookSwitch()
    }

    private func setSahur(_ timing: SahurTiming?) {
        Task {
            if timing != nil { await askForAlerts() } else { await WakeUpAlarm.stopRinging() }
            withAnimation { model.prefs.sahurAlarm = timing }
        }
    }
}

/// Which voice and how long. Tapping a choice picks it and plays it; tapping again stops it.
private struct AzanChoiceRows: View {
    @Environment(AppModel.self) private var model
    @State private var player: AVAudioPlayer?
    @State private var playing: String?

    private static let names = [
        "asim": W("voice.asim"), "makkah": W("voice.makkah"), "khalaf": W("voice.khalaf"),
        "habib": W("voice.habib"),
        "sudais": W("voice.sudais"), "aqsa": W("voice.aqsa"), "egypt": W("voice.egypt"), "madinah": W("voice.madinah"),
    ]

    @State private var ownSet = OwnAzan.isSet

    private var ownRow: some View { OwnAzanLinkRow() }

    var body: some View {
        let voices = Azan.voices
        let voice = Azan.voiceOrDefault(model.prefs.azanVoice) ?? "asim"
        if ownSet {
            Section { ownRow }
                .onAppear { ownSet = OwnAzan.isSet }
        } else {
        Section {
            if voices.count > 1 {
                ForEach(voices, id: \.self) { v in
                    HStack(spacing: 12) {
                        Button {
                            play(v, voice: v, full: false)
                        } label: {
                            Image(systemName: playing == v ? "stop.circle.fill" : "play.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.tint)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("\(playing == v ? "Stop" : "Listen"), \(Self.names[v] ?? v)")
                        Button {
                            model.prefs.azanVoice = v
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Self.names[v] ?? v).foregroundStyle(.primary)
                                    if let note = note(v) { Text(note).font(.footnote).foregroundStyle(.secondary) }
                                }
                                Spacer()
                                if v == voice { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            ownRow
            if Azan.has(voice, .full) {
                HStack {
                    Text(W("alerts.azanLength"))
                    Spacer()
                    HStack(spacing: 2) {
                        ForEach([false, true], id: \.self) { full in
                            let on = model.prefs.azanFull == full
                            Button {
                                model.prefs.azanFull = full
                                play(full ? "full" : "short", voice: voice, full: full)
                            } label: {
                                Text(full ? W("alerts.azanFull") : W("alerts.azanShort"))
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                                    .frame(maxWidth: .infinity, minHeight: 32)
                                    .background(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 8))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(2)
                    .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    .frame(maxWidth: 210)
                }
            }
        } header: {
            Text(W("alerts.azanVoice"))
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                if Azan.has(voice, .full) {
                    Text(W("phone.alerts.shortFull", ["name": Prayer.fajr.name(model.naming)]))
                }
                Text(W("alerts.azanVoiceSub"))
                    .font(.caption)
            }
        }
        .onAppear { ownSet = OwnAzan.isSet }
        }
    }

    private func note(_ v: String) -> String? {
        if !Azan.has(v, .full) { return W("voice.shortOnly") }
        if Azan.has(v, .fajr) { return W("voice.fajrToo") }
        return nil
    }

    private func play(_ key: String, voice: String, full: Bool) {
        if playing == key { stop(); return }
        stop()
        guard let url = Azan.url(voice, Azan.kind(for: voice, full: full, fajr: false)),
              let p = try? AVAudioPlayer(contentsOf: url) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player = p
        p.play()
        playing = key
        let seconds = p.duration
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds + 0.2))
            if player === p { stop() }
        }
    }

    private func stop() {
        player?.stop()
        player = nil
        playing = nil
    }
}

/// Time Sensitive: let prayer notifications through Focus and Do Not Disturb. Alarms always do.
private struct FocusSection: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { model.prefs.breakThroughFocus }, set: { model.prefs.breakThroughFocus = $0 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(W("alerts.focusBreak"))
                    Text(W("alerts.focusBreakSub")).font(.footnote).foregroundStyle(.secondary)
                }
            }.lookSwitch()
        }
    }
}

private struct AzanSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if Azan.isAvailable {
            Section {
                Toggle(isOn: Binding(get: { model.prefs.azanSound }, set: { model.prefs.azanSound = $0 })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("settings.azan"))
                        Text(W("phone.alerts.azanSub")).font(.footnote).foregroundStyle(.secondary)
                    }
                }.lookSwitch()
            } footer: {
                Text(W("phone.alerts.soundFoot"))
            }
        }
        // Voice and length. Their own azan (the last row here) replaces these, so they hide then.
        if Azan.isAvailable && model.prefs.azanSound && !Azan.voices.isEmpty {
            AzanChoiceRows()
        } else {
            // Azan is off, but their own azan is still reached from this page.
            Section { OwnAzanLinkRow() }
        }
    }
}

private struct QuietSection: View {
    @Environment(AppModel.self) private var model
    /// Every half hour of the day, in minutes past midnight.
    private static let halfHours = Array(stride(from: 0, to: 1440, by: 30))

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { model.prefs.buzzOnly }, set: { model.prefs.buzzOnly = $0 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(W("settings.buzzOnly"))
                    Text(W("alerts.buzzSub")).font(.footnote).foregroundStyle(.secondary)
                }
            }.lookSwitch()
            Toggle(isOn: Binding(get: { model.prefs.quietHours }, set: { model.prefs.quietHours = $0 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(W("settings.quietHours"))
                    Text(W("alerts.quietSub", ["name": Prayer.fajr.name(model.naming)])).font(.footnote).foregroundStyle(.secondary)
                }
            }.lookSwitch()
            if model.prefs.quietHours {
                Picker(W("settings.from"), selection: Binding(get: { model.prefs.quietFrom }, set: { model.prefs.quietFrom = $0 })) {
                    ForEach(Self.halfHours, id: \.self) { Text(model.clock($0)).tag($0) }
                }
                Picker(W("settings.until"), selection: Binding(get: { model.prefs.quietTo }, set: { model.prefs.quietTo = $0 })) {
                    ForEach(Self.halfHours, id: \.self) { Text(model.clock($0)).tag($0) }
                }
            }
        }
    }
}

/// "Your own azan" row, opening the page where they pick an audio file on this iPhone.
private struct OwnAzanLinkRow: View {
    @State private var ownSet = OwnAzan.isSet
    var body: some View {
        NavigationLink {
            OwnAzanView()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(W("phone.azan.own"))
                    Text(ownSet ? W("phone.alerts.yourFile") : W("phone.alerts.pickAudio")).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Text(ownSet ? W("common.on") : W("common.off")).foregroundStyle(.secondary)
            }
        }
        .onAppear { ownSet = OwnAzan.isSet }
    }
}

private struct AlarmSoundSection: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    var body: some View {
        Section {
            ForEach(AlarmSound.choices) { sound in
                let on = (model.prefs.alarmSound == .phone ? .classic : model.prefs.alarmSound) == sound
                Button {
                    model.prefs.alarmSound = sound
                    AlarmPreview.play(sound)
                } label: {
                    HStack {
                        Image(systemName: "play.circle").foregroundStyle(.secondary)
                            .opacity(sound.fileName == nil ? 0 : 1)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sound.label).foregroundStyle(.primary)
                            if sound.fileName == nil && on {
                                Text(W("alerts.classicNote")).font(.footnote).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer()
                        Image(systemName: "checkmark").font(.body.weight(.semibold))
                            .foregroundStyle(look.palette.actx)
                            .opacity(on ? 1 : 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(W("phone.alerts.playsSound"))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        } header: {
            Text(W("wake.sound"))
        } footer: {
            Text(W("phone.alerts.tapSound"))
        }
    }
}

private struct WakeHadithSection: View {
    @Environment(AppModel.self) private var model
    /// The morning hadith sits under Alarms. The two sahur fasting lines sit under Ramadan and fasting.
    enum Part { case morning, sahur }
    var part: Part = .morning
    var body: some View {
        if part == .morning { morning } else if model.prefs.sahurAlarm != nil { sahur }
    }

    @ViewBuilder private var sahur: some View {
        Section {
            HadithView(id: .monThu, style: .line).hadithRow()
            HadithView(id: .whiteDays, style: .line).hadithRow()
        }
    }

    @ViewBuilder private var morning: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("اللَّهُمَّ بَارِكْ لِأُمَّتِي فِي بُكُورِهَا")
                    .font(.title3)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text(W("alerts.morningsHadith"))
                    .font(.body.italic())
                Text(W("alerts.morningsSource"))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
    }
}

/// A choice with a tick, and the time it would next ring.
struct AlarmChoiceRow: View {
    let title: String
    var detail: String? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if let detail { Text(detail).foregroundStyle(.secondary).monospacedDigit() }
                Image(systemName: "checkmark").font(.body.weight(.semibold))
                    .foregroundStyle(Theme.accentText)
                    .opacity(selected ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The big Off, Notify, Alarm cards on a prayer's page.
private struct ModeCards: View {
    @Environment(\.look) private var look
    let modes: [AlertMode]
    let value: AlertMode
    var alarmHelp: String? = nil
    let pick: (AlertMode) -> Void

    var body: some View {
        ForEach(modes) { mode in
            Button { pick(mode) } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: mode.symbol)
                        .frame(width: 22)
                        .foregroundStyle(mode == .alarm ? look.palette.actx : Color.primary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mode.word).font(.body.weight(.semibold)).foregroundStyle(.primary)
                        Text(mode == .alarm ? (alarmHelp ?? mode.help) : mode.help)
                            .font(.footnote).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(look.palette.actx)
                        .opacity(value == mode ? 1 : 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(value == mode ? .isSelected : [])
        }
    }
}

// MARK: - One prayer's page

private struct PrayerAlertPage: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    let prayer: Prayer
    /// Hear it under Azan, Notification and Alarm: one sound at a time.
    @State private var hear = HearIt()

    var body: some View {
        let name = prayer.name(model.naming)
        let p = model.prefs
        let mode = p.alertMode(prayer)
        Form {
            if mode != .off, let at = alertNextDate(prayer, model: model) {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: mode.symbol)
                            .font(.title)
                            .foregroundStyle(mode == .alarm ? look.palette.actx : Color.primary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model.formatted(at)).font(.title.weight(.semibold)).monospacedDigit()
                            Text(W("phone.alerts.yourAt", ["a": name, "b": mode == .alarm ? W("phone.alerts.alarmRingsWord") : W("phone.alerts.notifComesWord"), "c": dayWord(at)]))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }.lookRows(look)
            }
            Section {
                ForEach(AlertChoice.choices(for: prayer, azanAvailable: Azan.isAvailable)) { choice in
                    let on = p.alertChoice(prayer) == choice
                    VStack(alignment: .leading, spacing: 2) {
                        Button { applyAlertChoice(choice, prayer, model: model) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: choice.symbol).frame(width: 22)
                                    .foregroundStyle(choice == .alarm ? look.palette.actx : Color.primary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(choice.word).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                    Text(choice == .alarm && prayer == .fajr ? W("phone.alerts.helpAlarmFajr", ["name": name]) : choice.help)
                                        .font(.footnote).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer()
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(look.palette.actx).opacity(on ? 1 : 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        // Its own button, so hearing a sound never changes the choice.
                        HearItButton(choice: choice, hear: hear).padding(.leading, 34)
                    }
                }
            } header: {
                Text(W("alerts.howReach", ["name": name]))
            }.lookRows(look)
            if mode == .alarm && prayer == .fajr {
                Section {
                    ForEach(WakeUpTiming.allCases) { timing in
                        AlarmChoiceRow(title: timing.label(model.naming), detail: model.nextTime(timing.date), selected: p.wakeUp == timing) {
                            withAnimation { model.prefs.wakeUp = timing }
                        }
                    }
                } header: {
                    Text(W("alerts.whenAlarm"))
                } footer: {
                    Text(W("alerts.movesWith", ["name": name]))
                }.lookRows(look)
            }
            if mode == .alarm && PrayerAlarmTiming.prayers.contains(prayer) {
                Section(W("alerts.whenAlarm")) {
                    ForEach(PrayerAlarmTiming.choices(for: prayer)) { timing in
                        AlarmChoiceRow(title: timing.label,
                                       detail: model.nextTime({ timing.date(start: $0.time(prayer), end: PrayerAlarmTiming.end(of: prayer, in: $0)) }),
                                       selected: p.alarm(for: prayer) == timing) {
                            withAnimation { model.prefs.setAlarm(timing, for: prayer) }
                        }
                    }
                }.lookRows(look)
            }
            if mode == .alarm && !p.alarmAtStart(prayer) {
                Section {
                    Toggle(isOn: Binding(get: { model.prefs.notifies(prayer) }, set: { on in model.prefs.setNotify(on, prayer) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(W("alerts.notifyToo"))
                            Text(W("alerts.notifyTooSub", ["name": name])).font(.footnote).foregroundStyle(.secondary)
                        }
                    }.lookSwitch()
                }.lookRows(look)
            }
            if mode == .notify && prayer != .sunrise {
                Section {
                    HeadsUpPicker()
                } footer: {
                    Text(W("alerts.headsUpSame"))
                }.lookRows(look)
            }
            if prayer == .fajr && p.wakeUp == .fajrMinus30 {
                Section { HadithView(id: .nightPrayer, style: .line).hadithRow() }
            }
        }
        .scrollContentBackground(.hidden)
        .background(SkyNow())
        .tint(look.palette.accent)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { hear.stop() }
    }

    private func dayWord(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = model.timeZone
        return cal.isDateInToday(date) ? W("common.today").lowercased() : W("common.tomorrow").lowercased()
    }
}

// MARK: - Friday

private struct FridayAlertPage: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model

    var body: some View {
        let friday = Prayer.dhuhr.name(model.naming, isFriday: true)
        Form {
            Section {
                ModeCards(modes: AlertMode.allCases, value: model.prefs.fridayMode) {
                    applyFridayMode($0, model: model)
                }
            } header: {
                Text(W("alerts.howReminder"))
            }.lookRows(look)
            JumuahLeaveSection().lookRows(look)
        }
        .scrollContentBackground(.hidden)
        .background(SkyNow())
        .tint(look.palette.accent)
        .navigationTitle(W("jumuah.leaveFor", ["friday": friday]))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Check my phone

/// What this iPhone allows, read from its own settings, with a way to fix each one.
private struct CheckPhonePage: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var notifications: UNAuthorizationStatus = .notDetermined
    @State private var timeSensitive: UNNotificationSetting = .notSupported
    @State private var alarms: AlarmAccess = .unknown

    enum AlarmAccess { case unknown, allowed, denied, notAsked, oldIOS }

    var body: some View {
        let items = glanceItems()
        let fixes = items.filter { !$0.ok }
        let fine = items.filter { $0.ok }
        Form {
            Section {
                TestStep(chooseAlarms: { dismiss() })
            }.lookRows(look)
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(W("hear.glanceTitle")).font(.headline)
                    Text(W("hear.glanceSub")).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if fixes.isEmpty {
                    CheckRow(ok: true, title: W("hear.glanceClear"))
                }
                ForEach(fixes) { glanceRow($0) }
                if !fine.isEmpty {
                    DisclosureGroup(W("hear.glanceFine", ["n": fine.count])) {
                        ForEach(fine) { glanceRow($0) }
                    }
                }
            }.lookRows(look)
        }
        .scrollContentBackground(.hidden)
        .background(SkyNow())
        .tint(look.palette.accent)
        .navigationTitle(W("alerts.checkTitle"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
    }

    private struct GlanceItem: Identifiable {
        let id: String
        let ok: Bool
        let title: String
        var detail: String? = nil
        var button: String? = nil
        var action: (() -> Void)? = nil
    }

    private func glanceRow(_ i: GlanceItem) -> some View {
        CheckRow(ok: i.ok, title: i.title, detail: i.detail, button: i.button, action: i.action)
    }

    /// Everything the phone is checked for. Problems are shown first, the rest fold into one line.
    private func glanceItems() -> [GlanceItem] {
        let friday = Prayer.dhuhr.name(model.naming, isFriday: true)
        let notifyCount = Prayer.obligatory.filter { model.prefs.alertMode($0) == .notify }.count
        var list: [GlanceItem] = []
        switch notifications {
        case .authorized, .provisional, .ephemeral:
            list.append(GlanceItem(id: "notif", ok: true, title: W("alerts.allowed")))
        case .denied:
            list.append(GlanceItem(id: "notif", ok: false, title: W("phone.alerts.notificationsOff"), detail: W("phone.alerts.turnOnIn"),
                                   button: W("phone.alerts.openSettings"), action: openSettings))
        default:
            list.append(GlanceItem(id: "notif", ok: false, title: W("alerts.notAllowedYet"), button: W("alerts.allowButton")) {
                Task { await askForAlerts(); await refresh() }
            })
        }
        switch alarms {
        case .allowed:
            list.append(GlanceItem(id: "alarms", ok: true, title: W("phone.alerts.alarmsAllowed"), detail: W("phone.alerts.alarmsRing")))
        case .denied:
            list.append(GlanceItem(id: "alarms", ok: false, title: W("phone.alerts.alarmsOff"), detail: W("phone.alerts.withoutThem"),
                                   button: W("phone.alerts.openSettings"), action: openSettings))
        case .notAsked:
            list.append(GlanceItem(id: "alarms", ok: false, title: W("phone.alerts.alarmsNotYet"), button: W("phone.alerts.allowAlarms")) {
                Task { await requestAlarms(); await refresh() }
            })
        case .oldIOS:
            list.append(GlanceItem(id: "alarms", ok: false, title: W("phone.alerts.alarmsAsNotif"), detail: W("phone.alerts.fromIos26")))
        case .unknown:
            break
        }
        if timeSensitive == .enabled {
            list.append(GlanceItem(id: "ts", ok: true, title: W("phone.alerts.timeSensitive"), detail: W("phone.alerts.throughFocus")))
        } else {
            list.append(GlanceItem(id: "ts", ok: false, title: W("phone.alerts.focusHolds"), detail: W("phone.alerts.focusHow"),
                                   button: W("phone.alerts.openSettings"), action: openSettings))
        }
        if model.prefs.fridayMode == .notify {
            list.append(GlanceItem(id: "friday", ok: false, title: W("alerts.fridayIsNotify", ["friday": friday]), detail: W("phone.alerts.makeAlarmSilent"),
                                   button: W("alerts.makeAlarm")) { applyFridayMode(.alarm, model: model) })
        }
        if notifyCount > 0 {
            list.append(GlanceItem(id: "notify", ok: false,
                                   title: notifyCount == 1 ? W("hear.notifyOne") : W("hear.notifyMany", ["n": notifyCount]),
                                   detail: W("hear.notifySub"), button: W("hear.chooseAlarms")) { dismiss() })
        }
        if let until = NotificationScheduler.plannedUntil {
            let low = until.timeIntervalSinceNow < 2 * 86_400
            let date = until.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
            list.append(GlanceItem(id: "runway", ok: !low, title: W("alerts.nfRunway", ["date": date]),
                                   detail: low ? W("alerts.nfRunwayLow") : W("alerts.nfRunwayOk")))
        }
        return list
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
    }

    private func refresh() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        notifications = s.authorizationStatus
        timeSensitive = s.timeSensitiveSetting
        alarms = currentAlarmAccess()
    }

    private func currentAlarmAccess() -> AlarmAccess {
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        if #available(iOS 26.0, *) {
            switch AlarmManager.shared.authorizationState {
            case .authorized: return .allowed
            case .denied: return .denied
            case .notDetermined: return .notAsked
            @unknown default: return .unknown
            }
        }
        #endif
        return .oldIOS
    }

    private func requestAlarms() async {
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        if #available(iOS 26.0, *) {
            _ = try? await AlarmManager.shared.requestAuthorization()
        }
        #endif
    }
}

private struct CheckRow: View {
    @Environment(\.look) private var look
    let ok: Bool
    let title: String
    var detail: String? = nil
    var button: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(ok ? look.palette.actx : Theme.gold)
                .font(.title3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.semibold))
                if let detail { Text(detail).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                if let button, let action {
                    Button(button, action: action)
                        .buttonStyle(.bordered)
                        .font(.footnote.weight(.semibold))
                        .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - The bell on the Prayer screen

/// Tap a bell: Off, then Notify, then Alarm, then Off again. A short note at the bottom of the Prayer
/// screen says what the tap did ("Asar is now an alarm. It rings even on silent."), with Undo.
@MainActor
func cycleAlert(_ prayer: Prayer, model: AppModel) {
    let before = AlertSnapshot(model.prefs, prayer)
    let mode = model.prefs.nextAlertMode(prayer)
    applyAlertMode(mode, prayer, model: model, surprise: false)
    let name = prayer.name(model.naming)
    let key: String
    switch mode {
    case .off: key = "alerts.nowOff"
    case .notify: key = model.prefs.alertChoice(prayer) == .azan ? "alerts.nowAzan" : "alerts.nowNotify"
    case .alarm: key = "alerts.nowAlarm"
    }
    var line = W(key, ["name": name])
    // The little surprise for Subuh stays, in the same note.
    if prayer == .fajr, mode != .off, model.prefs.littleSurprises { line += " " + W("alerts.fajrSet", ["name": name]) }
    AccessibilityNotification.Announcement(line).post()
    NotificationCenter.default.post(name: .ptaToast, object: PrayerToast(line: line, undo: { undoAlert(before, model: model) }))
}

/// One prayer's alert settings as they were before a bell tap, so Undo puts them back exactly.
struct AlertSnapshot {
    let prayer: Prayer
    let notificationsEnabled: Bool
    let notifyPrayers: Set<Prayer>
    let wakeUp: WakeUpTiming?
    let alarm: PrayerAlarmTiming?
    let quietPrayers: Set<Prayer>
    let azanSound: Bool

    init(_ p: Preferences, _ prayer: Prayer) {
        self.prayer = prayer
        notificationsEnabled = p.notificationsEnabled
        notifyPrayers = p.notifyPrayers
        wakeUp = p.wakeUp
        alarm = p.alarm(for: prayer)
        quietPrayers = p.quietPrayers
        azanSound = p.azanSound
    }

    func restore(_ p: inout Preferences) {
        p.notificationsEnabled = notificationsEnabled
        p.notifyPrayers = notifyPrayers
        if prayer == .fajr { p.wakeUp = wakeUp } else { p.setAlarm(alarm, for: prayer) }
        p.quietPrayers = quietPrayers
        p.azanSound = azanSound
    }
}

/// Undo on the bell note: the settings go back, and the alerts are set again the way a normal change sets them.
@MainActor
func undoAlert(_ before: AlertSnapshot, model: AppModel) {
    var p = model.prefs
    before.restore(&p)
    withAnimation { model.prefs = p }
    let mode = model.prefs.alertMode(before.prayer)
    Task {
        if mode == .off { await WakeUpAlarm.stopRinging() } else { await askForAlerts() }
    }
}

/// Hold a bell (or tap a prayer on the dial): pick Off, Notify or Alarm, or open its page.
struct AlertMenuItems: View {
    @Environment(AppModel.self) private var model
    let prayer: Prayer

    var body: some View {
        let mode = model.prefs.alertMode(prayer)
        ForEach(AlertMode.modes(for: prayer)) { m in
            Button { applyAlertMode(m, prayer, model: model) } label: {
                Label(m == mode ? W("phone.alerts.onNow", ["name": m.word]) : m.word, systemImage: m.symbol)
            }
        }
        Button { model.openAlerts(.prayer(prayer)) } label: {
            Label(W("phone.alerts.inAlerts", ["name": prayer.name(model.naming)]), systemImage: "slider.horizontal.3")
        }
    }
}

/// A few seconds of an alarm sound, heard when a sound is tapped.
enum AlarmPreview {
    private static var player: AVAudioPlayer?

    static func play(_ sound: AlarmSound) {
        stop()
        // Classic is the iPhone's own alarm, which apps can't play. Nothing stands in for it (a beep sounded
        // like the wrong alarm); the Alarm sound list and Hear it say so in words instead.
        guard let file = sound.fileName,
              let url = Bundle.main.url(forResource: (file as NSString).deletingPathExtension, withExtension: "caf") else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
        let current = player
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            if player === current { stop() }
        }
    }

    static func stop() {
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Early reminders when away from home: one choice per prayer. Home and the check stay on the phone.
private struct AwayReminderSection: View {
    @Environment(AppModel.self) private var model
    @Binding var preview: ReminderPreview?

    private func word(_ m: Int) -> String { m == 60 ? W("early.hour") : W("early.min", ["n": m]) }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: Binding(
                    get: { model.prefs.awayReminder },
                    set: { on in
                        model.prefs.awayReminder = on
                        if on { Task { await askForAlerts() } }
                    })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("early.awaySwitch"))
                        Text(W("early.awaySwitchSub")).font(.footnote).foregroundStyle(.secondary)
                    }
                }.lookSwitch()
                SeeItButton(which: .away, open: $preview, hint: W("early.awayHead"))
                if preview == .away {
                    ReminderTimeline(which: .away).padding(.bottom, 4).transition(.opacity)
                }
            }
            if model.prefs.home == nil {
                Text(W("early.noHome")).font(.footnote).foregroundStyle(.secondary)
            } else if !model.prefs.homeConfirmed {
                HomeQuestionCard()
            }
            if model.prefs.awayReminder {
                ForEach(AwayReminder.prayers) { prayer in
                    Picker(prayer.name(model.naming), selection: Binding(
                        get: { model.prefs.awayMinutes[prayer.rawValue] ?? 0 },
                        set: { model.prefs.awayMinutes[prayer.rawValue] = $0 })) {
                        Text(W("common.off")).tag(0)
                        ForEach(AwayReminder.choices, id: \.self) { Text(word($0)).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
            }
        } header: {
            Text(W("early.awayHead"))
        } footer: {
            Text(model.prefs.awayReminder ? W("phone.alerts.fajrOff")
                 : W("early.privacy"))
        }
    }
}


/// "Before time ends": one quiet reminder per prayer, Off until chosen.
private struct EndReminderSection: View {
    @Environment(AppModel.self) private var model
    @Binding var preview: ReminderPreview?
    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                SeeItButton(which: .ends, open: $preview, hint: W("alerts.endReminder"))
                if preview == .ends {
                    ReminderTimeline(which: .ends).padding(.bottom, 4).transition(.opacity)
                }
            }
            ForEach(EndReminder.prayers) { prayer in
                Picker(prayer.name(model.naming), selection: Binding(
                    get: { model.prefs.endMinutes[prayer.rawValue] ?? 0 },
                    set: { m in
                        model.prefs.endMinutes[prayer.rawValue] = m
                        if m > 0 { Task { await askForAlerts() } }
                    })) {
                    Text(W("common.off")).tag(0)
                    ForEach(EndReminder.choices(for: prayer), id: \.self) { m in
                        Text(prayer == .isha ? W("alerts.endBeforeSubuh", ["name": Prayer.fajr.name(model.naming)]) : W("early.min", ["n": m])).tag(m)
                    }
                }
                .pickerStyle(.menu)
            }
        } header: {
            Text(W("alerts.endReminder"))
        } footer: {
            Text(W("alerts.endReminderSub"))
        }
    }
}

/// Switches in Calm Gold use the light gold fill, not the deep gold used for small words.
private struct LookSwitch: ViewModifier {
    @Environment(\.look) private var look
    func body(content: Content) -> some View {
        content.tint(look == .gold ? look.palette.ac : look.palette.accent)
    }
}

private extension View {
    func lookSwitch() -> some View { modifier(LookSwitch()) }
}

// MARK: - See it, on the Reminders page

/// The three reminders on the Reminders page that can show where they land.
enum ReminderPreview { case ends, nudge, away }

/// See it under a reminder, Hide when its drawing is open. Opening one closes any other on the page.
private struct SeeItButton: View {
    @Environment(\.look) private var look
    let which: ReminderPreview
    @Binding var open: ReminderPreview?
    let hint: String

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) { open = open == which ? nil : which }
        } label: {
            Text(W(open == which ? "settings.hidePreview" : "settings.seeIt"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(look.palette.actx)
        }
        .buttonStyle(.borderless)
        .accessibilityHint(hint)
    }
}

/// Where a reminder lands in today's Asar time: a bar with the time from Asar to Maghrib shaded, and a pin
/// for each reminder. Drawn from what is set now; nothing here changes what is scheduled.
private struct ReminderTimeline: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    let which: ReminderPreview

    private struct Pin {
        let at: Date
        let label: String
        let filled: Bool
    }

    var body: some View {
        if let day = model.day(containing: .now) {
            let start = day.time(.asr), end = day.time(.maghrib)
            drawing(start: start, end: end, pins: pins(start: start, end: end))
        }
    }

    private func pins(start: Date, end: Date) -> [Pin] {
        let p = model.prefs
        switch which {
        case .ends:
            let m = p.endMinutes[Prayer.asr.rawValue] ?? 0
            return [Pin(at: end.addingTimeInterval(Double(-(m > 0 ? m : EndReminder.defaultMinutes)) * 60), label: W("alerts.seeThis"), filled: true)]
        case .nudge:
            return [Pin(at: end.addingTimeInterval(-30 * 60), label: W("alerts.seeThis"), filled: true)]
        case .away:
            let home = max(p.reminderMinutesBefore, 0)
            let away = p.awayMinutes[Prayer.asr.rawValue] ?? 0
            return [Pin(at: start.addingTimeInterval(Double(-home) * 60), label: W("alerts.seeHome"), filled: false),
                    Pin(at: start.addingTimeInterval(Double(-(away > 0 ? away : 30)) * 60), label: W("alerts.seeAway"), filled: true)]
        }
    }

    private func drawing(start: Date, end: Date, pins: [Pin]) -> some View {
        let accent = look.palette.accent
        let asr = "\(Prayer.asr.name(model.naming)) \(model.formatted(start))"
        let maghrib = "\(Prayer.maghrib.name(model.naming)) \(model.formatted(end))"
        // The bar starts a little before the earliest pin, so the pins before Asar fit.
        let first = min(pins.map(\.at).min() ?? start, start)
        let span = max(end.timeIntervalSince(first), 60)
        let lo = first.addingTimeInterval(-span * 0.06), hi = end.addingTimeInterval(span * 0.06)
        let labelRow: CGFloat = 17
        let barY = CGFloat(pins.count) * labelRow + 14
        let height = barY + 34
        return GeometryReader { geo in
            let w = geo.size.width
            let x: (Date) -> CGFloat = { t in
                CGFloat(t.timeIntervalSince(lo) / hi.timeIntervalSince(lo)) * w
            }
            ZStack(alignment: .topLeading) {
                // The track, in a quiet grey, and the time to pray shaded on it.
                Capsule().fill(Color.primary.opacity(0.12))
                    .frame(width: w, height: 8)
                    .offset(y: barY - 4)
                Capsule().fill(accent.opacity(0.35))
                    .frame(width: max(x(end) - x(start), 8), height: 8)
                    .offset(x: x(start), y: barY - 4)
                Rectangle().fill(accent).frame(width: 2, height: 16).offset(x: x(start) - 1, y: barY - 8)
                Rectangle().fill(accent).frame(width: 2, height: 16).offset(x: x(end) - 1, y: barY - 8)
                ForEach(pins.indices, id: \.self) { i in
                    let pin = pins[i]
                    let top = CGFloat(i) * labelRow
                    Rectangle().fill(accent.opacity(0.6))
                        .frame(width: 1.5, height: max(barY - top - labelRow, 2))
                        .offset(x: x(pin.at) - 0.75, y: top + labelRow - 2)
                    Group {
                        if pin.filled {
                            Circle().fill(accent)
                        } else {
                            Circle().strokeBorder(accent, lineWidth: 2.5)
                        }
                    }
                    .frame(width: 13, height: 13)
                    .offset(x: x(pin.at) - 6.5, y: barY - 6.5)
                    place(Text(pin.label).font(.caption.weight(.semibold)).foregroundStyle(look.palette.actx),
                          centre: x(pin.at), top: top, width: w)
                }
                place(Text(asr).font(.caption).foregroundStyle(.secondary), centre: x(start), top: barY + 12, width: w)
                place(Text(maghrib).font(.caption).foregroundStyle(.secondary), centre: x(end), top: barY + 12, width: w)
            }
            .frame(width: w, height: height, alignment: .topLeading)
        }
        .frame(height: height)
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pins.map { "\($0.label), \(model.formatted($0.at))" }.joined(separator: ". ") + ". \(asr). \(maghrib)")
    }

    /// A label centred on x, kept inside the drawing at either end.
    private func place(_ text: some View, centre x: CGFloat, top: CGFloat, width w: CGFloat) -> some View {
        text
            .lineLimit(1)
            .fixedSize()
            .alignmentGuide(.leading) { d in -min(max(x - d.width / 2, 0), max(w - d.width, 0)) }
            .alignmentGuide(.top) { _ in -top }
    }
}

// MARK: - Tahajjud alarm

/// The Tahajjud alarm on the Alarms page, not only in the guided setup: Off, 30 minutes or 1 hour before Subuh.
private struct TahajjudAlarmSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // The older "30 min before Subuh for tahajjud" of the Subuh alarm counts as this alarm, as in the guide.
        let current = model.prefs.tahajjudAlarm ?? (model.prefs.wakeUp == .fajrMinus30 ? TahajjudTiming.fajrMinus30 : nil)
        Section {
            VStack(alignment: .leading, spacing: 2) {
                Text(W("alerts.tahajjudRow"))
                Text(W("alerts.tahajjudRowSub", ["fajr": Prayer.fajr.name(model.naming)])).font(.footnote).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            AlarmChoiceRow(title: W("common.off"), selected: current == nil) { set(nil) }
            ForEach(TahajjudTiming.allCases) { timing in
                AlarmChoiceRow(title: timing.label(model.naming), detail: model.nextTime(timing.date), selected: current == timing) {
                    set(timing)
                }
            }
        }
    }

    /// The same change the guided setup makes for its Tahajjud question.
    private func set(_ timing: TahajjudTiming?) {
        var p = model.prefs
        if p.wakeUp == .fajrMinus30 { p.wakeUp = nil }
        p.tahajjudAlarm = timing
        withAnimation { model.prefs = p }
        Task {
            if timing != nil { await askForAlerts() } else { await WakeUpAlarm.stopRinging() }
        }
    }
}

// MARK: - Hear it

/// Hear it beside Azan, Notification and Alarm: a few seconds of the real sound. One sound at a time,
/// and pressing it never changes the choice. The page stops it when it goes away.
@Observable
final class HearIt {
    private(set) var playing: AlertChoice?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var round = 0

    func toggle(_ choice: AlertChoice, voice: String, alarm: AlarmSound) {
        if playing == choice { stop(); return }
        stop()
        let seconds: Double
        switch choice {
        case .azan:
            // Their own azan comes first, as in the real notification; otherwise the chosen voice's short call.
            let url = OwnAzan.fileURL ?? Azan.voiceOrDefault(voice).flatMap { v in Azan.url(v, Azan.kind(for: v, full: false, fajr: false)) }
            guard let url, let p = try? AVAudioPlayer(contentsOf: url) else { return }
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            player = p
            p.play()
            // A notification plays up to 30 seconds of it.
            seconds = min(p.duration, 30) + 0.2
        case .notification:
            AudioServicesPlaySystemSound(SystemSoundID(1007))
            seconds = 1.5
        case .alarm:
            // Classic is the phone's own alarm, which apps can't play: the row says so instead.
            guard alarm.fileName != nil else { return }
            AlarmPreview.play(alarm)
            seconds = 5
        case .off:
            return
        }
        playing = choice
        let mine = round
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, self.round == mine else { return }
            self.stop()
        }
    }

    func stop() {
        round += 1
        if player != nil {
            player?.stop()
            player = nil
            // Let music the person was playing carry on.
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        if playing == .alarm { AlarmPreview.stop() }
        playing = nil
    }
}

/// The small Hear it button under a choice's line. For Alarm with Classic chosen, a short line instead.
private struct HearItButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    let choice: AlertChoice
    let hear: HearIt

    var body: some View {
        if choice == .alarm && model.prefs.alarmSound.fileName == nil {
            Text(W("alerts.classicNote"))
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else if choice != .off {
            let on = hear.playing == choice
            Button {
                hear.toggle(choice, voice: model.prefs.azanVoice, alarm: model.prefs.alarmSound)
            } label: {
                Label(W(on ? "alerts.azanStop" : "alerts.hearIt"), systemImage: on ? "stop.circle.fill" : "play.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(look.palette.actx)
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityHint(choice.word)
        }
    }
}

// MARK: - The self check

/// "Make sure you hear it": looks at what iOS lets an app read, puts the likely reasons in order, then
/// walks through one fix at a time. Every fix ends with a real test alert. The last step is always an alarm.
/// Mockup: hear-it-selfcheck/selfcheck-mockup.html
private struct TestStep: View {
    @Environment(\.look) private var look
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    /// "Choose which prayers" on the alarm step: leave this page for the list.
    var chooseAlarms: () -> Void

    enum Phase { case start, scanning, result, fix, testing, heard, done }
    enum Fix { case notif, sound, ts, tsApp, focus, lowPower, silent, volume, alarm }

    struct Findings {
        var notifications: UNAuthorizationStatus = .notDetermined
        var sound: UNNotificationSetting = .notSupported
        var timeSensitive: UNNotificationSetting = .notSupported
        /// nil when the person did not let us see Focus.
        var focusOn: Bool? = nil
        var lowPower = false
    }

    private struct FixText {
        let title: String
        let why: String
        var steps: [String] = []
        var note: String? = nil
        var button: String? = nil
        var action: (() -> Void)? = nil
    }

    @State private var phase: Phase = .start
    @State private var found = Findings()
    @State private var queue: [Fix] = []
    @State private var index = 0
    @State private var seconds = 4
    @State private var stillOff = false
    @State private var madeAlarm = false
    @State private var running: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch phase {
            case .start: startView
            case .scanning:
                heading(W("chk.scanning"), W("chk.scanningSub"))
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 12)
            case .result: resultView
            case .fix: fixView
            case .testing:
                heading(W("hear.comingTitle", ["n": seconds]), W("chk.testingSub"))
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 12)
                secondary(W("hear.restart")) { reset() }
            case .heard: heardView
            case .done: doneView
            }
        }
        .animation(.easeInOut(duration: 0.2), value: phase)
        .onDisappear { running?.cancel() }
        // A scan or countdown that was cut off by leaving the page starts again from the beginning.
        .onAppear { if phase == .scanning || phase == .testing { phase = .start } }
    }

    // MARK: screens

    private var startView: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading(W("chk.startTitle"), W("chk.startBody"))
            Text(W("chk.startFocus")).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            primary(W("chk.start")) { begin() }
        }
    }

    private var resultView: some View {
        let list = problems(found)
        return VStack(alignment: .leading, spacing: 10) {
            Text(list.isEmpty ? W("chk.foundNone") : (list.count == 1 ? W("chk.foundOne") : W("chk.foundMany", ["n": list.count])))
                .font(.caption.weight(.bold)).textCase(.uppercase).foregroundStyle(look.palette.actx)
            heading(headline(list), list.isEmpty ? W("chk.subNone") : W("chk.subFound"))
            ForEach(checkRows(), id: \.title) { r in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: r.ok == nil ? "questionmark.circle" : (r.ok == true ? "checkmark.circle.fill" : "exclamationmark.circle.fill"))
                        .foregroundStyle(r.ok == nil ? Color.secondary : (r.ok == true ? look.palette.actx : Theme.gold))
                        .font(.title3).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.title).font(.subheadline.weight(.semibold))
                        if let d = r.detail { Text(d).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    }
                }
                .accessibilityElement(children: .combine)
            }
            primary(list.isEmpty ? W("chk.sendTest") : W("chk.fixIt")) {
                queue = fullQueue(found)
                if list.isEmpty { index = -1; running = Task { await runTest() } } else { index = 0; stillOff = false; phase = .fix }
            }
            Text(W("chk.stopNote")).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var fixView: some View {
        let fix = queue[index]
        let t = text(fix)
        let last = fix == .alarm
        let cannotSee = fix == .silent || fix == .volume || (fix == .focus && found.focusOn == nil)
        let steps = max(queue.count - 1, 1)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                ForEach(0..<queue.count, id: \.self) { i in
                    Capsule().fill(i < index ? look.palette.actx : Color.secondary.opacity(0.25)).frame(height: 5)
                }
            }
            .accessibilityHidden(true)
            Text(last ? W("chk.lastStep") : W(cannotSee ? "chk.fixCant" : "chk.fixN", ["n": index + 1, "t": steps]))
                .font(.caption.weight(.bold)).textCase(.uppercase).foregroundStyle(look.palette.actx)
            heading(t.title, t.why)
            if stillOff {
                Text(W("chk.stillOff")).font(.footnote.weight(.semibold)).foregroundStyle(Theme.gold)
            }
            ForEach(Array(t.steps.enumerated()), id: \.offset) { n, s in
                Text("\(n + 1). \(s)").font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            if let note = t.note {
                Text(note).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let b = t.button, let a = t.action {
                Button(b, action: a).buttonStyle(.bordered).font(.footnote.weight(.semibold))
            }
            if last {
                let name = Prayer.fajr.name(model.naming)
                primary(W("alerts.nfMakeAlarm", ["name": name])) {
                    applyAlertMode(.alarm, .fajr, model: model)
                    madeAlarm = true
                    phase = .done
                }
                secondary(W("hear.chooseAlarms")) { chooseAlarms() }
                link(W("chk.noThanks")) { madeAlarm = false; phase = .done }
            } else {
                primary(W("hear.didThis")) { didThis() }
                link(W("chk.skip")) { index += 1; stillOff = false }
            }
        }
    }

    private var heardView: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading(W("chk.heardTitle"), W("chk.heardSub"))
            HStack(spacing: 8) {
                choice(W("hear.yesHeard"), on: true) { madeAlarm = false; phase = .done }
                choice(W("alerts.nfNo"), on: false) {
                    index = min(index + 1, queue.count - 1)
                    stillOff = false
                    phase = .fix
                }
            }
            Text(W("chk.heardNo")).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var doneView: some View {
        VStack(alignment: .leading, spacing: 10) {
            CheckRow(ok: true, title: madeAlarm ? W("chk.alarmDone", ["name": Prayer.fajr.name(model.naming)]) : W("hear.allGood"))
            secondary(W("chk.runAgain")) { reset() }
        }
    }

    // MARK: what is found, and in what order

    /// What is switched off and can be seen. Most likely first.
    private func problems(_ f: Findings) -> [Fix] {
        var list: [Fix] = []
        switch f.notifications {
        case .authorized, .provisional, .ephemeral: break
        default: list.append(.notif)
        }
        if !list.contains(.notif) {
            if f.sound == .disabled { list.append(.sound) }
            if f.timeSensitive == .disabled { list.append(.ts) }
        }
        if !model.prefs.breakThroughFocus { list.append(.tsApp) }
        if f.focusOn == true { list.append(.focus) }
        if f.lowPower { list.append(.lowPower) }
        return list
    }

    /// Everything to try, in order: what was found, then what only the person can see, then the alarm.
    private func fullQueue(_ f: Findings) -> [Fix] {
        var q = problems(f)
        q.append(.silent)
        if f.focusOn == nil { q.append(.focus) }
        q.append(.volume)
        q.append(.alarm)
        return q
    }

    private func headline(_ list: [Fix]) -> String {
        switch list.first {
        case .notif: return W("chk.headNotif")
        case .sound: return W("chk.headSound")
        case .ts, .tsApp: return W("chk.headTs")
        case .focus: return W("chk.headFocus")
        case .lowPower: return W("chk.headLow")
        default: return W("chk.headNone")
        }
    }

    private struct CheckLine { let ok: Bool?; let title: String; var detail: String? = nil }

    private func checkRows() -> [CheckLine] {
        let f = found
        var rows: [CheckLine] = []
        let notifOK: Bool
        switch f.notifications {
        case .authorized, .provisional, .ephemeral: notifOK = true
        default: notifOK = false
        }
        rows.append(CheckLine(ok: notifOK, title: notifOK ? W("alerts.allowed") : W("phone.alerts.notificationsOff")))
        if notifOK {
            rows.append(CheckLine(ok: f.sound != .disabled, title: f.sound != .disabled ? W("chk.okSound") : W("chk.badSound")))
            let ts = f.timeSensitive != .disabled && model.prefs.breakThroughFocus
            rows.append(CheckLine(ok: ts, title: ts ? W("phone.alerts.timeSensitive") : W("chk.badTs"),
                                  detail: ts ? W("chk.okTsSub") : nil))
        }
        if let on = f.focusOn {
            rows.append(CheckLine(ok: !on, title: on ? W("chk.focusOn") : W("chk.focusOff")))
        }
        rows.append(CheckLine(ok: !f.lowPower, title: f.lowPower ? W("chk.lowOn") : W("chk.lowOff")))
        if model.prefs.azanSound { rows.append(CheckLine(ok: true, title: W("chk.azanOn"))) }
        rows.append(CheckLine(ok: nil, title: W("chk.cantSee"), detail: W("chk.cantSeeSub")))
        if f.focusOn == nil { rows.append(CheckLine(ok: nil, title: W("chk.cantSeeFocus"), detail: W("chk.cantSeeSub"))) }
        return rows
    }

    private func text(_ fix: Fix) -> FixText {
        let appPath = W("hear.rSoundS1")
        switch fix {
        case .notif:
            // Never asked yet: the app is not in Settings until iOS has asked, so ask now.
            if found.notifications == .notDetermined {
                return FixText(title: W("alerts.notAllowedYet"), why: W("chk.whyNotif"),
                               button: W("alerts.allowButton")) { Task { await askForAlerts() } }
            }
            return FixText(title: W("phone.alerts.notificationsOff"), why: W("chk.whyNotif"), steps: [appPath, W("hear.rOffS2")],
                           button: W("phone.alerts.openSettings"), action: openSettings)
        case .sound:
            return FixText(title: W("chk.badSound"), why: W("chk.whySound"), steps: [appPath, W("hear.rSoundS2")],
                           button: W("phone.alerts.openSettings"), action: openSettings)
        case .ts:
            return FixText(title: W("chk.badTs"), why: W("chk.whyTs"), steps: [appPath, W("chk.tsS2")],
                           button: W("phone.alerts.openSettings"), action: openSettings)
        case .tsApp:
            return FixText(title: W("chk.badTsApp"), why: W("chk.whyTsApp"),
                           button: W("chk.turnOn")) { model.prefs.breakThroughFocus = true }
        case .focus:
            return FixText(title: found.focusOn == true ? W("chk.fixFocusOn") : W("chk.fixFocusAsk"), why: W("chk.focusWhy"),
                           steps: [W("chk.focusS1"), W("chk.focusS2"), W("chk.focusS3")], note: W("chk.focusNote"))
        case .lowPower:
            return FixText(title: W("hear.rLow"), why: W("chk.whyLow"), steps: [W("hear.rLowS1"), W("hear.rLowS2")])
        case .silent:
            return FixText(title: W("chk.askSilent"), why: W("chk.whySilent"), steps: [W("hear.rSilentS1"), W("hear.rSilentS2")])
        case .volume:
            return FixText(title: W("chk.askVolume"), why: W("chk.whyVolume"), steps: [W("chk.volumeS1"), W("chk.volumeS2")])
        case .alarm:
            return FixText(title: W("hear.rAlarm"), why: W("chk.whyAlarm"))
        }
    }

    // MARK: actions

    private func reset() {
        running?.cancel()
        stillOff = false
        madeAlarm = false
        phase = .start
    }

    /// Start: look at the phone, then show what was found.
    @MainActor
    private func begin() {
        running?.cancel()
        phase = .scanning
        running = Task { @MainActor in
            await scan()
            if Task.isCancelled { return }
            phase = .result
        }
    }

    /// "I did this": look again. If what was found is still off, say so. Otherwise send a real test.
    @MainActor
    private func didThis() {
        running?.cancel()
        let fix = queue[index]
        running = Task { @MainActor in
            await scan()
            if Task.isCancelled { return }
            if [.notif, .sound, .ts, .tsApp].contains(fix), problems(found).contains(fix) { stillOff = true; return }
            stillOff = false
            await runTest()
        }
    }

    /// Sends a real test, counts down while it arrives, then asks if it was heard.
    @MainActor
    private func runTest() async {
        seconds = 4
        phase = .testing
        let ok = await sendSampleAlert(model: model)
        if Task.isCancelled { return }
        guard ok else {
            // Not allowed to send at all: start again from what is switched off.
            await scan()
            if Task.isCancelled { return }
            queue = fullQueue(found)
            index = 0
            stillOff = true
            phase = .fix
            return
        }
        while seconds > 0 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            if Task.isCancelled { return }
            seconds -= 1
        }
        phase = .heard
    }

    @MainActor
    private func scan() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        var f = Findings()
        f.notifications = s.authorizationStatus
        f.sound = s.soundSetting
        f.timeSensitive = s.timeSensitiveSetting
        f.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        f.focusOn = await readFocus()
        found = f
    }

    /// Whether a Focus is on, only if the person allows the app to see it. Never the name of the Focus.
    @MainActor
    private func readFocus() async -> Bool? {
        let center = INFocusStatusCenter.default
        if center.authorizationStatus == .notDetermined { _ = await center.requestAuthorization() }
        guard center.authorizationStatus == .authorized else { return nil }
        return center.focusStatus.isFocused
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
    }

    // MARK: pieces

    private func heading(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).fixedSize(horizontal: false, vertical: true)
            Text(sub).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func primary(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(look.palette.btn))
                .foregroundStyle(look.palette.onBtn)
        }
        .buttonStyle(.plain)
    }

    private func secondary(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(Color.secondary.opacity(0.15)))
                .foregroundStyle(Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func link(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
    }

    private func choice(_ title: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(on ? look.palette.btn : Color.secondary.opacity(0.15)))
                .foregroundStyle(on ? look.palette.onBtn : Color.primary)
        }
        .buttonStyle(.plain)
    }
}
