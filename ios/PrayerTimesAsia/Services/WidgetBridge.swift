#if !targetEnvironment(macCatalyst)
import ActivityKit
#endif
import Foundation
import WidgetKit

/// Keeps the widgets and the Live Activity in step with the app.
@MainActor
enum WidgetBridge {
    /// Writes the next 7 days for the widgets and asks WidgetKit to reload.
    static func publish(_ model: AppModel) {
        guard let snapshot = snapshot(model) else { return }
        snapshot.save()
        #if targetEnvironment(macCatalyst)
        MacMenuBar.update(snapshot)
        #endif
        WatchSync.shared.send(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
        LiveCountdown.refresh(model, snapshot: snapshot)
    }

    /// The widgets count the Hijri date from Umm al-Qura plus a number of days. The app counts it from
    /// the chosen authority's own calendar (JAKIM, MUIS, Kemenag), which can be a day apart. Work out
    /// the one number of days that makes the widget say what the app says today.
    static func effectiveHijriAdjustment(_ model: AppModel, place: Place) -> Int {
        let tz = TimeZone(identifier: place.timeZoneID) ?? .current
        let noon = model.noon(.now, plus: 0)
        let app = model.hijri(of: noon)
        for adj in [0, -1, 1, -2, 2] where Hijri.date(noon, timeZone: tz, adjustment: adj) == app { return adj }
        return model.prefs.hijriAdjustment
    }

    /// What the widgets show, built from the app's resolver.
    static func snapshot(_ model: AppModel) -> WidgetSnapshot? {
        guard let place = model.activePlace else { return nil }
        var days: [WidgetSnapshot.Day] = []
        var fasts: [WidgetSnapshot.Fast] = []
        for offset in 0..<7 {
            guard let d = model.day(containing: model.noon(.now, plus: offset)) else { continue }
            var times: [String: Date] = [:]
            for p in Prayer.allCases { times[p.rawValue] = d.time(p) }
            days.append(.init(year: d.year, month: d.month, day: d.day, times: times))
            // Announced dates when there are, the estimate otherwise, and "Try Ramadan" for testers.
            if model.isRamadanDay(d.time(.dhuhr)) { fasts.append(.init(imsak: model.imsak(d), berbuka: d.time(.maghrib))) }
        }
        let words = RamadanWords.In(model.appLang)
        let today = model.day(containing: .now)
        let snapshot = WidgetSnapshot(
            placeName: place.name,
            flag: place.isInAsia ? place.profile.flag : "",
            timeZoneID: place.timeZoneID,
            naming: model.naming,
            use24Hour: model.prefs.use24Hour,
            sourceLabel: today?.officialSource ?? model.method.shortName,
            days: days,
            updated: .now,
            hijriAdjustment: effectiveHijriAdjustment(model, place: place),
            style: model.prefs.todayStyle,
            fasts: fasts,
            fastWords: .init(imsak: words(.imsak), berbuka: words(.berbuka)),
            appLang: AppLanguageChoice.code(model.appWordsLang),
            appearance: model.prefs.appearance.rawValue)
        return snapshot
    }
}

#if !targetEnvironment(macCatalyst)
/// The Lock Screen prayer card (a Live Activity). It has no push server behind it, so the
/// app starts and refreshes it whenever it runs, but only inside the card's hours: from an
/// hour before a prayer until that prayer ends (LiveCardWindow). Outside them the card is
/// taken down. The system flips it from "Next" to "Now" by itself when the prayer begins
/// (the activity goes stale at that moment).
@MainActor
enum LiveCountdown {
    static var isAvailable: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    static func refresh(_ model: AppModel, snapshot: WidgetSnapshot? = nil, force: Bool = false) {
        let running = Activity<PrayerActivityAttributes>.activities
        guard model.prefs.liveActivityEnabled, isAvailable, let place = model.activePlace,
              let full = snapshot ?? WidgetBridge.snapshot(model),
              let window = LiveCardWindow.current(full, at: .now) else {
            end(running)
            return
        }
        // Today and tomorrow are enough for the card; Ramadan counting stays on the widgets.
        var slim = full
        slim.days = Array(full.days.prefix(2))
        slim.fasts = nil
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys   // same bytes each time, so an unchanged card is not re-sent
        guard let data = try? encoder.encode(slim) else { return }
        let before = Date.now < window.startsAt
        let state = PrayerActivityAttributes.ContentState(
            prayerName: full.name(window.prayer, at: window.startsAt),
            symbol: window.prayer.symbol,
            time: window.startsAt,
            timeText: model.formatted(window.startsAt),
            endsAt: window.endsAt,
            snapshot: data,
            updated: .now)
        let content = { (s: PrayerActivityAttributes.ContentState) in
            ActivityContent(state: s, staleDate: before ? window.startsAt : window.endsAt)
        }

        if let current = running.first, current.attributes.placeName == place.name {
            var same = current.content.state
            same.updated = state.updated
            if force || same != state {
                let update = content(state)
                Task { await current.update(update) }
            }
            end(Array(running.dropFirst()))
            return
        }
        end(running)
        _ = try? Activity.request(attributes: PrayerActivityAttributes(placeName: place.name),
                                  content: content(state), pushType: nil)
    }

    static func end(_ activities: [Activity<PrayerActivityAttributes>]) {
        for activity in activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
#else
/// A Mac has no Live Activity, so there is nothing to start or refresh.
@MainActor
enum LiveCountdown {
    static var isAvailable: Bool { false }
    static func refresh(_ model: AppModel, snapshot: WidgetSnapshot? = nil, force: Bool = false) {}
}
#endif
