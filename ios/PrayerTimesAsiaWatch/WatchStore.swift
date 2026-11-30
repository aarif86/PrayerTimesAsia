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

    override init() {
        super.init()
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demo") {
            let style: TodayStyle = args.contains("-sunpath") ? .sunPath : args.contains("-bands") ? .bands
                : args.contains("-simple") ? .simple : args.contains("-gold") ? .gold : .centre
            snapshot = .watchSample(style: style)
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
        let loaded = WidgetSnapshot.load() ?? received
        DispatchQueue.main.async {
            self.snapshot = loaded
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
