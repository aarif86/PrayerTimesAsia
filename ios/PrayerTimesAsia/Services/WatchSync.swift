import Foundation

#if !targetEnvironment(macCatalyst)
import WatchConnectivity

/// Sends a paired Apple Watch the same week of times the widgets use (already merged
/// with the official tables), so the Watch needs no location or network of its own.
/// Does nothing when there is no Watch or the Watch app is not installed.
final class WatchSync: NSObject, WCSessionDelegate {
    static let shared = WatchSync()
    private var pending: Data?

    func send(_ snapshot: WidgetSnapshot) {
        guard WCSession.isSupported(), let data = try? JSONEncoder().encode(snapshot) else { return }
        let session = WCSession.default
        if session.delegate == nil { session.delegate = self }
        guard session.activationState == .activated else {
            pending = data
            session.activate()
            return
        }
        push(data, session)
    }

    private func push(_ data: Data, _ session: WCSession) {
        guard session.isPaired, session.isWatchAppInstalled else { return }
        try? session.updateApplicationContext(["snapshot": data])
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated, let data = pending else { return }
        pending = nil
        push(data, session)
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
#else
/// The Mac has no Watch to talk to.
final class WatchSync {
    static let shared = WatchSync()
    func send(_ snapshot: WidgetSnapshot) {}
}
#endif
