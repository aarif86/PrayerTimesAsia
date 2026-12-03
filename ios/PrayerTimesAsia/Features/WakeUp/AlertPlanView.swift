import SwiftUI

/// "Your plan": what the alerts are set to, one line each with the exact time and a Change button that opens the
/// same question as the guide. Below it, Fine tune each prayer, Set up again with the guide and, far down,
/// Reset my configuration. Mockup: alerts-apple/alerts-guided-v6-mockup.html (Your plan, Reset my configuration).
struct AlertPlanView: View {
    @Binding var path: [AlertsPage]
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    @State private var askReset = false

    private struct Line: Identifiable {
        let id: String
        let symbol: String
        let title: String
        let detail: String?
        let question: AlertGuideAnswers.Question
    }

    var body: some View {
        let p = look.palette
        let lines = planLines()
        ScrollView {
            VStack(spacing: 12) {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark").font(.system(size: 30, weight: .heavy)).foregroundStyle(Color(red: 0.18, green: 0.62, blue: 0.36))
                        .frame(width: 64, height: 64).background(Color(red: 0.18, green: 0.62, blue: 0.36).opacity(0.18), in: Circle())
                    Text(W("guide.planReady")).font(.system(size: 21 * guideScale(look), weight: .bold)).foregroundStyle(p.tx)
                }
                .frame(maxWidth: .infinity).padding(.top, 4).padding(.bottom, 6)
                .accessibilityElement(children: .combine)

                GuideCardColumn {
                    ForEach(Array(lines.enumerated()), id: \.element.id) { i, line in
                        planRow(line)
                        if i < lines.count - 1 { GuideDivider() }
                    }
                }
                if lines.count == 1 {
                    Text(W("guide.planNothing")).font(.footnote).foregroundStyle(p.tx2).padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(spacing: 8) {
                    GuideBigRow(symbol: "sun.max", title: W("guide.planFine"), detail: W("guide.planFineSub")) { path = [] }
                    GuideBigRow(symbol: "star", title: W("guide.planAgain"), detail: W("guide.planAgainSub")) { path.append(.guide(-1)) }
                }
                .padding(.top, 8)

                Button { askReset = true } label: {
                    Text(W("guide.reset")).font(.system(size: 16 * guideScale(look))).foregroundStyle(p.tx2)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(SkyNow().ignoresSafeArea())
        .tint(p.accent)
        .navigationTitle(W("guide.planTitle"))
        .navigationBarTitleDisplayMode(.inline)
        .resetAlertsDialog(isPresented: $askReset, path: $path)
    }

    private func planRow(_ line: Line) -> some View {
        let p = look.palette
        return HStack(spacing: 12) {
            Image(systemName: line.symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(p.ac)
                .frame(width: 40, height: 40).background(p.tint, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(line.title).font(.system(size: 16.5 * guideScale(look), weight: .semibold)).foregroundStyle(p.tx)
                    .fixedSize(horizontal: false, vertical: true)
                if let d = line.detail {
                    Text(d).font(.system(size: 13.5 * guideScale(look))).foregroundStyle(p.tx2).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            Button { path.append(.guide(line.question.rawValue)) } label: {
                Text(W("alerts.change")).font(.system(size: 15, weight: .semibold)).foregroundStyle(p.actx)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(W("alerts.change")), \(line.title)")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(minHeight: 64)
    }

    // MARK: The lines

    private func list(_ prayers: [Prayer]) -> String {
        prayers.map { $0.name(model.naming) }.joined(separator: ", ")
    }

    private func minutesWord(_ m: Int) -> String { m == 60 ? W("early.hour") : W("early.min", ["n": m]) }

    private func planLines() -> [Line] {
        let prefs = model.prefs
        var out: [Line] = []

        // Azan, Notification, Off: the five prayers grouped.
        let five = Prayer.obligatory
        let azan = five.filter { prefs.notifies($0) && prefs.azanPlays($0) }
        let quiet = five.filter { prefs.notifies($0) && !prefs.azanPlays($0) }
        let off = five.filter { !prefs.notifies($0) }
        if azan.count == five.count {
            out.append(Line(id: "azan", symbol: "speaker.wave.2.fill", title: W("guide.planAzanAll"), detail: nil, question: .azan))
        } else {
            var parts: [String] = []
            if !quiet.isEmpty { parts.append(W("guide.planNotifAt", ["list": list(quiet)])) }
            if !off.isEmpty { parts.append(W("guide.planOffAt", ["list": list(off)])) }
            let title = azan.isEmpty ? (parts.isEmpty ? W("guide.planNothing") : parts.removeFirst()) : W("guide.planAzanAt", ["list": list(azan)])
            out.append(Line(id: "azan", symbol: "speaker.wave.2.fill", title: title, detail: parts.isEmpty ? nil : parts.joined(separator: ". "), question: .azan))
        }

        // Subuh alarm and Tahajjud.
        if let w = prefs.wakeUp, w != .fajrMinus30 {
            let at = model.nextTime { w.date(in: $0) }
            out.append(Line(id: "subuh", symbol: "alarm.fill", title: W("guide.planWake"),
                            detail: [w.label(model.naming), at].compactMap { $0 }.joined(separator: ", "), question: .subuhAlarm))
        }
        let tahajjud: TahajjudTiming? = prefs.tahajjudAlarm ?? (prefs.wakeUp == .fajrMinus30 ? .fajrMinus30 : nil)
        if let t = tahajjud {
            let at = model.nextTime { t.date(in: $0) }
            out.append(Line(id: "tahajjud", symbol: "moon.stars.fill", title: W("guide.planTahajjud"),
                            detail: [t.label(model.naming), at].compactMap { $0 }.joined(separator: ", "), question: .tahajjud))
        }

        // Reminders before the prayers.
        let before = PrayerAlarmTiming.prayers.filter { prefs.alarm(for: $0)?.isBeforeStart == true }
        if let first = before.first, let m = prefs.alarm(for: first)?.minutesBeforeStart {
            out.append(Line(id: "remind", symbol: "alarm.fill", title: W("guide.planRemindAlarm"),
                            detail: W("guide.planRemindAlarmSub", ["n": minutesWord(m), "list": list(before)]), question: .reminders))
        } else if prefs.reminderMinutesBefore > 0 {
            out.append(Line(id: "remind", symbol: "bell.fill", title: W("guide.planRemindNotif"),
                            detail: W("guide.planRemindNotifSub", ["n": minutesWord(prefs.reminderMinutesBefore)]), question: .reminders))
        }

        // Leave for Jumaat.
        if prefs.jumuahReminderMinutes > 0 {
            let friday = Prayer.dhuhr.name(model.naming, isFriday: true)
            let span = JumuahLeave.span(prefs.jumuahReminderMinutes, model.appLang)
            let sg = model.activePlace.map { MasjidExtras.inSingapore($0.coordinates, countryCode: $0.countryCode) } ?? false
            let detail = sg
                ? W("guide.planJumaatSub", ["span": span, "session": (prefs.jumuahSession == .first ? W("jumuah.first") : W("jumuah.second")).lowercased()])
                : W("guide.planJumaatSubPlain", ["span": span])
            out.append(Line(id: "jumaat", symbol: "mappin.and.ellipse", title: W(prefs.jumuahLeaveAlarm ? "guide.planJumaatAlarm" : "guide.planJumaatNotif", ["friday": friday]),
                            detail: detail, question: .jumaat))
        }

        // Ramadan: only when there is something set, or it is the season.
        if let s = prefs.sahurAlarm {
            out.append(Line(id: "sahur", symbol: "alarm.fill", title: W("guide.planSahur"),
                            detail: [s.label(model.naming), model.nextTime { s.date(in: $0) }].compactMap { $0 }.joined(separator: ", "), question: .ramadan))
        }
        if model.ramadanGuideOpen && (prefs.imsakAlert || prefs.berbukaAlert) {
            out.append(Line(id: "ramadan", symbol: "moon.fill", title: W("guide.planRamadanLine"), detail: nil, question: .ramadan))
        }
        return out
    }
}

// MARK: - Reset my configuration

extension View {
    /// The "Reset my configuration?" question: Reset and guide me again, Reset azan only, or Cancel.
    func resetAlertsDialog(isPresented: Binding<Bool>, path: Binding<[AlertsPage]>) -> some View {
        modifier(ResetAlertsDialog(isPresented: isPresented, path: path))
    }
}

private struct ResetAlertsDialog: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var path: [AlertsPage]
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.confirmationDialog(W("guide.resetTitle"), isPresented: $isPresented, titleVisibility: .visible) {
            Button(W("guide.resetAndGuide")) { reset(); path = [.guide(0)] }
            Button(W("guide.resetOnly")) { reset(); path = [.plan] }
            Button(W("guide.cancel"), role: .cancel) {}
        } message: {
            Text(W("guide.resetBody"))
        }
    }

    private func reset() {
        withAnimation { model.prefs.resetAlerts() }
        Task { await WakeUpAlarm.stopRinging() }
    }
}
