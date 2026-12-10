import Foundation

/// Pairing the TV with a phone, the same way the web mosque screen at prayertimes.asia/tv does it
/// (functions/screens.js). The TV asks for a 6 letter code and shows it with a QR code. The phone opens
/// prayertimes.asia/tv#pair=CODE, picks the place and sends it. The TV then picks the place up.
/// Nothing personal is sent: the TV sends no name, no location and no device id.
enum TVPairing {
    struct Wait: Codable, Equatable {
        var code: String
        var tvKey: String
        var startedAt: Date
    }

    static let base = "https://asia-southeast1-prayertimes-asia.cloudfunctions.net/screenPair"
    /// A code lives about 15 minutes on the server. Ask for a fresh one a little before.
    static let codeLife: TimeInterval = 14 * 60

    static func phoneLink(code: String) -> String { "https://prayertimes.asia/tv#pair=\(code)" }

    static func isValid(code: String) -> Bool {
        code.count == 6 && code.allSatisfy { "ABCDEFGHJKMNPQRSTUVWXYZ23456789".contains($0) }
    }

    /// The TV asks for a code to show. Nil when offline.
    static func start() async -> Wait? {
        guard let url = URL(string: base + "Start") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.httpBody = Data("{}".utf8)
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let code = json["code"] as? String, isValid(code: code),
              let key = json["tvKey"] as? String else { return nil }
        return Wait(code: code, tvKey: key, startedAt: Date())
    }

    enum SyncResult { case place(String), waiting, gone, offline }

    /// Has the phone sent its settings yet? Returns the settings text (base64url JSON) when it has.
    static func sync(_ wait: Wait) async -> SyncResult {
        var comps = URLComponents(string: base + "Sync")
        comps?.queryItems = [URLQueryItem(name: "code", value: wait.code),
                             URLQueryItem(name: "key", value: wait.tvKey),
                             URLQueryItem(name: "rev", value: "0")]
        guard let url = comps?.url else { return .offline }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return .offline }
        if http.statusCode == 404 || http.statusCode == 410 { return .gone }
        guard http.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return .offline }
        if let c = json["c"] as? String, !c.isEmpty { return .place(c) }
        return .waiting
    }

    /// What we keep of the phone's settings: only the place. Same text the web screen reads.
    static func decodePlace(_ text: String) -> TVPlace? {
        var b64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        b64 += String(repeating: "=", count: (4 - b64.count % 4) % 4)
        guard let data = Data(base64Encoded: b64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let p = json["place"] as? [String: Any],
              let lat = p["lat"] as? Double, let lng = p["lng"] as? Double,
              abs(lat) <= 90, abs(lng) <= 180,
              let tzID = p["tz"] as? String, let tz = TimeZone(identifier: tzID) else { return nil }
        let name = (p["name"] as? String).map { String($0.prefix(60)) } ?? ""
        var place = TVPlace(name: name.isEmpty ? "Your place" : name, lat: lat, lng: lng, timeZone: tz, countryCode: p["cc"] as? String)
        if let hj = json["hj"] as? Int, abs(hj) <= 2 { place.hijriAdjust = hj }
        return place
    }
}

/// The paired place is kept on the TV. tvOS can clear this when space is short, so the TV then shows the code again.
enum TVStore {
    private static let placeKey = "tv.place.v1"
    static func save(_ p: TVPlace) {
        let d: [String: Any] = ["name": p.name, "lat": p.coordinates.latitude, "lng": p.coordinates.longitude,
                                "tz": p.timeZone.identifier, "cc": p.countryCode ?? "", "hj": p.hijriAdjust]
        UserDefaults.standard.set(d, forKey: placeKey)
    }
    static func load() -> TVPlace? {
        guard let d = UserDefaults.standard.dictionary(forKey: placeKey),
              let lat = d["lat"] as? Double, let lng = d["lng"] as? Double,
              let tz = (d["tz"] as? String).flatMap(TimeZone.init(identifier:)) else { return nil }
        let cc = d["cc"] as? String
        var place = TVPlace(name: d["name"] as? String ?? "", lat: lat, lng: lng, timeZone: tz, countryCode: (cc?.isEmpty ?? true) ? nil : cc)
        place.hijriAdjust = d["hj"] as? Int ?? 0
        return place
    }
    static func forget() { UserDefaults.standard.removeObject(forKey: placeKey) }
}
