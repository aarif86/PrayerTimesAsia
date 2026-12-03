import Foundation
import MetricKit

/// Apple tells the app, a day or so later, when it closed unexpectedly (MetricKit). We keep one
/// short plain line (what kind of stop, and the day) on this phone only. It is sent with a note
/// only when the person switches device details on, and the exact line is shown first.
final class CrashNote: NSObject, MXMetricManagerSubscriber {
    static let shared = CrashNote()

    func start() { MXMetricManager.shared.add(self) }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for p in payloads {
            if let c = p.crashDiagnostics?.last { Self.save(Self.line(type: c.exceptionType, signal: c.signal, reason: c.terminationReason, end: p.timeStampEnd)) }
            else if p.hangDiagnostics?.last != nil, DeviceDetails.lastProblem() == nil { Self.save(Self.line(text: "App stopped answering", end: p.timeStampEnd)) }
        }
    }

    static func line(type: NSNumber?, signal: NSNumber?, reason: String?, end: Date) -> String {
        var what = "App closed unexpectedly"
        if let r = reason, !r.isEmpty { what += " (\(r.prefix(80)))" }
        else if let s = signal { what += " (signal \(s))" }
        else if let t = type { what += " (exception \(t))" }
        return line(text: what, end: end)
    }

    static func line(text: String, end: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en")
        f.dateFormat = "d MMM"
        return "\(text) on \(f.string(from: end))"
    }

    private static func save(_ s: String) { DeviceDetails.rememberProblem(s) }
}
