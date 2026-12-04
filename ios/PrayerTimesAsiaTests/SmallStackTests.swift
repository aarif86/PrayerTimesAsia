import SwiftUI
import XCTest
@testable import PrayerTimesAsia

/// Catches the "Prayer page crashes on a real iPhone" bug before TestFlight.
///
/// A real iPhone gives the main thread about 1 MB of stack. The Simulator gives it 8 MB, so a
/// SwiftUI screen whose type is nested too deeply opens fine in every normal test and then
/// crashes on a phone (TestFlight builds 30 and 78, EXC_BAD_ACCESS inside
/// swift_getTypeByMangledName). Here the screen's type is looked up on a thread with exactly
/// 1 MB of stack, so the same overflow shows up in CI.
///
/// CI runs this test first, on its own, in a fresh process (see ci.yml). Swift remembers a type
/// once it has been built, so a test that draws the screen earlier on the big main stack would
/// hide the problem. If this test ever crashes, wrap the biggest rows of that screen in
/// AnyView (see TodayView.page).
final class SmallStackTests: XCTestCase {
    /// The size of a real iPhone's main thread stack.
    private static let phoneStack = 1 << 20

    /// Looks the type of `V.Body` up on a thread with a 1 MB stack. A stack overflow kills the
    /// test process, which is what makes CI fail.
    private func resolveOnPhoneSizedStack<V: View>(_ view: V.Type, file: StaticString = #filePath, line: UInt = #line) {
        let done = XCTestExpectation(description: "\(view) type resolved on 1 MB stack")
        var name = ""
        let thread = Thread {
            name = String(reflecting: V.Body.self)
            done.fulfill()
        }
        thread.stackSize = Self.phoneStack
        thread.start()
        wait(for: [done], timeout: 60)
        XCTAssertFalse(name.isEmpty, "\(view) gave no type", file: file, line: line)
    }

    func testPrayerPageOnPhoneSizedStack() { resolveOnPhoneSizedStack(TodayView.self) }
    func testQiblaOnPhoneSizedStack() { resolveOnPhoneSizedStack(QiblaView.self) }
    func testFalakOnPhoneSizedStack() { resolveOnPhoneSizedStack(FalakView.self) }
    func testMasjidOnPhoneSizedStack() { resolveOnPhoneSizedStack(NearbyView.self) }
    func testSettingsOnPhoneSizedStack() { resolveOnPhoneSizedStack(SettingsView.self) }
    func testTrackerOnPhoneSizedStack() { resolveOnPhoneSizedStack(TrackerView.self) }
    func testRamadanOnPhoneSizedStack() { resolveOnPhoneSizedStack(RamadanView.self) }
    func testWholeAppOnPhoneSizedStack() { resolveOnPhoneSizedStack(RootView.self) }
}
