import XCTest
@testable import PrayerTimesAsia

final class TVSendTests: XCTestCase {
    func testTidyAndValid() {
        XCTAssertEqual(TVSend.tidy(" k7m-3qx9 "), "K7M3QX")
        XCTAssertTrue(TVSend.isValid("K7M3QX"))
        XCTAssertFalse(TVSend.isValid("K7M3Q0"))   // no zero
        XCTAssertFalse(TVSend.isValid("K7M3Q"))
    }

    func testPayloadIsWhatTheTVReads() throws {
        let place = Place(name: "Singapore", region: nil, countryCode: "SG", countryName: "Singapore",
                          timeZoneID: "Asia/Singapore", coordinates: Coordinates(latitude: 1.35, longitude: 103.82))
        var b64 = TVSend.payload(for: place, hijriAdjustment: -1).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        b64 += String(repeating: "=", count: (4 - b64.count % 4) % 4)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(Data(base64Encoded: b64))) as? [String: Any])
        XCTAssertEqual(json["v"] as? Int, 1)
        XCTAssertEqual(json["hj"] as? Int, -1)
        let p = try XCTUnwrap(json["place"] as? [String: Any])
        XCTAssertEqual(p["tz"] as? String, "Asia/Singapore")
        XCTAssertEqual(p["cc"] as? String, "SG")
        XCTAssertEqual(p["lat"] as? Double, 1.35)
        XCTAssertNil(p["id"])
    }
}
