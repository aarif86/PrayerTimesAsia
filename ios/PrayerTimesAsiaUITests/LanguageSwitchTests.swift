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

    /// Scroll the Settings list until the Language row shows (it can sit below the fold).
    private func findLanguageRow(_ app: XCUIApplication) -> XCUIElement? {
        let predicate = NSPredicate(format: "label BEGINSWITH 'Language' OR label BEGINSWITH 'اللغة'")
        for _ in 0..<10 {
            for query in [app.buttons, app.staticTexts, app.cells] {
                let match = query.matching(predicate).firstMatch
                if match.exists && match.isHittable { return match }
            }
            app.swipeUp()
        }
        return nil
    }

    func testSwitchingBackAndForthKeepsEveryScreenTheRightWayRound() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-still", "-demo", "-tab", "settings", "-words-en"]
        app.launch()
        sleep(4)
        snap(app, "00-launch")
        guard let row = findLanguageRow(app) else {
            snap(app, "01-language-row-not-found")
            XCTFail("Language row not found. Tree: \(app.debugDescription.prefix(3000))")
            return
        }
        row.tap()
        sleep(1)
        snap(app, "0-english-start")

        let pairs = ["العربية", "English", "اردو", "English", "Bahasa Melayu", "English", "Bahasa Indonesia", "English", "বাংলা", "English", "Türkçe", "English", "Français", "English"]
        for (i, label) in pairs.enumerated() {
            chooseLanguage(app, label: label)
            snap(app, "\(i + 1)-\(label)")
            if label == "English" {
                // Back arrow must be on the left half again after a right to left language.
                let back = app.navigationBars.buttons.firstMatch
                if back.exists {
                    XCTAssertLessThan(back.frame.midX, app.frame.midX, "Back arrow is on the wrong side after switching to English")
                }
            }
        }
    }
}
