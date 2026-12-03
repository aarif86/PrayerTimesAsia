import XCTest
@testable import PrayerTimesAsia

/// My own angles: the method id carries the degrees. Same cases as web tests/customAngles.test.ts.
final class CustomAnglesTests: XCTestCase {
    func testRoundTrip() {
        XCTAssertEqual(CalculationMethod.customID(fajr: 12, isha: 17.5), "custom-12-17.5")
        let a = CalculationMethod.customAngles(id: "custom-12-17.5")
        XCTAssertEqual(a?.fajr, 12)
        XCTAssertEqual(a?.isha, 17.5)
        let m = CalculationMethod.with(id: "custom-15-14")
        XCTAssertEqual(m?.fajrAngle, 15)
        XCTAssertEqual(m?.ishaAngle, 14)
    }

    func testRefusesNonsense() {
        XCTAssertNil(CalculationMethod.customAngles(id: "custom-5-17"))
        XCTAssertNil(CalculationMethod.customAngles(id: "custom-18-99"))
        XCTAssertNil(CalculationMethod.customAngles(id: "custom-18.3-17"))
        XCTAssertNil(CalculationMethod.with(id: "custom-x-y"))
    }
}
