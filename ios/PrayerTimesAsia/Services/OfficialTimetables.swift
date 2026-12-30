import Foundation
import Observation

/// Exact official timetables when online: MUIS for Singapore and JAKIM e-Solat
/// for Malaysia. Requests carry only a year or a zone code, never coordinates.
/// A downloaded year is kept on disk, so it keeps working offline; without a
/// table the app falls back to its own calculation (never earlier than official).
@MainActor
@Observable
final class OfficialTimetables {
    enum Source: Hashable, Sendable {
        case muis
        case jakim(zone: String)
        /// Kemenag regency/city, by the name Apple gives for where you are.
        case kemenag(regency: String)
        /// London Unified Prayer Timetable (East London Mosque), from the app's
        /// own published copy, so the API key stays in the repo's Actions secrets.
        case london
        /// Brunei's Ministry of Religious Affairs (KHEU) timetable for one zone, from
        /// the app's own published copy (tools/fetch_brunei.py, via ruqqq/prayertimes-database).
        case brunei(zone: String)
        /// New Zealand's FIANZ timetable for one city, from the app's own published
        /// copy (tools/publish_fianz.py, from data/fianz/).
        case fianz(city: String)

        var label: String {
            switch self {
            case .muis: "MUIS official timetable"
            case .jakim(let zone): OfficialTimetables.isMuftiZone(zone) ? "Jabatan Mufti Sarawak · Zon \(Int(zone.dropFirst(3)) ?? 0)" : "JAKIM e-Solat · zone \(zone)"
            case .kemenag(let regency): "Kemenag · \(regency)"
            case .london: "London Unified Prayer Timetable"
            case .brunei(let zone): "Ministry of Religious Affairs, Brunei · zone \(zone)"
            case .fianz(let city): "FIANZ timetable · \(city)"
            }
        }

        /// Authority name for the source badge.
        var authority: String {
            switch self {
            case .muis: "MUIS"
            case .jakim(let zone): OfficialTimetables.isMuftiZone(zone) ? "Mufti Sarawak" : "JAKIM"
            case .kemenag: "Kemenag"
            case .london: "London Unified"
            case .brunei: "KHEU"
            case .fianz: "FIANZ"
            }
        }

        /// The authority's own public timetable page, checked by hand Dec 2026.
        /// Zone or area is what the reader picks on that page, since none of
        /// them take it in the address.
        struct Page: Equatable, Sendable {
            let url: URL
            let name: String
            let site: String
            var zone: String?
            var area: String?

            /// "Opens muis.gov.sg in your browser.", with the zone or area to pick.
            var opensLine: String {
                if let zone { return W("source.officialOpensZone", ["site": site, "zone": zone]) }
                if let area { return W("source.officialOpensArea", ["site": site, "area": area]) }
                return W("source.officialOpens", ["site": site])
            }
        }

        var page: Page {
            switch self {
            case .muis:
                Page(url: URL(string: "https://www.muis.gov.sg/resources/islamic-calendar/")!, name: "MUIS", site: "muis.gov.sg")
            case .jakim(let zone):
                OfficialTimetables.isMuftiZone(zone)
                    ? Page(url: URL(string: "https://muftinegeri.sarawak.gov.my/web/home/index/")!, name: "Jabatan Mufti Sarawak", site: "muftinegeri.sarawak.gov.my", zone: "Zon \(Int(zone.dropFirst(3)) ?? 0)")
                    : Page(url: URL(string: "https://www.e-solat.gov.my/index.php?siteId=24&pageId=24")!, name: "JAKIM e-Solat", site: "e-solat.gov.my", zone: zone)
            case .kemenag(let regency):
                Page(url: URL(string: "https://bimasislam.kemenag.go.id/")!, name: "Bimas Islam", site: "bimasislam.kemenag.go.id", area: regency)
            case .london:
                Page(url: URL(string: "https://www.londonprayertimes.com/")!, name: "London Prayer Times", site: "londonprayertimes.com")
            case .brunei:
                Page(url: URL(string: "https://www.mufti.gov.bn/")!, name: "Brunei State Mufti", site: "mufti.gov.bn")
            case .fianz(let city):
                Page(url: URL(string: "https://fianz.com/prayer-times/")!, name: "FIANZ", site: "fianz.com", area: city)
            }
        }

