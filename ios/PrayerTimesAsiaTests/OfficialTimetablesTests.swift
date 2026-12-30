import XCTest
@testable import PrayerTimesAsia

/// Parsers use the exact response shapes seen from e-solat.gov.my and
/// data.gov.sg in the validate workflow (tools/validate_official.py).
@MainActor
final class OfficialTimetablesTests: XCTestCase {
    func testParsesJakimWithMalayMonths() throws {
        let json = """
        {"prayerTime":[
          {"hijri":"1447-07-11","date":"01-Jan-2026","day":"Thursday","imsak":"05:56:00","fajr":"06:06:00",
           "syuruk":"07:18:00","dhuha":"07:43:00","dhuhr":"13:19:00","asr":"16:42:00","maghrib":"19:17:00","isha":"20:31:00"},
          {"hijri":"1447-09-12","date":"01-Mac-2026","day":"Sunday","imsak":"06:02:00","fajr":"06:12:00",
           "syuruk":"07:21:00","dhuha":"07:46:00","dhuhr":"13:25:00","asr":"16:35:00","maghrib":"19:26:00","isha":"20:35:00"}
        ],"status":"OK!","serverTime":"2026-10-21 12:00:00","periodType":"year","lang":"ms_my","zone":"WLY01","bearing":"292° 31′ 9″"}
        """
        let table = try OfficialTimetables.parseJAKIM(Data(json.utf8), year: 2026)
        XCTAssertEqual(table["2026-01-01"]?["fajr"], "06:06")
        XCTAssertEqual(table["2026-01-01"]?["sunrise"], "07:18")
        XCTAssertEqual(table["2026-03-01"]?["isha"], "20:35")
        XCTAssertEqual(OfficialTimetables.jakimDate("15-Ogos-2026"), "2026-08-15")
        XCTAssertEqual(OfficialTimetables.jakimDate("31-Dis-2026"), "2026-12-31")
    }

    func testParsesMuis() throws {
        let json = """
        {"success":true,"result":{"records":[
          {"_id":1,"Date":"2026-01-01","Day":"Thurs","Subuh":"05:44","Syuruk":"07:08","Zohor":"13:10",
           "Asar":"16:34","Maghrib":"19:11","Isyak":"20:25"}
        ]}}
        """
        let table = try OfficialTimetables.parseMUIS(Data(json.utf8))
        XCTAssertEqual(table["2026-01-01"], ["fajr": "05:44", "sunrise": "07:08", "dhuhr": "13:10",
                                            "asr": "16:34", "maghrib": "19:11", "isha": "20:25"])
    }

    func testNearestJakimZone() {
        XCTAssertEqual(OfficialTimetables.nearestJakimZone(to: Coordinates(latitude: 3.1478, longitude: 101.6953)), "WLY01") // KLCC area
        XCTAssertEqual(OfficialTimetables.nearestJakimZone(to: Coordinates(latitude: 1.4927, longitude: 103.7414)), "JHR02") // Johor Bahru
        XCTAssertEqual(OfficialTimetables.nearestJakimZone(to: Coordinates(latitude: 5.4141, longitude: 100.3288)), "PNG01") // George Town
        XCTAssertEqual(OfficialTimetables.nearestJakimZone(to: Coordinates(latitude: 1.5535, longitude: 110.3593)), "SWM12") // Kuching
        XCTAssertEqual(OfficialTimetables.nearestJakimZone(to: Coordinates(latitude: 5.9804, longitude: 116.0735)), "SBH07") // Kota Kinabalu
    }

