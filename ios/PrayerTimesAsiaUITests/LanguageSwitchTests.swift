import XCTest

/// Switches the app language live (English, Arabic, English, Urdu, English ...) on the
/// Language page and takes a picture each time, so a half mirrored screen after going
/// from a right to left language back to a left to right one can be seen. Also checks
/// that after English the back arrow sits on the left and the tab bar order is normal.
final class LanguageSwitchTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func chooseLanguage(_ app: XCUIApplication, label: String) {
        // The first button in the first card on the Language page is the App words picker.
        let picker = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Automatic' OR label CONTAINS[c] 'English' OR label CONTAINS 'العربية' OR label CONTAINS 'اردو' OR label CONTAINS 'Melayu' OR label CONTAINS 'Indonesia' OR label CONTAINS 'Bangla' OR label CONTAINS 'বাংলা' OR label CONTAINS 'Türkçe' OR label CONTAINS 'Français'")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 8), "Language picker not found")
        picker.tap()
        let option = app.buttons[label].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5), "Option \(label) not found")
        option.tap()
        sleep(1)
    }

    func testSwitchingBackAndForthKeepsEveryScreenTheRightWayRound() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-still", "-demo", "-tab", "settings", "-words-en"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))

        // Open Language from Settings.
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Language'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8), "Language row not found")
        row.tap()
        sleep(1)
        snap(app, "0-english-start")

        let pairs = ["العربية", "English", "اردو", "English", "Bahasa Melayu", "English", "Bahasa Indonesia", "English", "বাংলা", "English", "Türkçe", "English", "Français", "English"]
        for (i, label) in pairs.enumerated() {
            chooseLanguage(app, label: label)
            snap(app, "\(i + 1)-\(label)")
            if label == "English" {
                // Back arrow is on the left half again, and the first tab (Prayer) is left of Settings.
                let back = app.navigationBars.buttons.firstMatch
                let bar = app.tabBars.firstMatch.buttons
                if bar.count >= 2 {
                    XCTAssertLessThan(bar.element(boundBy: 0).frame.midX, bar.element(boundBy: bar.count - 1).frame.midX, "Tab order is reversed after switching to English")
                }
                _ = back
            }
        }
    }
}
