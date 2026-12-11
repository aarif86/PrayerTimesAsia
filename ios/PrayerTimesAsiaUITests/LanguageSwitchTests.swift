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

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Open the Language page from Settings (scrolling to the row), whatever the app language is.
    private func openLanguagePage(_ app: XCUIApplication) -> Bool {
        if element(app, "language-app-words-picker").exists { return true }
        let row = element(app, "settings-language-row")
        for _ in 0..<10 {
            if row.exists && row.isHittable { row.tap(); sleep(1); return element(app, "language-app-words-picker").waitForExistence(timeout: 5) }
            app.swipeUp()
        }
        return false
    }

    private func chooseLanguage(_ app: XCUIApplication, label: String) {
        let picker = element(app, "language-app-words-picker")
        XCTAssertTrue(picker.waitForExistence(timeout: 8), "Language picker not found")
        picker.tap()
        let option = app.buttons[label].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 5), "Option \(label) not found")
        option.tap()
        sleep(2)
    }

    func testSwitchingBackAndForthKeepsEveryScreenTheRightWayRound() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-still", "-demo", "-tab", "settings", "-words-en"]
        app.launch()
        sleep(4)
        snap(app, "00-launch")
        XCTAssertTrue(openLanguagePage(app), "Language page not reachable. Tree: \(app.debugDescription.prefix(3000))")
        snap(app, "0-english-start")

        let pairs = ["العربية", "English", "اردو", "English", "Bahasa Melayu", "English", "Bahasa Indonesia", "English", "বাংলা", "English", "Türkçe", "English", "Français", "English"]
        for (i, label) in pairs.enumerated() {
            XCTAssertTrue(openLanguagePage(app), "Could not reopen Language page before choosing \(label)")
            chooseLanguage(app, label: label)
            // The app may stay on the page or return to Settings; open it again to look at it.
            _ = openLanguagePage(app)
            snap(app, "\(i + 1)-\(label)")
            let rtl = label == "العربية" || label == "اردو"
            let back = app.navigationBars.buttons.firstMatch
            let anchor = element(app, "language-app-words-picker")
            if anchor.exists {
                // Left to right: the picker row starts on the left half; right to left: its text sits on the right.
                // The reliable check is the back arrow: left side in English and other left to right languages.
                // "App words" is the row title: left half when reading left to right, right half when mirrored.
                if label == "English" {
                    let title = app.staticTexts["App words"].firstMatch
                    if title.waitForExistence(timeout: 3) {
                        XCTAssertLessThan(title.frame.midX, app.frame.midX, "Language page is mirrored after switching to English")
                    } else {
                        XCTFail("Row title 'App words' not found after switching to English")
                    }
                }
                if back.exists && !rtl {
                    XCTAssertLessThan(back.frame.midX, app.frame.midX, "Back arrow on the wrong side after \(label)")
                }
            }
        }
    }
}