    /// Selangor has nine district zones from 1 January 2027, and SGR01 to SGR03 are reused for three of them.
    func testSelangorZonesByYear() {
        func zone(_ lat: Double, _ lng: Double, _ year: Int, pin: String? = nil) -> OfficialTimetables.Source? {
            let p = Place(name: "T", countryCode: "MY", countryName: "Malaysia", timeZoneID: "Asia/Kuala_Lumpur",
                          coordinates: Coordinates(latitude: lat, longitude: lng))
            return OfficialTimetables.source(for: p, method: .jakim, zoneOverride: pin, year: year)
        }
        XCTAssertEqual(zone(3.0733, 101.5185, 2026), .jakim(zone: "SGR01")) // Shah Alam
        XCTAssertEqual(zone(3.0733, 101.5185, 2027), .jakim(zone: "SGR03"))
        XCTAssertEqual(zone(3.7667, 100.9833, 2026), .jakim(zone: "SGR02")) // Sabak
        XCTAssertEqual(zone(3.7667, 100.9833, 2027), .jakim(zone: "SGR06"))
        XCTAssertEqual(zone(3.139, 101.6869, 2027), .jakim(zone: "WLY01")) // Kuala Lumpur
        // An old pin keeps its meaning; a pick from the new list is that district.
        XCTAssertEqual(zone(3.7667, 100.9833, 2027, pin: "SGR02"), .jakim(zone: "SGR06"))
        XCTAssertEqual(zone(3.0733, 101.5185, 2027, pin: "SGR02-2027"), .jakim(zone: "SGR02"))
        XCTAssertEqual(OfficialTimetables.nearestJakimZone(to: Coordinates(latitude: 4.5975, longitude: 101.0901)), "PRK02") // Ipoh
    }

    /// Sarawak has twelve mufti zones from 1 January 2027 (our codes SWM01 to SWM12); e-Solat still lists the old nine.
    func testSarawakZonesByYear() {
        func zone(_ lat: Double, _ lng: Double, _ year: Int, pin: String? = nil) -> OfficialTimetables.Source? {
            let p = Place(name: "T", countryCode: "MY", countryName: "Malaysia", timeZoneID: "Asia/Kuala_Lumpur",
                          coordinates: Coordinates(latitude: lat, longitude: lng))
            return OfficialTimetables.source(for: p, method: .jakim, zoneOverride: pin, year: year)
        }
        XCTAssertEqual(zone(3.7339, 115.4789, 2026), .jakim(zone: "SWK02")) // Bario
        XCTAssertEqual(zone(3.7339, 115.4789, 2027), .jakim(zone: "SWM01"))
        XCTAssertEqual(zone(2.6833, 113.7667, 2026), .jakim(zone: "SWK03")) // Belaga
        XCTAssertEqual(zone(2.6833, 113.7667, 2027), .jakim(zone: "SWM04"))
        XCTAssertEqual(zone(4.3995, 113.9914, 2027), .jakim(zone: "SWM05")) // Miri
        XCTAssertEqual(zone(2.0167, 112.9333, 2027), .jakim(zone: "SWM07")) // Kapit
        XCTAssertEqual(zone(1.5535, 110.3593, 2027), .jakim(zone: "SWM12")) // Kuching
        XCTAssertEqual(zone(1.5535, 110.3593, 2026), .jakim(zone: "SWK08"))
        // An old pin keeps its meaning: the mufti zone of that zone nearest to you.
        XCTAssertEqual(zone(2.2873, 111.8305, 2027, pin: "SWK04"), .jakim(zone: "SWM08")) // Sibu, not Kapit
        XCTAssertEqual(zone(2.0167, 112.9333, 2027, pin: "SWK04"), .jakim(zone: "SWM07"))
        XCTAssertEqual(zone(4.93, 115.572, 2027, pin: "SWK09"), .jakim(zone: "SWM02")) // Kampung Patarikan
        XCTAssertEqual(zone(1.5535, 110.3593, 2027, pin: "SWM11"), .jakim(zone: "SWM11"))
        XCTAssertEqual(zone(1.5535, 110.3593, 2026, pin: "SWM11"), .jakim(zone: "SWK07"))
        let s = OfficialTimetables.Source.jakim(zone: "SWM05")
        XCTAssertEqual(s.authority, "Mufti Sarawak")
        XCTAssertEqual(s.label, "Jabatan Mufti Sarawak · Zon 5")
        XCTAssertEqual(OfficialTimetables.muftiFeed(zone: "SWM05").absoluteString, "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/my-swm05.json")
        XCTAssertNil(s.calendarFeed)
    }