        /// Subscribable calendar feed built by .github/workflows/feeds.yml
        /// from the same official table (brief v03 §7.3).
        var calendarFeed: URL? {
            let name: String
            switch self {
            case .muis: name = "sg-muis"
            case .jakim(let zone):
                if OfficialTimetables.isMuftiZone(zone) { return nil }
                name = "my-\(zone.lowercased())"
            case .kemenag, .london, .brunei, .fianz: return nil
            }
            return URL(string: "webcal://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/\(name).ics")
        }

        func cacheKey(year: Int) -> String {
            switch self {
            case .muis: "muis-\(year)"
            case .jakim(let zone): "jakim-\(zone)-\(year)"
            case .kemenag(let regency): "kemenag-\(OfficialTimetables.kemenagCore(regency).core)-\(year)"
            case .london: "london-\(year)"
            case .brunei(let zone): "brunei-\(zone)-\(year)"
            case .fianz(let city): "fianz-\(OfficialTimetables.fianzSlug(city))-\(year)"
            }
        }
    }

    /// cacheKey → "yyyy-MM-dd" → prayer rawValue → "HH:mm". Not observed directly
    /// (it fills lazily from disk during view updates); `revision` is.
    @ObservationIgnored private var tables: [String: [String: [String: String]]] = [:]
    /// Bumped whenever a new table is downloaded, so views re-read.
    private(set) var revision = 0
    @ObservationIgnored private var inFlight: Set<String> = []
    @ObservationIgnored private var failedAt: [String: Date] = [:]

    /// data.gov.sg publishes one MUIS dataset per year. Years after release are
    /// read from config/official-sources.json in the GitHub repo (no personal
    /// data is sent), so a new year needs a one-line commit, not an app update.
    static let muisDatasets: [Int: String] = [
        2026: "d_d441e7242e78efc566024dd5b0d9829c",
    ]
    static let remoteConfig = URL(string: "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/main/config/official-sources.json")!

    private static func muisDataset(year: Int) async -> String? {
        if let id = muisDatasets[year] { return id }
        struct Config: Decodable { let muisDatasets: [String: String] }
        guard let data = try? await get(remoteConfig),
              let config = try? JSONDecoder().decode(Config.self, from: data) else { return nil }
        return config.muisDatasets[String(year)]
    }

    /// Which official table applies, if any. Only when the method in use is that
    /// authority's own - a user who pinned another method gets that method.
    /// Choosing MUIS or JAKIM near (not only inside) its country uses that
    /// authority's own table too, e.g. JAKIM's Johor zone from Singapore.
    /// `year` matters only for Selangor: whose code to ask e-Solat for on a day in that year.
    static func source(for place: Place, method: CalculationMethod, zoneOverride: String?,
                       year: Int = Calendar(identifier: .gregorian).component(.year, from: .now)) -> Source? {
        let country = place.countryCode?.uppercased()
        if method.id == "muis", country == "SG" || Geo.distanceKm(place.coordinates, singaporeCentre) <= nearbyKm {
            return .muis
        }
        if method.id == "jakim" {
            let pinned = zoneOverride.map { jakimPinZone($0, near: place.coordinates) }
            if country == "MY" { return .jakim(zone: jakimZone(pinned ?? nearestJakimZone(to: place.coordinates), in: year)) }
            // A pinned zone only counts near Malaysia: its table holds Malaysian clock times.
            if let near = nearestJakimZoneAndDistance(to: place.coordinates), near.1 <= nearbyKm { return .jakim(zone: jakimZone(pinned ?? near.0, in: year)) }
            return nil
        }
        switch (country, method.id) {
        case ("ID", "kemenag"):
            guard let name = place.district ?? place.region ?? (place.name == "Current location" ? nil : place.name)
            else { return nil }
            return .kemenag(regency: name)
        case ("BN", "sea"):
            return .brunei(zone: nearestBruneiZone(to: place.coordinates))
        case ("NZ", "fianz"):
            return .fianz(city: nearestFianzCity(to: place.coordinates))
        case ("GB", "moonsighting") where Geo.distanceKm(place.coordinates, londonCentre) <= londonRadiusKm:
            return .london
        default: return nil
        }
    }

    static let londonFeed = URL(string: "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/gb-london.json")!
    /// Central London; the timetable is for Greater London.
    static let londonCentre = Coordinates(latitude: 51.5074, longitude: -0.1278)
    static let londonRadiusKm = 35.0

