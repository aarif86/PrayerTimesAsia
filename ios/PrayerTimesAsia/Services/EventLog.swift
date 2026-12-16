import Foundation

/// A short plain list of what the app did lately, kept on this phone only, so a person can read it
/// and choose to send it with a problem report. Only fixed phrases below can ever be written, never
/// free text, a place, a coordinate or a name. The last 50 are kept, for 7 days.
enum EventLog {
    enum Event: String {
        case appOpened = "App opened"
        case alertTapped = "Alert tapped"
        case remindLaterTapped = "Remind me later tapped"
        case trackerTicked = "Tracker day ticked"
        case prayerScreen = "Prayer screen shown"
        case qiblaScreen = "Qibla screen shown"
        case falakScreen = "Falak screen shown"
        case masjidScreen = "Masjid screen shown"
        case settingsScreen = "Settings screen shown"
        case reportOpened = "Problem report opened"
        // Follow me when I travel: what woke the app and what it did, so a missed border switch can be traced.
        case wakeBorderRing = "Woken by a border ring"
        case wakeVisit = "Woken by a stop (visit)"
        case wakeBigMove = "Woken by a big move"
        case wakeRoughFix = "Rough fix, asked again"
        case moveLookupFailed = "Place name lookup failed in the background"
        case moveWidgetsRefreshed = "New place found, widgets refreshed in the background"
    }

    private static let key = "pta.eventLog"
    static let maxCount = 50
    static let keepSeconds: TimeInterval = 7 * 86_400

    static func record(_ e: Event, at: Date = .now, defaults: UserDefaults = .standard) {
        var rows = stored(defaults: defaults)
        // The same event twice within half a minute is one line.
        if let last = rows.last, last.text == e.rawValue, at.timeIntervalSince1970 - last.at < 30 { return }
        rows.append((at.timeIntervalSince1970, e.rawValue))
        rows = trimmed(rows, now: at)
        defaults.set(rows.map { "\(Int($0.at))|\($0.text)" }, forKey: key)
    }

    /// Readable lines, oldest first, such as "5 Dec 16:03 Alert tapped".
    static func lines(now: Date = .now, defaults: UserDefaults = .standard) -> [String] {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en")
        f.dateFormat = "d MMM HH:mm"
        return trimmed(stored(defaults: defaults), now: now).map { "\(f.string(from: Date(timeIntervalSince1970: $0.at))) \($0.text)" }
    }

    static func count(defaults: UserDefaults = .standard) -> Int { lines(defaults: defaults).count }

    static func clear(defaults: UserDefaults = .standard) { defaults.removeObject(forKey: key) }

    private static func stored(defaults: UserDefaults) -> [(at: Double, text: String)] {
        (defaults.stringArray(forKey: key) ?? []).compactMap { row in
            let p = row.split(separator: "|", maxSplits: 1).map(String.init)
            guard p.count == 2, let t = Double(p[0]) else { return nil }
            return (t, p[1])
        }
    }

    private static func trimmed(_ rows: [(at: Double, text: String)], now: Date) -> [(at: Double, text: String)] {
        let fresh = rows.filter { now.timeIntervalSince1970 - $0.at <= keepSeconds }
        return Array(fresh.suffix(maxCount))
    }
}