    func testSourceOnlyForTheAuthoritysOwnMethod() {
        let kl = Place(name: "KL", countryCode: "MY", countryName: "Malaysia", timeZoneID: "Asia/Kuala_Lumpur",
                       coordinates: Coordinates(latitude: 3.1478, longitude: 101.6953))
        XCTAssertEqual(OfficialTimetables.source(for: kl, method: .jakim, zoneOverride: nil), .jakim(zone: "WLY01"))
        XCTAssertEqual(OfficialTimetables.source(for: kl, method: .jakim, zoneOverride: "SGR01", year: 2026), .jakim(zone: "SGR01"))
        XCTAssertNil(OfficialTimetables.source(for: kl, method: .mwl, zoneOverride: nil))
        let sg = Place(name: "SG", countryCode: "SG", countryName: "Singapore", timeZoneID: "Asia/Singapore",
                       coordinates: Coordinates(latitude: 1.35, longitude: 103.82))
        XCTAssertEqual(OfficialTimetables.source(for: sg, method: .muis, zoneOverride: nil), .muis)
    }

    func testChoosingAnAuthorityNearItsCountryUsesItsOwnTable() {
        // JAKIM chosen in Singapore: JAKIM's nearest zone table (Johor), not only its formula.
        let pasirRis = Place(name: "Pasir Ris", countryCode: "SG", countryName: "Singapore", timeZoneID: "Asia/Singapore",
                             coordinates: Coordinates(latitude: 1.3721, longitude: 103.9474))
        XCTAssertEqual(OfficialTimetables.source(for: pasirRis, method: .jakim, zoneOverride: nil), .jakim(zone: "JHR02"))
        XCTAssertEqual(OfficialTimetables.source(for: pasirRis, method: .jakim, zoneOverride: "JHR01"), .jakim(zone: "JHR01"))
        let jb = Place(name: "JB", countryCode: "MY", countryName: "Malaysia", timeZoneID: "Asia/Kuala_Lumpur",
                       coordinates: Coordinates(latitude: 1.4927, longitude: 103.7414))
        XCTAssertEqual(OfficialTimetables.source(for: jb, method: .muis, zoneOverride: nil), .muis)
        let london = Place(name: "London", countryCode: "GB", countryName: "United Kingdom", timeZoneID: "Europe/London",
                           coordinates: Coordinates(latitude: 51.5, longitude: -0.12))
        XCTAssertNil(OfficialTimetables.source(for: london, method: .jakim, zoneOverride: nil))
        XCTAssertNil(OfficialTimetables.source(for: london, method: .muis, zoneOverride: nil))
    }

    func testLondonUnifiedInLondonOnly() throws {
        func gb(_ lat: Double, _ lng: Double) -> Place {
            Place(name: "x", countryCode: "GB", countryName: "United Kingdom", timeZoneID: "Europe/London",
                  coordinates: Coordinates(latitude: lat, longitude: lng))
        }
        XCTAssertEqual(OfficialTimetables.source(for: gb(51.515, -0.072), method: .moonsighting, zoneOverride: nil), .london)
        XCTAssertNil(OfficialTimetables.source(for: gb(52.4862, -1.8904), method: .moonsighting, zoneOverride: nil)) // Birmingham
        XCTAssertNil(OfficialTimetables.source(for: gb(51.515, -0.072), method: .mwl, zoneOverride: nil))
        let json = #"{"source":"London Unified Prayer Timetable","times":{"2026-11-11":{"fajr":"05:43","sunrise":"07:13","dhuhr":"11:53","asr":"13:57","maghrib":"16:17","isha":"17:51"},"2026-11-12":{"fajr":"05:45"}}}"#
        let table = try OfficialTimetables.parseLondon(Data(json.utf8))
        XCTAssertEqual(table.count, 1)
        XCTAssertEqual(table["2026-11-11"]?["maghrib"], "16:17")
    }

    func testBruneiMinistryTimetableByZone() {
        func bn(_ lat: Double, _ lng: Double) -> Place {
            Place(name: "x", countryCode: "BN", countryName: "Brunei", timeZoneID: "Asia/Brunei",
                  coordinates: Coordinates(latitude: lat, longitude: lng))
        }
        let sea = CalculationMethod.with(id: "sea")!
        XCTAssertEqual(OfficialTimetables.source(for: bn(4.9031, 114.9398), method: sea, zoneOverride: nil), .brunei(zone: "BRN01"))
        XCTAssertEqual(OfficialTimetables.source(for: bn(4.8028, 114.6497), method: sea, zoneOverride: nil), .brunei(zone: "BRN02"))
        XCTAssertEqual(OfficialTimetables.source(for: bn(4.5836, 114.2312), method: sea, zoneOverride: nil), .brunei(zone: "BRN03"))
        XCTAssertNil(OfficialTimetables.source(for: bn(4.9031, 114.9398), method: .mwl, zoneOverride: nil))
    }