    /// New Zealand's FIANZ city timetables, published by the feeds workflow
    /// (tools/publish_fianz.py). The city nearest to you, the same city whose
    /// angles the fianz method uses.
    static let fianzCities: [(String, Double, Double)] = [
        ("Whangarei", -35.7251, 174.3237), ("Auckland", -36.8485, 174.7633), ("Tauranga", -37.6878, 176.1651),
        ("Hamilton", -37.787, 175.279), ("Rotorua", -38.1368, 176.2497), ("Taupo", -38.6857, 176.0702),
        ("New Plymouth", -39.0556, 174.0752), ("Napier", -39.4928, 176.912), ("Hawera", -39.5917, 174.2833),
        ("Taihape", -39.6764, 175.7975), ("Palmerston North", -40.3523, 175.6082), ("Masterton", -40.9597, 175.6575),
        ("Nelson", -41.2706, 173.284), ("Wellington", -41.2865, 174.7762), ("Blenheim", -41.5134, 173.9612),
        ("Christchurch", -43.5321, 172.6362), ("Queenstown", -45.0312, 168.6626), ("Dunedin", -45.8788, 170.5028),
        ("Gore", -46.0988, 168.9456), ("Invercargill", -46.4132, 168.3538),
    ]
    nonisolated static func fianzSlug(_ city: String) -> String { city.lowercased().replacingOccurrences(of: " ", with: "-") }
    static func fianzFeed(city: String) -> URL {
        URL(string: "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/nz-\(fianzSlug(city)).json")!
    }
    static func nearestFianzCity(to c: Coordinates) -> String {
        var best = ("Auckland", Double.greatestFiniteMagnitude)
        for (city, lat, lng) in fianzCities {
            let d = Geo.distanceKm(c, Coordinates(latitude: lat, longitude: lng))
            if d < best.1 { best = (city, d) }
        }
        return best.0
    }

    static func bruneiFeed(zone: String) -> URL {
        URL(string: "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/bn-\(zone.lowercased()).json")!
    }
    /// KHEU's zones: BRN01 Brunei-Muara and Temburong, BRN02 Tutong (+1 min), BRN03 Belait (+3 min).
    static let bruneiPoints: [(String, Double, Double)] = [
        ("BRN01", 4.9031, 114.9398), ("BRN01", 5.0267, 115.0658), ("BRN01", 4.7086, 115.0717),
        ("BRN02", 4.8028, 114.6497),
        ("BRN03", 4.5836, 114.2312), ("BRN03", 4.6069, 114.3217),
    ]

    static func nearestBruneiZone(to c: Coordinates) -> String {
        var best = ("BRN01", Double.greatestFiniteMagnitude)
        for (zone, lat, lng) in bruneiPoints {
            let d = Geo.distanceKm(c, Coordinates(latitude: lat, longitude: lng))
            if d < best.1 { best = (zone, d) }
        }
        return best.0
    }

    /// Plain words for the source line when a table other than the country's own applies.
    static func summary(_ source: Source?, short: Bool = false) -> String? {
        guard case .london = source else { return nil }
        return short
            ? "London Unified Prayer Timetable from East London Mosque, followed by many London masjids."
            : "London Unified Prayer Timetable from East London Mosque, followed by many London masjids. When it can't be downloaded, the app uses the Moonsighting Committee method. Your local masjid may differ by a few minutes."
    }

    static func nearestJakimZone(to c: Coordinates) -> String {
        nearestJakimZoneAndDistance(to: c)?.0 ?? "WLY01"
    }

    /// Sarawak's twelve zones from 1 January 2027 (Jabatan Mufti Sarawak, Zon 1 to Zon 12), as our codes
    /// SWM01 to SWM12. e-Solat still lists the old nine, so these come from the app's own published copy
    /// (tools/publish_sarawak.py), in the same format as gb-london.json. See docs/sarawak-2027.md.
    nonisolated static func isMuftiZone(_ zone: String) -> Bool {
        zone.count == 5 && zone.hasPrefix("SWM") && zone.dropFirst(3).allSatisfy(\.isNumber)
    }
    static func muftiFeed(zone: String) -> URL {
        URL(string: "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/my-\(zone.lowercased()).json")!
    }

    /// The mufti zones, and the e-Solat zone each was in until 31 Dec 2026 (Zon 1 is Bario and Ba'kelalan, Zon 2 Merapok).
    private static let sarawakBefore2027: [String: String] = [
        "SWM01": "SWK02", "SWM02": "SWK01", "SWM03": "SWK01", "SWM04": "SWK03", "SWM05": "SWK02", "SWM06": "SWK03",
        "SWM07": "SWK04", "SWM08": "SWK04", "SWM09": "SWK05", "SWM10": "SWK06", "SWM11": "SWK07", "SWM12": "SWK08",
    ]

