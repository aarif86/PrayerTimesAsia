import XCTest

/// Taps each choice (Notification, Alarm, Azan, Off) in the Asar sheet of Alerts and alarms
/// and checks the screen stays open and the choice shows.
final class AlertChoiceTests: XCTestCase {
    func testChangingTheTypeKeepsAlertsOpen() {
        let app = XCUIApplication()
        app.launchArguments = ["-still", "-demo", "-centre", "-tab", "wakeup", "-wake", "-alerts-sheet"]
        app.launch()
        let title = app.navigationBars["Alerts and alarms"]
        XCTAssertTrue(title.waitForExistence(timeout: 15), "Alerts and alarms did not open")
        sleep(2)
        for word in ["Notification", "Alarm", "Azan", "Off", "Alarm"] {
            let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", word)).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), "No \(word) button in the sheet")
            button.tap()
            sleep(2)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "after-\(word)"; shot.lifetime = .keepAlways
            add(shot)
            XCTAssertTrue(title.exists, "Alerts and alarms closed after tapping \(word)")
            XCTAssertTrue(app.staticTexts["Asar"].exists, "Asar sheet gone after tapping \(word)")
            print("ALERTCHOICE \(word): selected=\(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", word)).firstMatch.isSelected)")
        }
    }
}