    func testFianzTimetableForTheNearestCity() {
        let method = AsiaRegions.profile(for: "NZ")!.method
        func nz(_ lat: Double, _ lng: Double) -> Place {
            Place(name: "x", countryCode: "NZ", countryName: "New Zealand", timeZoneID: "Pacific/Auckland",
                  coordinates: Coordinates(latitude: lat, longitude: lng))
        }
        XCTAssertEqual(OfficialTimetables.source(for: nz(-36.85, 174.76), method: method, zoneOverride: nil), .fianz(city: "Auckland"))
        XCTAssertEqual(OfficialTimetables.source(for: nz(-40.36, 175.61), method: method, zoneOverride: nil), .fianz(city: "Palmerston North"))
        XCTAssertNil(OfficialTimetables.source(for: nz(-36.85, 174.76), method: .mwl, zoneOverride: nil))
        XCTAssertTrue(OfficialTimetables.fianzFeed(city: "Palmerston North").absoluteString.hasSuffix("/feeds/nz-palmerston-north.json"))
    }
}

@MainActor
final class NearbySearchTests: XCTestCase {
    func testKeepsPrayerSpacesAndDropsLookalikes() {
        for name in ["Al-Istighfar Mosque", "Musollah@Pasir Ris Mall", "Surau Raudhatul Jannah",
                     "Masjid Kampong Siglap", "Prayer Room", "Tokyo Camii", "Seoul Central Masjid",
                     "Masjid Jalan Kebun", "Masjid Jamek"] {
            XCTAssertTrue(NearbySearch.looksLikePrayerSpace(name), name)
        }
        for name in ["Darul Ghufran Mosque Stop", "Mosque Street", "Jalan Masjid", "Masjid Jamek LRT Station",
                     "Mosque Road Car Park", "Bugis Mosque Bus Stop", "Starbucks"] {
            XCTAssertFalse(NearbySearch.looksLikePrayerSpace(name), name)
        }
    }

    /// Johor Bahru: Apple Maps lists almost nothing here, OpenStreetMap does.
    func testReadsOpenStreetMapPlaces() {
        let json = """
        {"elements":[
          {"type":"node","id":1,"lat":1.4655,"lon":103.7578,"tags":{"amenity":"place_of_worship","religion":"muslim","name":"Masjid Sultan Abu Bakar","addr:street":"Jalan Skudai","addr:city":"Johor Bahru"}},
          {"type":"way","id":2,"center":{"lat":1.5030,"lon":103.7770},"tags":{"amenity":"place_of_worship","religion":"muslim","name":"Surau Al-Ikhlas"}},
          {"type":"node","id":3,"lat":1.5040,"lon":103.7780,"tags":{"amenity":"place_of_worship","religion":"muslim","place_of_worship":"musalla"}},
          {"type":"node","id":4,"lat":3.1390,"lon":101.6869,"tags":{"amenity":"place_of_worship","religion":"muslim","name":"Far Away Masjid"}}
        ]}
        """
        let here = Coordinates(latitude: 1.5022, longitude: 103.7766)
        let spaces = NearbySearch.parseOverpass(Data(json.utf8), center: here) ?? []
        XCTAssertEqual(spaces.map(\.name), ["Surau Al-Ikhlas", "Prayer room", "Masjid Sultan Abu Bakar"])
        XCTAssertEqual(spaces.map(\.isMusollah), [true, true, false])
        XCTAssertEqual(spaces.last?.address, "Jalan Skudai, Johor Bahru")
        XCTAssertNil(NearbySearch.parseOverpass(Data("not json".utf8), center: here))
    }

    func testOverpassQueryHasNoResultCap() {
        let q = NearbySearch.overpassQuery(around: Coordinates(latitude: 1.5022, longitude: 103.7766))
        XCTAssertTrue(q.contains("around:12000,1.5022,103.7766"), q)
        XCTAssertTrue(q.hasSuffix("out center tags;"), q)
    }