    /// The old e-Solat zone for a mufti zone: where the app goes if the mufti's copy cannot be read.
    static func jakimZoneBefore2027(_ zone: String) -> String { sarawakBefore2027[zone] ?? zone }

    /// Selangor's nine district zones, and the larger zone each was in until 31 Dec 2026.
    /// JAKIM reused SGR01 to SGR03, so the same code is another area from 1 January 2027.
    private static let selangorBefore2027: [String: String] = [
        "SGR01": "SGR01", "SGR02": "SGR01", "SGR03": "SGR01", "SGR04": "SGR01", "SGR05": "SGR01",
        "SGR06": "SGR02", "SGR07": "SGR02", "SGR08": "SGR03", "SGR09": "SGR03",
    ]
    private static let reusedZones: Set<String> = ["SGR01", "SGR02", "SGR03"]

    /// The code e-Solat uses in `year` for one of the app's zones (JakimZones uses the 2027 codes).
    static func jakimZone(_ zone: String, in year: Int) -> String {
        year < 2027 ? selangorBefore2027[zone] ?? sarawakBefore2027[zone] ?? zone : zone
    }

    /// What the zone list saves: SGR01 to SGR03 carry "-2027", so a pin made before then
    /// is never read as the new district.
    static func jakimPin(_ zone: String) -> String {
        reusedZones.contains(zone) ? "\(zone)-2027" : zone
    }

    /// The zone (2027 codes) a saved pin means. A plain SGR01 to SGR03 is one of the old,
    /// larger zones: the nearest of its districts. A plain SWK01 to SWK09 is an old Sarawak
    /// zone: the nearest mufti zone that was in it.
    static func jakimPinZone(_ pin: String, near c: Coordinates) -> String {
        if reusedZones.contains(pin) {
            return nearestJakimZoneAndDistance(to: c, only: { selangorBefore2027[$0] == pin })?.0 ?? pin
        }
        if pin.count == 5, pin.hasPrefix("SWK0"), pin.last.map({ $0 != "0" && $0.isNumber }) == true {
            return nearestJakimZoneAndDistance(to: c, only: { sarawakBefore2027[$0] == pin })?.0 ?? pin
        }
        return pin.hasSuffix("-2027") ? String(pin.dropLast(5)) : pin
    }

    static func nearestJakimZoneAndDistance(to c: Coordinates, only: (String) -> Bool = { _ in true }) -> (String, Double)? {
        var best: (String, Double)?
        for (zone, lat, lng) in JakimZones.points where only(zone) {
            let d = Geo.distanceKm(c, Coordinates(latitude: lat, longitude: lng))
            if d < (best?.1 ?? .greatestFiniteMagnitude) { best = (zone, d) }
        }
        return best
    }

    /// Central Singapore, and how far from an authority's area its own table is
    /// still used when you choose that authority (Johor Bahru to Singapore is ~25 km).
    static let singaporeCentre = Coordinates(latitude: 1.3521, longitude: 103.8198)
    static let nearbyKm = 40.0
    /// MUIS years published as a PDF but not yet on data.gov.sg (tools/publish_muis.py).
    static let muisFeed = URL(string: "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/sg-muis.json")!

    func times(_ source: Source, year: Int, month: Int, day: Int) -> [Prayer: String]? {
        _ = revision
        let key = source.cacheKey(year: year)
        if tables[key] == nil, let disk = Self.loadFromDisk(key) { tables[key] = disk }
        guard let row = tables[key]?[String(format: "%04d-%02d-%02d", year, month, day)] else { return nil }
        var out: [Prayer: String] = [:]
        for prayer in Prayer.allCases {
            guard let t = row[prayer.rawValue] else { return nil }
            out[prayer] = t
        }
        return out
    }

    func hasTable(_ source: Source, year: Int) -> Bool {
        let key = source.cacheKey(year: year)
        return tables[key] != nil || Self.loadFromDisk(key) != nil
    }

