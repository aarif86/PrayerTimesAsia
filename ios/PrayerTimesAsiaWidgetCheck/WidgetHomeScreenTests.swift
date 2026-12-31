import XCTest

/// Puts the widgets on the simulator's Home Screen and takes pictures of them as they load. Pictures go to
/// /tmp/widget-shots on the Mac. Run by ios/ci/widget_check.sh.
final class WidgetHomeScreenTests: XCTestCase {
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var step = 0
    private var folder: String { "/tmp/widget-shots" }

    private func snap(_ name: String) {
        step += 1
        let file = String(format: "%@/%02d-%@.png", folder, step, name)
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: file))
    }

    private func give(up reason: String) {
        snap("stuck")
        try? home.debugDescription.write(toFile: "\(folder)/tree-\(step).txt", atomically: true, encoding: .utf8)
        XCTFail(reason)
    }

    private func button(_ text: String) -> XCUIElement {
        home.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    private func add(_ widget: String) -> Bool {
        // Empty places on the Home Screen, tried in turn.
        for (page, y) in [(0, 0.72), (0, 0.6), (1, 0.72), (1, 0.6), (0, 0.5)] where !button("Edit").exists {
            XCUIDevice.shared.press(.home)
            sleep(1)
            if page == 1 { XCUIDevice.shared.press(.home); sleep(1) }
            home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)).press(forDuration: 2.5)
            sleep(1)
        }
        guard button("Edit").waitForExistence(timeout: 4) else { give(up: "No Edit button"); return false }
        button("Edit").tap()
        guard button("Add Widget").waitForExistence(timeout: 8) else { give(up: "No Add Widget"); return false }
        button("Add Widget").tap()
        let search = home.searchFields.firstMatch
        guard search.waitForExistence(timeout: 15) else { give(up: "No search field"); return false }
        search.tap()
        search.typeText("Prayer Times")
        sleep(3)
        snap("search")
        let hits = home.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH[c] 'Prayer Times Asia'"))
        guard let hit = hits.allElementsBoundByIndex.last(where: { $0.isHittable }) else { give(up: "App not in gallery"); return false }
        hit.tap()
        sleep(3)
        for _ in 0..<16 {
            let title = home.staticTexts[widget].firstMatch
            if title.exists, title.isHittable, title.frame.midX > 60, title.frame.midX < home.frame.width - 60 { break }
            home.swipeLeft()
            usleep(700_000)
        }
        sleep(2)
        snap("gallery-\(widget)")
        guard button("Add Widget").waitForExistence(timeout: 5) else { give(up: "No Add Widget in gallery"); return false }
        button("Add Widget").tap()
        sleep(1)
        snap("added-\(widget)")
        return true
    }

    func testWidgetsLoad() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.prayertimesasia.app")
        app.launchArguments = ["-still", "-demo", "-words-en"]
        app.launch()
        sleep(6)
        snap("app")
        XCUIDevice.shared.press(.home)
        sleep(2)
        snap("home")
        guard add("Day strip") else { return }
        for wait in [4, 10, 20, 30] { sleep(UInt32(wait)); snap("strip-after-\(wait)s-more") }
        guard add("Day bar") else { return }
        sleep(10)
        if button("Done").exists { button("Done").tap() }
        sleep(10)
        snap("both")
    }
}
