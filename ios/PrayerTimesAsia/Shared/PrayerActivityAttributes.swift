// The Live Activity is iPhone and iPad only; a Mac has no Lock Screen countdown.
#if !targetEnvironment(macCatalyst)
import ActivityKit
import Foundation

/// Live Activity: the Lock Screen prayer card and the Dynamic Island. Started and
/// refreshed by the app (no push server), so it appears when the app runs inside the
/// card's hours (see LiveCardWindow).
struct PrayerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var prayerName: String
        var symbol: String
        /// When the card's prayer begins.
        var time: Date
        var timeText: String
        /// When that prayer ends. (The last three are optional so a card started by an older build still decodes.)
        var endsAt: Date?
        /// Today and tomorrow, with the look, words and place, as a WidgetSnapshot (about 1 KB;
        /// a Live Activity may carry 4 KB). The card draws itself from this with the widget faces.
        var snapshot: Data?
        var updated: Date?
        /// Masjidil Haram and Masjid Nabawi: the jamaah timeline card. Nil everywhere else.
        var haram: HaramCard? = nil

        /// What the countdown counts to: the prayer's start, then its end.
        var target: Date { Date.now >= time ? (endsAt ?? time) : time }
    }

    /// What the Haram Lock Screen card draws. Strings are already in the app language.
    struct HaramCard: Codable, Hashable {
        var title: String
        var tag: String
        var kicker: String?
        var label: String
        /// The countdown target. Nil once the usual time has passed.
        var countTo: Date?
        /// The line runs from `start` to `end` by itself (it needs no refresh to move).
        var start: Date
        var end: Date
        /// Which of the four parts the time is in when the card was last refreshed.
        var seg: Int
        var names: [String]
        var subs: [String]
    }

    var placeName: String
}
#endif
