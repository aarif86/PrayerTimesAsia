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

    func testPlaceThatIsNotLiveIsNeverTheHaram() {
        XCTAssertEqual(Geo.qiblaZone(km: 0, accuracyMetres: Geo.notLiveMetres), .unsure)
        XCTAssertEqual(Geo.qiblaZone(km: 1.9, accuracyMetres: Geo.notLiveMetres), .unsure)
        XCTAssertEqual(Geo.qiblaZone(km: 2.1, accuracyMetres: Geo.notLiveMetres), .near)
        XCTAssertEqual(Geo.qiblaZone(km: 8.1, accuracyMetres: Geo.notLiveMetres), .far)
    }

    func testRoughFixGivesNoArrow() {
        XCTAssertEqual(Geo.qiblaZone(km: 0.1, accuracyMetres: 65), .haram)
        XCTAssertEqual(Geo.qiblaZone(km: 0.1, accuracyMetres: 1500), .unsure)
        XCTAssertEqual(Geo.qiblaZone(km: 1, accuracyMetres: 300), .near)
        XCTAssertEqual(Geo.qiblaZone(km: 1, accuracyMetres: 1000), .unsure)
        XCTAssertEqual(Geo.qiblaZone(km: 3, accuracyMetres: 5000), .unsure)
    }

    func testBetterFix() {
        XCTAssertFalse(Geo.betterFix(oldAgeSeconds: 10, oldAccuracy: 10, newAccuracy: 1500, movedMetres: 600))
        XCTAssertTrue(Geo.betterFix(oldAgeSeconds: 10, oldAccuracy: 1500, newAccuracy: 10, movedMetres: 600))
        XCTAssertTrue(Geo.betterFix(oldAgeSeconds: 10, oldAccuracy: 10, newAccuracy: 45, movedMetres: 5))
        XCTAssertTrue(Geo.betterFix(oldAgeSeconds: 10, oldAccuracy: 10, newAccuracy: 1500, movedMetres: 1600))
        XCTAssertTrue(Geo.betterFix(oldAgeSeconds: 121, oldAccuracy: 10, newAccuracy: 1500, movedMetres: 600))
    }

    func testMetresNeverZero() {
        XCTAssertEqual(Geo.nearMetres(km: 0), 10)
        XCTAssertEqual(Geo.nearMetres(km: 0.123), 120)
        XCTAssertEqual(Geo.nearMetres(km: 0.8), 800)
    }
}
