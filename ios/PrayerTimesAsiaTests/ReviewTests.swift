import XCTest
@testable import PrayerTimesAsia

final class ReviewTests: XCTestCase {
    func testAppStoreButtonOnlyOnceLive() {
        XCTAssertEqual(Reviews.links(appStoreID: "").map(\.id), ["google"])
        XCTAssertEqual(Reviews.links(appStoreID: "123").map(\.id), ["appstore", "google"])
        XCTAssertEqual(Reviews.links(appStoreID: "123").first?.url.absoluteString, "https://apps.apple.com/app/id123?action=write-review")
        XCTAssertEqual(Reviews.googleReview.absoluteString, "https://g.page/r/CSq5hZxhRs1BEBM/review")
    }

    func testNoteEmail() {
        let kind = NoteView.email(kind: .kind, text: " Thank you ", details: "Version 1, iPhone", mayShare: true)
        XCTAssertEqual(kind.subject, "A kind word | Prayer Times Asia")
        XCTAssertEqual(kind.body, "Thank you\n\nYou may share these words on the website, without my name.\n\nVersion 1, iPhone\n")
        let idea = NoteView.email(kind: .idea, text: "", details: nil, mayShare: true)
        XCTAssertEqual(idea.body, "(no words)\n")
    }
}

final class DeviceDetailsTests: XCTestCase {
    private func input(city: String? = nil, problem: String? = nil) -> DeviceDetails.Input {
        .init(product: "iPhone app", version: "1.2.0", system: "iOS 18.1", language: "en-SG", screen: "390 by 844",
              alerts: "Yes", look: "centre", theme: "system", largeText: false, countryCode: "sg", city: city, lastProblem: problem,
              more: [DetailLine(key: "device_tracker", label: "Prayer tracker", value: "No")])
    }

    func testSameKeysAsTheWebApp() {
        let keys = DeviceDetails.lines(input(city: "Singapore", problem: "App closed unexpectedly on 3 Dec")).map(\.key)
        XCTAssertEqual(keys, ["device_product", "device_version", "device_system", "device_language", "device_look", "device_text_size",
                              "device_screen", "device_alerts", "device_country", "device_city", "device_tracker", "device_last_problem"])
    }

    func testCityAndProblemOnlyWhenGiven() {
        let keys = DeviceDetails.lines(input()).map(\.key)
        XCTAssertFalse(keys.contains("device_city"))
        XCTAssertFalse(keys.contains("device_last_problem"))
        XCTAssertEqual(DeviceDetails.lines(input()).first { $0.key == "device_country" }?.value, "SG")
    }

    func testTextAndLinkCarryTheLines() throws {
        let lines = DeviceDetails.lines(input())
        XCTAssertTrue(DeviceDetails.text(lines).hasPrefix("Device details\nProduct: iPhone app\nVersion: 1.2.0"))
        let url = try XCTUnwrap(Reviews.noteURL(about: "Something is not working", note: "Hi & bye\n", fields: ["device_product": "iPhone app", "note_reply_wanted": "No"]))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "device_product" }?.value, "iPhone app")
        XCTAssertEqual(items.first { $0.name == "note_to_the_makers" }?.value, "Hi & bye")
    }

    func testReplyLineInTheNote() {
        XCTAssertTrue(NoteView.email(kind: .broke, text: "x", details: nil, mayShare: false, reply: true).body.contains("Please reply to me."))
        XCTAssertTrue(NoteView.email(kind: .broke, text: "x", details: nil, mayShare: false, reply: false).body.contains("No reply needed."))
    }

    func testLastProblemStaysShort() {
        let d = UserDefaults(suiteName: "test.lastProblem")!
        d.removePersistentDomain(forName: "test.lastProblem")
        XCTAssertNil(DeviceDetails.lastProblem(defaults: d))
        DeviceDetails.rememberProblem(String(repeating: "a", count: 400), defaults: d)
        XCTAssertEqual(DeviceDetails.lastProblem(defaults: d)?.count, 160)
    }
}
