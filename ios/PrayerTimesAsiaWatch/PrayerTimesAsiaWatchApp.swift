import SwiftUI

@main
struct PrayerTimesAsiaWatchApp: App {
    @StateObject private var store = WatchStore()

    var body: some Scene {
        WindowGroup {
            WatchRoot()
                .environmentObject(store)
        }
    }
}
