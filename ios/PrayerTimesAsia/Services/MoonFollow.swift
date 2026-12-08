import Foundation
#if !targetEnvironment(macCatalyst)
import ActivityKit

/// The moon sighting card. On the evening the moon is looked for, the Prayer screen offers
/// "Tell me when it is announced". Tapping it puts a card on the Lock Screen. When the person's own
/// authority announces Ramadan or Hari Raya, the server (tools/moon_watch.py) writes the date into
/// data/calendar.json and sends one Apple broadcast, so every following phone changes at once.
/// Apple's broadcast needs iOS 18. On iOS 17, or before the owner has switched broadcast on, the card
/// still waits and is turned into the greeting the next time the app opens (sync).
/// We keep nothing about the person: no token, no list.
@MainActor
enum MoonFollow {
    struct Invite: Equatable {
        let event: HijriEvent
        let authority: String
        let hijriYear: Int
        let firstDay: Date
        /// When the card stops waiting (the morning before the first day).
        var staleAt: Date { firstDay.addingTimeInterval(-18 * 3600) }
        var key: String { "moonFollow.\(event.rawValue).\(hijriYear)" }
    }

    static func authority(forCountry code: String) -> String? {
        switch code.uppercased() {
        case "SG": "MUIS"
        case "MY": "JAKIM"
        case "ID": "KEMENAG"
        case "BN": "KHEU"
        default: nil
        }
    }

    /// How the authority is written on the card (a name, not a translated word).
    static func displayName(_ authority: String) -> String {
        switch authority {
        case "KEMENAG": "Kemenag"
        case "KHEU": "Brunei Religious Affairs"
        default: authority
        }
    }

    private static func day(_ text: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: text)
    }

    /// The offer to show now, if any: from noon two days before the first day (the evening the moon is
    /// looked for) until 6 am the day before it. Every authority is compared with MUIS's day (expected or
    /// announced), so the window is the same for all.
    static func invite(_ dataset: CalendarDataset, country: String, now: Date = .now) -> Invite? {
        guard let authority = authority(forCountry: country) else { return nil }
        let cal = Calendar.current
        for event in [HijriEvent.ramadan, .syawal] {
            for ref in dataset.announcements where ref.event == event && ref.authority == "MUIS" {
                guard let first = day(ref.date),
                      let start = cal.date(byAdding: .hour, value: -36, to: first),   // noon, two days before
                      let end = cal.date(byAdding: .hour, value: -18, to: first),     // 6 am the day before
                      now >= start, now <= end else { continue }
                // this year's announcement only: an older year's entry must never count
                let announced = dataset.announcements.contains {
                    $0.event == event && $0.authority == authority && $0.hijriYear == ref.hijriYear && $0.status == .announced }
                if announced { continue }
                return Invite(event: event, authority: authority, hijriYear: ref.hijriYear, firstDay: first)
            }
        }
        return nil
    }

    static func isHandled(_ invite: Invite) -> Bool { UserDefaults.standard.bool(forKey: invite.key) }
    static func markHandled(_ invite: Invite) { UserDefaults.standard.set(true, forKey: invite.key) }

    static var isAvailable: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    private struct Channels: Decodable { var channels: [String: String] }

    /// Apple's channel for this authority, from config/moon-watch.json in the public repo (empty until
    /// the owner has switched broadcast on). Nothing about the person is sent.
    private static func channelID(_ authority: String) async -> String? {
        guard let url = URL(string: "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/main/config/moon-watch.json") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("PrayerTimesAsia/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        guard let result = try? await URLSession.shared.data(for: request),
              (result.1 as? HTTPURLResponse)?.statusCode == 200,
              let channels = try? JSONDecoder().decode(Channels.self, from: result.0),
              let id = channels.channels[authority], !id.isEmpty else { return nil }
        return id
    }

    /// Starts the waiting card. Returns false if Live Activities are off for this app.
    static func follow(_ invite: Invite, lang: AppLang) async -> Bool {
        guard isAvailable else { return false }
        for old in Activity<MoonActivityAttributes>.activities { await old.end(nil, dismissalPolicy: .immediate) }
        let attributes = MoonActivityAttributes(authority: invite.authority,
                                                authorityName: displayName(invite.authority), lang: lang.rawValue,
                                                hijriYear: invite.hijriYear)
        let state = MoonActivityAttributes.ContentState(
            phase: "waiting", event: invite.event == .ramadan ? "ramadan" : "raya", authority: invite.authority, date: nil)
        let content = ActivityContent(state: state, staleDate: invite.staleAt)
        if #available(iOS 18.0, *), let channel = await channelID(invite.authority) {
            if (try? Activity.request(attributes: attributes, content: content, pushType: .channel(channel))) != nil {
                markHandled(invite)
                return true
            }
        }
        if (try? Activity.request(attributes: attributes, content: content, pushType: nil)) != nil {
            markHandled(invite)
            return true
        }
        return false
    }

    /// If the app learns of the announcement before (or without) the broadcast, turn the waiting card
    /// into the greeting now.
    static func sync(_ dataset: CalendarDataset) {
        for activity in Activity<MoonActivityAttributes>.activities {
            let state = activity.content.state
            guard state.phase == "waiting" else { continue }
            let event: HijriEvent = state.event == "ramadan" ? .ramadan : .syawal
            guard let found = dataset.announcements.first(where: {
                $0.event == event && $0.authority == state.authority
                    && $0.hijriYear == activity.attributes.hijriYear && $0.status == .announced }) else { continue }
            var next = state
            next.phase = "announced"
            next.date = found.date
            let content = ActivityContent(state: next, staleDate: nil)
            Task { await activity.update(content) }
        }
    }
}
#endif
