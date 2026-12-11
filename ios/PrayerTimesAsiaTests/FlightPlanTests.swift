import XCTest
@testable import PrayerTimesAsia

final class FlightPlanTests: XCTestCase {
    private let singapore = Coordinates(latitude: 1.3521, longitude: 103.8198)
    private let london = Coordinates(latitude: 51.5074, longitude: -0.1278)

    func testMidpointIsBetweenTheCities() {
        let mid = FlightPlan.intermediate(singapore, london, fraction: 0.5)
        XCTAssertEqual(Geo.distanceKm(singapore, mid), Geo.distanceKm(mid, london), accuracy: 5)
    }

    func testEstimateOnlyWhileFlying() {
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(FlightPlan.estimate(from: singapore, to: london, departs: t, arrives: t.addingTimeInterval(3600), now: t.addingTimeInterval(-10)))
        XCTAssertNotNil(FlightPlan.estimate(from: singapore, to: london, departs: t, arrives: t.addingTimeInterval(3600), now: t.addingTimeInterval(1800)))
    }

    func testClockHourFacingTheQiblaIsTwelve() {
        let q = Geo.qiblaBearing(from: singapore)
        XCTAssertEqual(FlightPlan.clockHour(position: singapore, course: q), 12)
        XCTAssertEqual(FlightPlan.clockHour(position: singapore, course: q - 90), 3)
        XCTAssertEqual(FlightPlan.clockHour(position: singapore, course: q + 90), 9)
    }
}
