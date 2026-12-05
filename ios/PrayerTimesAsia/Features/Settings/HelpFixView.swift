import SwiftUI
import UserNotifications

/// Settings › Help us fix things. Two pages, nothing sent by itself:
/// a problem report the person reads first, and what is stored on this phone.
struct HelpFixRows: View {
    var body: some View {
        NavigationLink { ProblemReportPage() } label: {
            SettingsRow(W("helpfix.report.title"), icon: "doc.text.magnifyingglass", slot: 6, color: .red)
        }
        NavigationLink { StoredDataPage() } label: {
            SettingsRow(W("helpfix.stored.title"), icon: "internaldrive.fill", slot: 7, color: .gray)
        }
    }
}

/// Everything a report would hold, shown first. Sent only when the person taps.
private struct ProblemReportPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    private var lines: [DetailLine] { NoteView.deviceLines(model: model, withCity: false) }

    private var report: String {
        let events = EventLog.lines()
        return ([DeviceDetails.text(lines), "", W("helpfix.report.events")]
            + (events.isEmpty ? [W("helpfix.report.noEvents")] : events)).joined(separator: "\n")
    }

    var body: some View {
        Form {
            Section {
                Text(W("helpfix.report.intro")).font(.subheadline)
                Text(report)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
            } footer: {
                Text(W("helpfix.report.never"))
            }
            Section {
                Button {
                    model.usageAction("tapNote")
                    let fields = Dictionary(uniqueKeysWithValues: lines.map { ($0.key, $0.value) })
                    if let url = Reviews.noteURL(about: NoteView.Kind.broke.subject, note: report, fields: fields) { openURL(url) }
                } label: { Label(W("helpfix.report.send"), systemImage: "paperplane.fill").bold() }
                ShareLink(item: report) { Label(W("helpfix.report.share"), systemImage: "square.and.arrow.up") }
            }
        }
        .navigationTitle(W("helpfix.report.title"))
        .onAppear { EventLog.record(.reportOpened) }
    }
}

/// What lives on this phone, with a copy the person can keep and a way to clear it.
private struct StoredDataPage: View {
    @Environment(AppModel.self) private var model
    @State private var copy: URL?
    @State private var askClear = false

    var body: some View {
        Form {
            Section {
                row(W("helpfix.stored.settings"), W("helpfix.stored.settingsSub"))
                row(W("helpfix.stored.tracker"), W("helpfix.stored.trackerSub").replacingOccurrences(of: "{n}", with: String(model.prefs.prayedLog.count)))
                row(W("helpfix.stored.log"), W("helpfix.stored.logSub").replacingOccurrences(of: "{n}", with: String(EventLog.count())))
            } footer: {
                Text(W("helpfix.stored.promise"))
            }
            Section {
                if let copy {
                    ShareLink(item: copy) { Label(W("helpfix.stored.save"), systemImage: "square.and.arrow.down").bold() }
                }
                Button(role: .destructive) { askClear = true } label: {
                    Label(W("helpfix.stored.clear"), systemImage: "trash")
                }
            }
        }
        .navigationTitle(W("helpfix.stored.title"))
        .task { copy = Self.makeCopy(model.prefs) }
        .confirmationDialog(W("helpfix.stored.clearAsk"), isPresented: $askClear, titleVisibility: .visible) {
            Button(W("helpfix.stored.clearYes"), role: .destructive) { clearAll() }
            Button(W("helpfix.stored.keep"), role: .cancel) {}
        } message: {
            Text(W("helpfix.stored.clearBody"))
        }
    }

    private func row(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(sub).font(.footnote).foregroundStyle(.secondary)
        }
    }

    /// The person's own file. It can hold their saved places, so it is only ever shared by them.
    private static func makeCopy(_ prefs: Preferences) -> URL? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(prefs) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PrayerTimesAsia-my-data.json")
        return (try? data.write(to: url, options: .atomic)) == nil ? nil : url
    }

    private func clearAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        EventLog.clear()
        SettingsBackup.clear()
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        model.prefs = Preferences()
    }
}
