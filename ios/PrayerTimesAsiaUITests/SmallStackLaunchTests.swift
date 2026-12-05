import XCTest

/// Opens every main screen in the demo state and checks the app is still alive.
///
/// This only means something when the app is built with a 1 MB main thread stack, the size of a
/// real iPhone's (the Simulator's is 8 MB, which hid the crashes in TestFlight builds 30 and 78:
/// a SwiftUI screen whose type is nested too deeply overflows the stack while it is drawn).
/// CI builds it that way in its own step, see ci.yml and PTA_STACK_LDFLAGS in project.yml.
/// If this fails, wrap the biggest rows of that screen in AnyView (see TodayView.page).
final class SmallStackLaunchTests: XCTestCase {
    private struct Screen {
        let name: String
        let arguments: [String]
    }

    private let screens: [Screen] = [
        Screen(name: "Prayer, centre", arguments: ["-demo", "-tab", "today", "-centre"]),
        Screen(name: "Prayer, Big and Simple", arguments: ["-demo", "-tab", "today", "-simple"]),
        Screen(name: "Prayer, Calm Gold", arguments: ["-demo", "-tab", "today", "-gold"]),
        Screen(name: "Prayer, sun path", arguments: ["-demo", "-tab", "today", "-sunpath"]),
        Screen(name: "Prayer, bands", arguments: ["-demo", "-tab", "today", "-bands"]),
        Screen(name: "Prayer, travelling", arguments: ["-demo-travel", "-tab", "today"]),
        Screen(name: "Qibla", arguments: ["-demo", "-tab", "qibla"]),
        Screen(name: "Falak", arguments: ["-demo", "-tab", "falak"]),
        Screen(name: "Masjid", arguments: ["-demo", "-tab", "nearby"]),
        Screen(name: "Settings", arguments: ["-demo", "-tab", "settings"]),
    ]

    func testEveryMainScreenOpensWithoutCrashing() {
        var problems: [String] = []
        for screen in screens {
            let app = XCUIApplication()
            app.launchArguments = ["-still", "-stack-probe"] + screen.arguments
            app.launch()
            let opened = app.tabBars.firstMatch.waitForExistence(timeout: 30)
            sleep(2)
            // Make sure the app really got a phone-sized stack, or the check proves nothing.
            let probe = app.staticTexts["stack-probe"]
            let label = probe.waitForExistence(timeout: 10) ? probe.label : "missing"
            print("STACK-PROBE \(screen.name): \(label)")
            if label.replacingOccurrences(of: ",", with: "") != "stack-kb-1024" { problems.append("\(screen.name): stack is not 1 MB (\(label))") }
            if !opened || app.state != .runningForeground {
                problems.append("\(screen.name): the app crashed or never opened")
            }
            app.terminate()
        }
        XCTAssertTrue(problems.isEmpty, "Screens that failed on a 1 MB stack (a real iPhone's):\n" + problems.joined(separator: "\n"))
    }
}
