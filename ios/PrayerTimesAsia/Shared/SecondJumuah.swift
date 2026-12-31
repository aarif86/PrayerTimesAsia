import Foundation

/// Singapore Fridays: the person says which Jumaat they are going to. Picking the second one makes the
/// countdown (app and widgets) run to it, usually 2 PM, instead of the first. Kept in the App Group so the
/// widgets see it too. It only holds for that day; after the time passes it does nothing.
enum SecondJumuah {
    private static let atKey = "jumuah.second.at"
    private static let dayKey = "jumuah.second.day"
    private static let askedKey = "jumuah.asked.day"
    private static var defaults: UserDefaults? { UserDefaults(suiteName: "group.com.prayertimesasia.app") }

    /// The second Jumaat's start while it is still ahead (and chosen today), else nil.
    static func at(now: Date = .now) -> Date? {
        guard let t = chosen, t > now, t.timeIntervalSince(now) < 86_400 else { return nil }
        return t
    }

    /// The second Jumaat last chosen, also once it has begun.
    static var chosen: Date? {
        guard let t = defaults?.double(forKey: atKey), t > 0 else { return nil }
        return Date(timeIntervalSince1970: t)
    }

    /// The day ("2026-12-04") the second Jumaat was chosen for, to skip the 30 minute reminder for the first.
    static var secondDay: String? { defaults?.string(forKey: dayKey) }

    /// Nil when the first Jumaat is chosen.
    static func set(second: Date?, day: String) {
        if let second {
            defaults?.set(second.timeIntervalSince1970, forKey: atKey)
            defaults?.set(day, forKey: dayKey)
        } else {
            defaults?.removeObject(forKey: atKey)
            defaults?.removeObject(forKey: dayKey)
        }
    }

    /// "I pray Zohor on Fridays" (women who do not pray Jumaat, and anyone else): no Jumaat pop-up, reminders or
    /// countdown. `zohorDay` is the same for one Friday only (the pop-up's third button).
    static var zohorAlways: Bool {
        get { defaults?.bool(forKey: "jumuah.zohorAlways") ?? false }
        set { defaults?.set(newValue, forKey: "jumuah.zohorAlways") }
    }
    static var zohorDay: String? {
        get { defaults?.string(forKey: "jumuah.zohor.day") }
        set { defaults?.set(newValue, forKey: "jumuah.zohor.day") }
    }

    static var askedDay: String? {
        get { defaults?.string(forKey: askedKey) }
        set { defaults?.set(newValue, forKey: askedKey) }
    }

    /// The next prayer, but the second Jumaat when it was chosen and it is still ahead:
    /// from the first Zohor time until 2 PM the countdown stays on Jumaat.
    static func apply(_ next: (prayer: Prayer, time: Date), dhuhr: Date?, now: Date) -> (prayer: Prayer, time: Date) {
        guard let second = at(now: now), let dhuhr, next.time >= dhuhr else { return next }
        return (.dhuhr, second)
    }
}
