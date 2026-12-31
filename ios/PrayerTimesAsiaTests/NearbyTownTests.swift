import XCTest
@testable import PrayerTimesAsia

/// The town a widget shows while the exact name is still missing. It said "Current location" after a border.
final class NearbyTownTests: XCTestCase {
    private func here(_ lat: Double, _ lng: Double, _ code: String?) -> Place {
        Place(name: "Current location", region: nil, countryCode: code, countryName: nil,
              timeZoneID: "Asia/Kuala_Lumpur", coordinates: Coordinates(latitude: lat, longitude: lng))
    }

    func testTheNearestTownInTheSameCountry() {
        XCTAssertEqual(NearbyCities.townName(for: here(1.49, 103.67, "MY")), "Johor Bahru")
    }

    func testNoTownFromTheWrongSideOfABorder() {
        // At the Causeway, Woodlands is about as near as Johor Bahru.
        XCTAssertNil(NearbyCities.townName(for: here(1.4636, 103.7649, "MY")))
        // In Skudai with the phone's clock still on Singapore.
        XCTAssertNil(NearbyCities.townName(for: here(1.534, 103.659, "SG")))
        XCTAssertNil(NearbyCities.townName(for: here(1.4636, 103.7649, "SG")))
    }

    func testNoTownWhenNoneIsNearOrTheCountryIsUnknown() {
        XCTAssertNil(NearbyCities.townName(for: here(0, 80, "MY")))
        XCTAssertNil(NearbyCities.townName(for: here(1.49, 103.67, nil)))
    }
}