    /// Downloads the year's table if it isn't cached. Returns true if new data arrived.
    @discardableResult
    func ensure(_ source: Source, year: Int) async -> Bool {
        let key = source.cacheKey(year: year)
        if hasTable(source, year: year) || inFlight.contains(key) { return false }
        if let failed = failedAt[key], Date.now.timeIntervalSince(failed) < 30 * 60 { return false }
        inFlight.insert(key)
        defer { inFlight.remove(key) }
        do {
            let table: [String: [String: String]]
            switch source {
            case .muis:
                // data.gov.sg first; a year MUIS has published but data.gov.sg
                // hasn't yet comes from the app's own feed of MUIS's timetable.
                if let dataset = await Self.muisDataset(year: year),
                   let fromDataset = try? await Self.fetchMUIS(dataset: dataset), fromDataset.count > 25 {
                    table = fromDataset
                } else {
                    table = try Self.parseLondon(try await Self.get(Self.muisFeed)).filter { $0.key.hasPrefix("\(year)-") }
                }
            case .jakim(let zone) where Self.isMuftiZone(zone):
                // Sarawak's twelve zones: the app's own copy of the mufti's timetable. If it cannot be
                // read, e-Solat's old zone for the place is closer, within a few minutes, than the calculation.
                if let fromFeed = try? Self.parseLondon(try await Self.get(Self.muftiFeed(zone: zone))).filter({ $0.key.hasPrefix("\(year)-") }), fromFeed.count > 25 {
                    table = fromFeed
                } else {
                    table = try await Self.fetchJAKIM(zone: Self.jakimZoneBefore2027(zone), year: year)
                }
            case .jakim(let zone):
                table = try await Self.fetchJAKIM(zone: zone, year: year)
            case .kemenag(let regency):
                table = try await fetchKemenag(regency: regency, year: year)
            case .london:
                table = try Self.parseLondon(try await Self.get(Self.londonFeed)).filter { $0.key.hasPrefix("\(year)-") }
            case .brunei(let zone):
                // Same file format as gb-london.json.
                table = try Self.parseLondon(try await Self.get(Self.bruneiFeed(zone: zone))).filter { $0.key.hasPrefix("\(year)-") }
            case .fianz(let city):
                table = try Self.parseLondon(try await Self.get(Self.fianzFeed(city: city))).filter { $0.key.hasPrefix("\(year)-") }
            }
            // A year is ~365 rows; Kemenag comes month by month, so accept a
            // partial year (missing days fall back to the calculation).
            guard table.count > 25 else { throw URLError(.cannotParseResponse) }
            tables[key] = table
            Self.saveToDisk(key, table)
            revision += 1
            return true
        } catch {
            failedAt[key] = .now
            return false
        }
    }

    // MARK: Fetching

