import Foundation
import SwiftUI
import WatchConnectivity
import WidgetKit

/// Holds what the phone last sent. The phone's app sends the next 7 days of times
/// (already merged with the official tables) whenever they change, so the Watch needs
/// no location or network of its own. The last copy is kept on the Watch, so it works
/// with the phone away.
final class WatchStore: NSObject, ObservableObject, WCSessionDelegate {
    @Published var snapshot: WidgetSnapshot?
    /// The page on screen, 0 for the main page.
    @Published var page = 0
    /// Moves the clock for our own pictures (`-at 2:30`). Always 0 for a person.
    private(set) var shift: TimeInterval = 0
    /// The watch face widgets on a page, for our own pictures.
    private(set) var demoPage: String?

    override init() {
        super.init()
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demo") {
            let style: TodayStyle = args.contains("-sunpath") ? .sunPath : args.contains("-bands") ? .bands
                : args.contains("-simple") ? .simple : args.contains("-gold") ? .gold : .centre
            if let i = args.firstIndex(of: "-lang"), i + 1 < args.count, let lang = AppLang(rawValue: args[i + 1]) { AppLanguage.shared.lang = lang }
            snapshot = .watchSample(style: style, ramadan: args.contains("-ramadan"))
            if args.contains("-list") { page = 1 }
            demoPage = args.contains("-faces") ? "colour" : args.contains("-facesmono") ? "mono" : nil
            if let i = args.firstIndex(of: "-at"), i + 1 < args.count, let zone = snapshot?.timeZone {
                let hm = args[i + 1].split(separator: ":").compactMap { Int($0) }
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = zone
                if hm.count == 2 { shift = Double(hm[0] * 3600 + hm[1] * 60) - Date.now.timeIntervalSince(cal.startOfDay(for: .now)) }
            }
        } else {
            snapshot = WidgetSnapshot.load()
        }
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        receive(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    private func receive(_ context: [String: Any]) {
        guard !ProcessInfo.processInfo.arguments.contains("-demo"),
              let data = context["snapshot"] as? Data,
              let received = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else { return }
        received.save()
        SecondJumuah.set(second: received.secondJumuah, day: "")
        let loaded = WidgetSnapshot.load() ?? received
        DispatchQueue.main.async {
            self.snapshot = loaded
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
