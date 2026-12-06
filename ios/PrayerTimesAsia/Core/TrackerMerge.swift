import Foundation

/// The prayer tracker as one small record, so two of your devices can share it
/// through your own iCloud Keychain (Services/TrackerSync.swift). We never see it.
///
/// Opening the app MERGES: a prayer, sunnah or rest day ticked on either device
/// is kept, and threads already woven never go down. This keeps the rule
/// "a missed prayer never unweaves". An untick on one device sticks on that device
/// and in the shared copy, but comes back if another of your devices still has the
/// tick when it opens the app; that is the price of never losing a tick.
/// The tracker pause (haid, nifas) and the Ramadan fast record are NOT shared,
/// they stay on each device.
struct TrackerRecord: Codable, Equatable, Sendable {
    var prayedLog: [String: Set<Prayer>] = [:]
    var madeUpLog: [String: Set<Prayer>] = [:]
    var sunnahLog: [String: Set<Sunnah.ID>] = [:]
    var excusedDays: Set<String> = []
    var rugArchived = 0.0
    /// Ramadan rugs earned, by Hijri year. On a clash the one with the smaller id wins, so both devices agree.
    var ramadanEarned: [String: String] = [:]

    var isEmpty: Bool {
        prayedLog.isEmpty && madeUpLog.isEmpty && sunnahLog.isEmpty && excusedDays.isEmpty
            && rugArchived == 0 && ramadanEarned.isEmpty
    }

    private static func union<T: Hashable>(_ a: [String: Set<T>], _ b: [String: Set<T>]) -> [String: Set<T>] {
        a.merging(b) { $0.union($1) }
    }

    func merged(with other: TrackerRecord) -> TrackerRecord {
        var out = TrackerRecord()
        out.prayedLog = Self.union(prayedLog, other.prayedLog)
        // Made up stays a subset of prayed.
        let prayed = out.prayedLog
        var madeUp: [String: Set<Prayer>] = [:]
        for (day, set) in Self.union(madeUpLog, other.madeUpLog) {
            let kept = set.intersection(prayed[day] ?? [])
            if !kept.isEmpty { madeUp[day] = kept }
        }
        out.madeUpLog = madeUp
        out.sunnahLog = Self.union(sunnahLog, other.sunnahLog)
        out.excusedDays = excusedDays.union(other.excusedDays)
        out.rugArchived = max(rugArchived, other.rugArchived)
        out.ramadanEarned = ramadanEarned.merging(other.ramadanEarned) { min($0, $1) }
        return out
    }
}

extension Preferences {
    /// The shared part of the tracker.
    var trackerRecord: TrackerRecord {
        TrackerRecord(prayedLog: prayedLog, madeUpLog: madeUpLog, sunnahLog: sunnahLog,
                      excusedDays: excusedDays, rugArchived: rugArchived, ramadanEarned: ramadanEarned)
    }

    /// Puts a merged record back. Nothing else in the settings is touched.
    mutating func apply(_ record: TrackerRecord) {
        prayedLog = record.prayedLog
        madeUpLog = record.madeUpLog
        sunnahLog = record.sunnahLog
        excusedDays = record.excusedDays
        rugArchived = record.rugArchived
        ramadanEarned = record.ramadanEarned
    }
}
