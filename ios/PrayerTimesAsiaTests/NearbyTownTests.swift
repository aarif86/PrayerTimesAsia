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
        // Just over the Causeway, Woodlands is about as near, but it is another country.
        XCTAssertEqual(NearbyCities.townName(for: here(1.462, 103.765, "MY")), "Johor Bahru")
    }

    func testNoTownWhenNoneIsNearOrTheCountryIsUnknown() {
        XCTAssertNil(NearbyCities.townName(for: here(0, 80, "MY")))
        XCTAssertNil(NearbyCities.townName(for: here(1.49, 103.67, nil)))
    }
}
