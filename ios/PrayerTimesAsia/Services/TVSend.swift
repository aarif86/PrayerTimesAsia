import Foundation

/// Sends the phone's place to an Apple TV (or the mosque screen) that is showing a 6 letter pairing code.
/// Same service the web screen at prayertimes.asia/tv uses (functions/screens.js, screenPairClaim).
/// Only the place goes. No name, no device id.
enum TVSend {
    static let claimURL = "https://asia-southeast1-prayertimes-asia.cloudfunctions.net/screenPairClaim"
    private static let alphabet = Set("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    enum Result: Equatable { case sent, badCode, offline, busy }

    /// What a person typed, tidied: capitals, no spaces or dashes.
    static func tidy(_ text: String) -> String {
        String(text.uppercased().filter { !$0.isWhitespace && $0 != "-" }.prefix(6))
    }

    static func isValid(_ code: String) -> Bool {
        code.count == 6 && code.allSatisfy { alphabet.contains($0) }
    }

    /// The settings text the TV reads: base64url of {"v":1,"place":{name,lat,lng,tz,cc}}.
    static func payload(for place: Place, hijriAdjustment: Int = 0) -> String {
        var p: [String: Any] = ["name": String(place.name.prefix(60)),
                                "lat": place.coordinates.latitude, "lng": place.coordinates.longitude,
                                "tz": place.timeZoneID]
        if let cc = place.countryCode { p["cc"] = cc }
        // The phone's "shift Hijri day" setting, so the TV says Iftar on the same days as the phone.
        let json = (try? JSONSerialization.data(withJSONObject: ["v": 1, "place": p, "hj": hijriAdjustment], options: [.sortedKeys])) ?? Data()
        return json.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func send(_ place: Place, hijriAdjustment: Int = 0, code: String) async -> Result {
        guard isValid(code), let url = URL(string: claimURL) else { return .badCode }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["code": code, "c": payload(for: place, hijriAdjustment: hijriAdjustment)])
        guard let (_, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return .offline }
        switch http.statusCode {
        case 200: return .sent
        case 429: return .busy
        case 500...599: return .offline
        default: return .badCode
        }
    }
}
