import XCTest
@testable import PrayerTimesAsia

/// The voice slots are the same list, in the same order, on every app.
final class AzanVoicesTests: XCTestCase {
    func testMatchesTheSharedList() throws {
        struct File: Decodable { struct V: Decodable { let id: String }; let voices: [V]; let `default`: String }
        let url = ExpectedTimes.directory.appendingPathComponent("azan-voices.json")
        let shared = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        XCTAssertEqual(Azan.allVoices, shared.voices.map(\.id))
        XCTAssertEqual(Azan.defaultVoice, shared.default)
    }
}