    private static func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.setValue("PrayerTimesAsia/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// e-Solat: {"prayerTime":[{"date":"01-Jan-2026","fajr":"06:06:00","syuruk":"07:18:00",
    /// "dhuhr":"13:19:00","asr":"16:42:00","maghrib":"19:17:00","isha":"20:31:00",...}],...}
    /// Month abbreviations are Malay ("Mac", "Ogos", "Dis").
    static func fetchJAKIM(zone: String, year: Int) async throws -> [String: [String: String]] {
        var c = URLComponents(string: "https://www.e-solat.gov.my/index.php")!
        c.queryItems = [.init(name: "r", value: "esolatApi/takwimsolat"),
                        .init(name: "period", value: "year"),
                        .init(name: "zone", value: zone)]
        let thisYear = try parseJAKIM(try await get(c.url!), year: year)
        if thisYear.count > 25 { return thisYear }
        // period=year is only the current year. Another year (next year, read in
        // December) is asked for as a date range.
        c.queryItems = [.init(name: "r", value: "esolatApi/takwimsolat"),
                        .init(name: "period", value: "duration"),
                        .init(name: "zone", value: zone)]
        var request = URLRequest(url: c.url!, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("PrayerTimesAsia/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("datestart=\(year)-01-01&dateend=\(year)-12-31".utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try parseJAKIM(data, year: year)
    }

    static func parseJAKIM(_ data: Data, year: Int) throws -> [String: [String: String]] {
        struct Response: Decodable { let prayerTime: [Row]? }
        struct Row: Decodable {
            let date: String
            let fajr: String, syuruk: String, dhuhr: String, asr: String, maghrib: String, isha: String
        }
        let rows = try JSONDecoder().decode(Response.self, from: data).prayerTime ?? []
        var out: [String: [String: String]] = [:]
        for r in rows {
            guard let date = jakimDate(r.date), date.hasPrefix("\(year)-") else { continue }
            let values = [Prayer.fajr: r.fajr, .sunrise: r.syuruk, .dhuhr: r.dhuhr, .asr: r.asr,
                          .maghrib: r.maghrib, .isha: r.isha]
            var row: [String: String] = [:]
            for (p, v) in values { if let t = hhmm(v) { row[p.rawValue] = [.asr, .maghrib, .isha].contains(p) ? afternoon(t) : t } }
            if row.count == 6 { out[date] = row }
        }
        return out
    }

    /// Asar, Maghrib and Isyak are never before noon: "06:28" there is a typing slip for 18:28.
    private static func afternoon(_ t: String) -> String {
        guard let h = Int(t.prefix(2)), h < 12 else { return t }
        return "\(h + 12)\(t.dropFirst(2))"
    }

    private static let malayMonths: [String: Int] = [
        "jan": 1, "feb": 2, "mac": 3, "mar": 3, "apr": 4, "mei": 5, "may": 5, "jun": 6, "jul": 7,
        "ogos": 8, "ogo": 8, "aug": 8, "sep": 9, "okt": 10, "oct": 10, "nov": 11, "dis": 12, "dec": 12,
    ]

    static func jakimDate(_ s: String) -> String? {
        let parts = s.split(separator: "-")
        guard parts.count == 3, let d = Int(parts[0]), let y = Int(parts[2]),
              let m = malayMonths[parts[1].lowercased()] else { return nil }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// data.gov.sg: {"result":{"records":[{"Date":"2026-01-01","Subuh":"05:44","Syuruk":"07:08",
    /// "Zohor":"13:10","Asar":"16:34","Maghrib":"19:11","Isyak":"20:25"},...]}}
    static func fetchMUIS(dataset: String) async throws -> [String: [String: String]] {
        var c = URLComponents(string: "https://data.gov.sg/api/action/datastore_search")!
        c.queryItems = [.init(name: "resource_id", value: dataset), .init(name: "limit", value: "400")]
        return try parseMUIS(try await get(c.url!))
    }

    static func parseMUIS(_ data: Data) throws -> [String: [String: String]] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = json["result"] as? [String: Any],
              let records = result["records"] as? [[String: Any]] else { throw URLError(.cannotParseResponse) }
        let columns: [(Prayer, [String])] = [
            (.fajr, ["subuh"]), (.sunrise, ["syuruk"]), (.dhuhr, ["zohor", "zuhur"]),
            (.asr, ["asar"]), (.maghrib, ["maghrib"]), (.isha, ["isyak"]),
        ]
        var out: [String: [String: String]] = [:]
        for record in records {
            let lower = Dictionary(record.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { a, _ in a })
            guard let date = (lower["date"] as? String)?.prefix(10) else { continue }
            var row: [String: String] = [:]
            for (prayer, names) in columns {
                guard let raw = names.lazy.compactMap({ lower[$0] as? String }).first,
                      var t = hhmm(raw) else { continue }
                // Guard against a 12-hour afternoon value ("1:10" for 13:10).
                if prayer != .fajr, prayer != .sunrise, let h = Int(t.prefix(2)), h < 11 {
                    t = String(format: "%02d", h + 12) + t.dropFirst(2)
                }
                row[prayer.rawValue] = t
            }
            if row.count == 6 { out[String(date)] = row }
        }
        return out
    }

    /// gb-london.json (tools/fetch_london.py): {"times":{"2026-11-11":{"fajr":"05:43","sunrise":"07:13",...}}}
    static func parseLondon(_ data: Data) throws -> [String: [String: String]] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let days = json["times"] as? [String: [String: Any]] else { throw URLError(.cannotParseResponse) }
        var out: [String: [String: String]] = [:]
        for (date, r) in days where date.count == 10 {
            var row: [String: String] = [:]
            for prayer in Prayer.allCases {
                if let raw = r[prayer.rawValue] as? String, let t = hhmm(raw) { row[prayer.rawValue] = t }
            }
            if row.count == 6 { out[date] = row }
        }
        return out
    }

    /// "06:06:00" / "6:06" → "06:06"
    static func hhmm(_ s: String) -> String? {
        let p = s.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard p.count >= 2, let h = Int(p[0]), let m = Int(p[1]), (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        return String(format: "%02d:%02d", h, m)
    }

    // MARK: Kemenag (Indonesia) via api.myquran.com v2

    /// (id, "KOTA BANDUNG" / "KAB. BOGOR"), downloaded once and cached.
    @ObservationIgnored private var kemenagCities: [(id: String, name: String)]?

    private func fetchKemenag(regency: String, year: Int) async throws -> [String: [String: String]] {
        let cities = try await kemenagCityList()
        guard let id = Self.matchKemenagCity([regency], in: cities) else { throw URLError(.fileDoesNotExist) }
        var out: [String: [String: String]] = [:]
        for month in 1...12 {
            let url = URL(string: "https://api.myquran.com/v2/sholat/jadwal/\(id)/\(year)/\(String(format: "%02d", month))")!
            guard let data = try? await Self.get(url), let rows = try? Self.parseKemenag(data) else { continue }
            out.merge(rows) { a, _ in a }
        }
        return out
    }

    private func kemenagCityList() async throws -> [(id: String, name: String)] {
        if let kemenagCities { return kemenagCities }
        struct Response: Decodable { struct City: Decodable { let id: String; let lokasi: String }; let data: [City] }
        let data: Data
        if let disk = try? Data(contentsOf: Self.directory.appendingPathComponent("kemenag-cities.json")) {
            data = disk
        } else {
            data = try await Self.get(URL(string: "https://api.myquran.com/v2/sholat/kota/semua")!)
            try? FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            try? data.write(to: Self.directory.appendingPathComponent("kemenag-cities.json"), options: .atomic)
        }
        let list = try JSONDecoder().decode(Response.self, from: data).data.map { (id: $0.id, name: $0.lokasi) }
        kemenagCities = list
        return list
    }

    /// {"data":{"jadwal":[{"date":"2026-10-01","subuh":"04:23","terbit":"05:35","dzuhur":"11:46",
    /// "ashar":"14:51","maghrib":"17:50","isya":"18:59",...}]}}
    static func parseKemenag(_ data: Data) throws -> [String: [String: String]] {
        struct Response: Decodable {
            struct Body: Decodable { let jadwal: [Row] }
            struct Row: Decodable {
                let date: String
                let subuh: String, terbit: String, dzuhur: String, ashar: String, maghrib: String, isya: String
            }
            let data: Body
        }
        var out: [String: [String: String]] = [:]
        for r in try JSONDecoder().decode(Response.self, from: data).data.jadwal {
            let values = [Prayer.fajr: r.subuh, .sunrise: r.terbit, .dhuhr: r.dzuhur, .asr: r.ashar,
                          .maghrib: r.maghrib, .isha: r.isya]
            var row: [String: String] = [:]
            for (p, v) in values { if let t = hhmm(v) { row[p.rawValue] = t } }
            if row.count == 6 { out[String(r.date.prefix(10))] = row }
        }
        return out
    }

    enum RegencyKind { case city, regency, unknown }

    /// "Kota Bandung" / "Bandung City" / "KOTA BANDUNG" → ("BANDUNG", .city);
    /// "Kabupaten Bogor" / "Bogor Regency" / "KAB. BOGOR" → ("BOGOR", .regency).
    nonisolated static func kemenagCore(_ name: String) -> (core: String, kind: RegencyKind) {
        let upper = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).uppercased()
            .replacingOccurrences(of: ".", with: " ")
        var tokens = upper.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        var kind = RegencyKind.unknown
        if tokens.first == "KOTA" || tokens.last == "CITY" { kind = .city }
        if ["KAB", "KABUPATEN"].contains(tokens.first ?? "") || tokens.last == "REGENCY" { kind = .regency }
        let filler: Set<String> = ["KOTA", "KAB", "KABUPATEN", "ADMINISTRASI", "ADM", "REGENCY", "CITY", "OF"]
        tokens.removeAll { filler.contains($0) }
        return (tokens.joined(separator: " "), kind)
    }

    /// Best Kemenag id for the given place names (most specific first).
    nonisolated static func matchKemenagCity(_ names: [String], in list: [(id: String, name: String)]) -> String? {
        let entries = list.map { (id: $0.id, key: kemenagCore($0.name)) }
        for name in names {
            let want = kemenagCore(name)
            guard !want.core.isEmpty else { continue }
            let exact = entries.filter { $0.key.core == want.core }
            if let hit = exact.first(where: { $0.key.kind == want.kind }) ?? exact.first(where: { $0.key.kind == .city }) ?? exact.first {
                return hit.id
            }
            // "Jakarta Selatan" / "South Jakarta" → KOTA JAKARTA: whole-word containment, longest wins.
            let words = Set(want.core.split(separator: " ").map(String.init))
            let partial = entries.filter { e in
                let w = e.key.core.split(separator: " ").map(String.init)
                return !w.isEmpty && Set(w).isSubset(of: words)
            }
            if let best = partial.max(by: { a, b in
                (a.key.core.count, a.key.kind == .city ? 1 : 0) < (b.key.core.count, b.key.kind == .city ? 1 : 0)
            }) {
                return best.id
            }
        }
        return nil
    }

    // MARK: Disk cache

    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("OfficialTimetables", isDirectory: true)
    }

    private static func loadFromDisk(_ key: String) -> [String: [String: String]]? {
        let url = directory.appendingPathComponent("\(key).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([String: [String: String]].self, from: data)
    }

    private static func saveToDisk(_ key: String, _ table: [String: [String: String]]) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(table) {
            try? data.write(to: directory.appendingPathComponent("\(key).json"), options: .atomic)
        }
    }
}

/// The pages of the authorities whose method the app uses where it has no
/// official table. Each was read by hand Dec 2026. Iran, Jordan and Kuwait are
/// left out: their pages would not load or show no times.
struct AuthorityPage: Equatable, Sendable {
    let url: URL
    let name: String
    let site: String
    let pickCity: Bool