    /// Driving on the highway: a saved answer from a nearby search is reused,
    /// one from far away is not.
    func testSavedOpenStreetMapAnswerIsReusedNearby() {
        let pagoh = Coordinates(latitude: 2.1640, longitude: 102.7480)
        let data = Data(#"{"elements":[]}"#.utf8)
        OverpassCache.save(data, center: pagoh)
        let fewKmOn = Coordinates(latitude: 2.1900, longitude: 102.7300)
        XCTAssertEqual(OverpassCache.load(near: fewKmOn, within: NearbySearch.osmRefreshKm)?.data, data)
        let kualaLumpur = Coordinates(latitude: 3.1390, longitude: 101.6869)
        XCTAssertNil(OverpassCache.load(near: kualaLumpur, within: NearbySearch.osmRefreshKm))
    }

    /// The weekly ready-made list: which squares an area needs, and reading them.
    func testReadyMadeMasjidList() {
        // Kuala Lumpur sits inside one square; a point near 1° N 104° E touches four.
        XCTAssertEqual(MasjidList.tiles(around: Coordinates(latitude: 3.1390, longitude: 101.6869)), ["3_101"])
        XCTAssertEqual(Set(MasjidList.tiles(around: Coordinates(latitude: 1.0500, longitude: 103.9500))),
                       ["0_103", "0_104", "1_103", "1_104"])
        // Fiji, across the date line.
        XCTAssertEqual(Set(MasjidList.tiles(around: Coordinates(latitude: -16.5, longitude: 179.95))), ["-17_179", "-17_-180"])
        let json = #"{"tile":"3_101","updated":"2026-11-07","places":[["n1",3.14,101.69,"Masjid Negara","",0],["w2",3.15,101.7,"","Jalan Ampang",1]]}"#
        let places = MasjidList.parse(Data(json.utf8)) ?? []
        XCTAssertEqual(places.map(\.name), ["Masjid Negara", "Prayer room"])
        XCTAssertEqual(places.map(\.isMusollah), [false, true])
        XCTAssertEqual(places.last?.address, "Jalan Ampang")
        XCTAssertNil(MasjidList.parse(Data("oops".utf8)))
        let index = MasjidList.parseIndex(Data(#"{"updated":"2026-11-07","countries":{"MY":{"places":2}},"tiles":["3_101"]}"#.utf8))
        XCTAssertEqual(index?.tiles, ["3_101"])
        XCTAssertEqual(index?.countries, ["MY"])
    }
}

@MainActor
final class KemenagTests: XCTestCase {
    private let cities: [(id: String, name: String)] = [
        ("1201", "KAB. BANDUNG"), ("1202", "KAB. BANDUNG BARAT"), ("1219", "KOTA BANDUNG"),
        ("1204", "KAB. BOGOR"), ("1222", "KOTA BOGOR"), ("1301", "KOTA JAKARTA"),
        ("1638", "KOTA SURABAYA"), ("2622", "KOTA MAKASSAR"),
    ]

    func testMatchesApplePlaceNames() {
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["Kota Bandung"], in: cities), "1219")
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["Bandung City"], in: cities), "1219")
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["Kabupaten Bandung Barat"], in: cities), "1202")
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["Bogor Regency"], in: cities), "1204")
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["Bogor"], in: cities), "1222") // city preferred when unsaid
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["Jakarta Selatan"], in: cities), "1301")
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["South Jakarta"], in: cities), "1301")
        XCTAssertEqual(OfficialTimetables.matchKemenagCity(["Nowhere", "Surabaya"], in: cities), "1638")
        XCTAssertNil(OfficialTimetables.matchKemenagCity(["Tokyo"], in: cities))
    }

    func testParsesKemenag() throws {
        let json = """
        {"status":true,"data":{"id":1301,"lokasi":"KOTA JAKARTA","daerah":"DKI JAKARTA","jadwal":[
          {"tanggal":"Kamis, 01/10/2026","imsak":"04:13","subuh":"04:23","terbit":"05:35","dhuha":"06:02",
           "dzuhur":"11:46","ashar":"14:51","maghrib":"17:50","isya":"18:59","date":"2026-10-01"}]}}
        """
        let table = try OfficialTimetables.parseKemenag(Data(json.utf8))
        XCTAssertEqual(table["2026-10-01"], ["fajr": "04:23", "sunrise": "05:35", "dhuhr": "11:46",
                                            "asr": "14:51", "maghrib": "17:50", "isha": "18:59"])
    }
}
