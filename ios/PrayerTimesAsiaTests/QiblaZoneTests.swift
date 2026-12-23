import XCTest
@testable import PrayerTimesAsia

/// Qibla near the Haram: no arrow inside 400 m, an arrow with a note to 2 km, normal beyond.
final class QiblaZoneTests: XCTestCase {
    func testZones() {
        XCTAssertEqual(Geo.qiblaZone(km: 0), .haram)
        XCTAssertEqual(Geo.qiblaZone(km: 0.399), .haram)
        XCTAssertEqual(Geo.qiblaZone(km: 0.4), .near)
        XCTAssertEqual(Geo.qiblaZone(km: 1.99), .near)
        XCTAssertEqual(Geo.qiblaZone(km: 2), .far)
    }

    func testPickedPlaceIsNeverTheHaram() {
        XCTAssertEqual(Geo.qiblaZone(km: 0, picked: true), .picked)
        XCTAssertEqual(Geo.qiblaZone(km: 1.9, picked: true), .picked)
        XCTAssertEqual(Geo.qiblaZone(km: 2, picked: true), .far)
    }

    func testRoughFixIsNotInsideTheHaram() {
        XCTAssertEqual(Geo.qiblaZone(km: 0.1, accuracyMetres: 65), .haram)
        XCTAssertEqual(Geo.qiblaZone(km: 0.1, accuracyMetres: 1500), .near)
    }

    func testMetresNeverZero() {
        XCTAssertEqual(Geo.nearMetres(km: 0), 10)
        XCTAssertEqual(Geo.nearMetres(km: 0.123), 120)
        XCTAssertEqual(Geo.nearMetres(km: 0.8), 800)
    }
}