    var opensLine: String {
        W(pickCity ? "source.methodOpensCity" : "source.methodOpens", ["site": site])
    }

    static func forCountry(_ code: String?) -> AuthorityPage? {
        code.flatMap { pages[$0.uppercased()] }
    }

    private static let pages: [String: AuthorityPage] = [
        "SA": AuthorityPage(url: URL(string: "https://ummulqura.org.sa/en/prayer-times")!, name: "Umm al-Qura Calendar", site: "ummulqura.org.sa", pickCity: true),
        "AE": AuthorityPage(url: URL(string: "https://www.awqaf.gov.ae/prayer-times")!, name: "UAE Awqaf", site: "awqaf.gov.ae", pickCity: true),
        "QA": AuthorityPage(url: URL(string: "https://www.islam.gov.qa/")!, name: "Qatar Awqaf", site: "islam.gov.qa", pickCity: false),
        "EG": AuthorityPage(url: URL(string: "https://www.esa.gov.eg/praytimes.aspx")!, name: "Egyptian Survey Authority", site: "esa.gov.eg", pickCity: true),
        "TR": AuthorityPage(url: URL(string: "https://namazvakitleri.diyanet.gov.tr/en-US")!, name: "Diyanet", site: "namazvakitleri.diyanet.gov.tr", pickCity: true),
        "MA": AuthorityPage(url: URL(string: "https://www.habous.gov.ma/")!, name: "Moroccan Ministry of Habous", site: "habous.gov.ma", pickCity: true),
        "DZ": AuthorityPage(url: URL(string: "https://marw.gov.dz/%D9%85%D9%82%D8%A7%D9%84%D8%A7%D8%AA-%D9%88%D8%AF%D8%B1%D8%A7%D8%B3%D8%A7%D8%AA/%D9%85%D9%88%D8%A7%D9%82%D9%8A%D8%AA-%D8%A7%D9%84%D8%B5%D9%84%D8%A7%D8%A9")!, name: "Algerian Ministry of Religious Affairs", site: "marw.gov.dz", pickCity: true),
        "TN": AuthorityPage(url: URL(string: "https://www.affaires-religieuses.tn/")!, name: "Tunisian Ministry of Religious Affairs", site: "affaires-religieuses.tn", pickCity: true),
        "ZA": AuthorityPage(url: URL(string: "https://mjc.org.za/salaah-times/")!, name: "Muslim Judicial Council", site: "mjc.org.za", pickCity: false),
        "FR": AuthorityPage(url: URL(string: "https://www.grandemosqueedeparis.fr/horaire-des-prieres-paris")!, name: "Grande Mosquée de Paris", site: "grandemosqueedeparis.fr", pickCity: false),
        "BA": AuthorityPage(url: URL(string: "https://islamskazajednica.ba/vaktija")!, name: "Islamic Community of Bosnia", site: "islamskazajednica.ba", pickCity: true),
        "RU": AuthorityPage(url: URL(string: "https://dumrf.ru/")!, name: "DUM RF", site: "dumrf.ru", pickCity: false),
        "KZ": AuthorityPage(url: URL(string: "https://namaz.muftyat.kz/ru/")!, name: "QMDB", site: "namaz.muftyat.kz", pickCity: true),
        "AL": AuthorityPage(url: URL(string: "https://www.kmsh.al/al")!, name: "KMSH", site: "kmsh.al", pickCity: false),
        "KG": AuthorityPage(url: URL(string: "https://muftiyat.kg/ru/")!, name: "Muftiyat of Kyrgyzstan", site: "muftiyat.kg", pickCity: true),
    ]
}
