import SwiftUI

/// Apple TV, first small slice (mockup A): a big countdown to the next prayer and today's six times.
/// Times are worked out on the TV itself with the shared engine. No network, no trackers, no ads.
/// Pairing from the phone comes later; for now the place is a simple default (Singapore, MUIS).
@main
struct PrayerTimesAsiaTVApp: App {
    var body: some Scene {
        WindowGroup {
            TVRoot()
        }
    }
}
