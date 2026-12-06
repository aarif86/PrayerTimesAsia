// The moon sighting card: a Live Activity that waits on the Lock Screen for the official announcement
// of Ramadan or Hari Raya, then turns into the greeting. The card is updated from the server by an
// Apple broadcast channel (iOS 18), so we keep no list of phones. See tools/moon_watch.py.
#if !targetEnvironment(macCatalyst)
import ActivityKit
import Foundation

struct MoonActivityAttributes: ActivityAttributes {
    /// These four keys are what tools/moon_send.py puts in the broadcast, so keep them the same.
    struct ContentState: Codable, Hashable {
        /// "waiting" until the authority announces, then "announced".
        var phase: String
        /// "ramadan" or "raya".
        var event: String
        /// MUIS, JAKIM, KEMENAG or KHEU (the keys in data/calendar.json).
        var authority: String
        /// yyyy-MM-dd of the first day, set once announced.
        var date: String?
    }

    /// The authority this card follows, as shown to the person.
    var authority: String
    var authorityName: String
    /// The app words language the card is written in (AppLang raw value).
    var lang: String
    /// The Hijri year of the event, so last year's announcement can never turn this card into the greeting.
    var hijriYear: Int
}
#endif
