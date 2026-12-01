import Foundation

/// Device details a person can choose to send with a note, so the team can find a problem faster.
/// Only plain facts about the app and the phone. Never a name, an email, an exact location or an
/// advertising ID. The same lines are shown to the person before anything is sent.
/// Same keys and wording as web/src/core/deviceDetails.ts.
struct DetailLine: Equatable {
    let key: String
    let label: String
    let value: String
}

enum DeviceDetails {
    /// Everything the lines are made from, so tests can check them without a phone.
    struct Input {
        var product: String
        var version: String
        var system: String
        var language: String
        var screen: String
        /// "Yes", "No" or "Not asked".
        var alerts: String?
        var look: String
        var theme: String
        var largeText: Bool
        var countryCode: String?
        var city: String?
        var lastProblem: String?
        var more: [DetailLine] = []
    }

    /// The lines shown and sent, in the same order as the web app.
    static func lines(_ i: Input) -> [DetailLine] {
        var out: [DetailLine] = [
            DetailLine(key: "device_product", label: "Product", value: i.product),
            DetailLine(key: "device_version", label: "Version", value: i.version),
            DetailLine(key: "device_system", label: "System", value: i.system),
            DetailLine(key: "device_language", label: "Language", value: i.language),
            DetailLine(key: "device_look", label: "Look", value: "\(i.look), \(i.theme)"),
            DetailLine(key: "device_text_size", label: "Text size", value: i.largeText ? "Large" : "Normal"),
            DetailLine(key: "device_screen", label: "Screen", value: i.screen),
        ]
        if let a = i.alerts { out.append(DetailLine(key: "device_alerts", label: "Alerts allowed", value: a)) }
        if let c = i.countryCode, !c.isEmpty { out.append(DetailLine(key: "device_country", label: "Country", value: c.uppercased())) }
        if let c = i.city, !c.isEmpty { out.append(DetailLine(key: "device_city", label: "City", value: c)) }
        out += i.more
        if let p = i.lastProblem, !p.isEmpty { out.append(DetailLine(key: "device_last_problem", label: "Last problem", value: p)) }
        return out
    }

    /// The lines as plain text, added to the note itself so they are there even without the form fields.
    static func text(_ lines: [DetailLine]) -> String {
        (["Device details"] + lines.map { "\($0.label): \($0.value)" }).joined(separator: "\n")
    }

    static let replyYes = "We will write back soon."
    static let replyNo = "Your note has been passed to the team."

    // MARK: The last problem (kept on this phone only)

    private static let lastKey = "pta.lastProblem"

    /// Remembers a short plain line about the last time the app closed unexpectedly. No personal data.
    static func rememberProblem(_ line: String, defaults: UserDefaults = .standard) {
        defaults.set(String(line.replacingOccurrences(of: "\n", with: " ").prefix(160)), forKey: lastKey)
        defaults.set(Date().timeIntervalSince1970, forKey: lastKey + ".at")
    }

    static func lastProblem(defaults: UserDefaults = .standard) -> String? {
        // A line older than about 30 days is no longer offered.
        let at = defaults.double(forKey: lastKey + ".at")
        if at > 0, Date().timeIntervalSince1970 - at > 30 * 86_400 { return nil }
        let v = defaults.string(forKey: lastKey)
        return (v?.isEmpty ?? true) ? nil : v
    }
}
