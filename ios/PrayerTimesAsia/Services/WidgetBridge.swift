#if !targetEnvironment(macCatalyst)
import ActivityKit
#endif
import Foundation
import WidgetKit

/// Keeps the widgets and the Live Activity in step with the app.
@MainActor
enum WidgetBridge {
    /// Writes the next 7 days for the widgets and asks WidgetKit to reload.
    /// `onlyIfChanged` is for leaving the app: it asks only when what the widgets show is new.
    static func publish(_ model: AppModel, onlyIfChanged: Bool = false) {
        guard let snapshot = snapshot(model) else { return }
        snapshot.save()
        #if targetEnvironment(macCatalyst)
        MacMenuBar.update(snapshot)
        #endif
        WatchSync.shared.send(snapshot)
        reload(snapshot, onlyIfChanged: onlyIfChanged)
        LiveCountdown.refresh(model, snapshot: snapshot)
    }

    private static var shown: (content: Data, second: Date?, at: Date)?

    /// Leaving the app used to redraw every widget each time, which kept iPhone busy just as a new one was being
    /// added. Now it does so only when something changed, or after 15 minutes.
    private static func reload(_ snapshot: WidgetSnapshot, onlyIfChanged: Bool, now: Date = .now) {
        var same = snapshot
        same.updated = .distantPast
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let content = try? encoder.encode(same)
        // The second Jumaat is kept outside the snapshot.
        let second = SecondJumuah.at(now: now)
        if onlyIfChanged, let content, let shown, shown.content == content, shown.second == second,
           now.timeIntervalSince(shown.at) < 900 { return }
        shown = content.map { ($0, second, now) }
        WidgetCenter.shared.reloadAllTimelines()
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

    /// The authority's calendar for the widgets, kept until something it depends on changes.
    private static func hijriRuns(_ model: AppModel) -> [WidgetSnapshot.HijriRun] {
        let today = model.civil(.now)
        let data = model.hijriCalendar.dataset
        var hasher = Hasher()
        hasher.combine(today)
        hasher.combine(model.communityAuthority)
        hasher.combine(model.prefs.hijriAdjustment)
        hasher.combine(model.prefs.seasonPreview)
        hasher.combine(data.announcements)
        hasher.combine(data.monthStarts)
        let key = hasher.finalize()
        if let cached = runsCache, cached.key == key { return cached.runs }
        let runs = Season.hijriRuns(from: today) { model.hijri(of: $0) }
        runsCache = (key, runs)
        return runs
    }
    private static var runsCache: (key: Int, runs: [WidgetSnapshot.HijriRun])?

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
            placeName: place.name == "Current location" ? NearbyCities.townName(for: place) ?? place.name : place.name,
            flag: place.isInAsia ? place.profile.flag : "",
            timeZoneID: place.timeZoneID,
            naming: model.naming,
            use24Hour: model.prefs.use24Hour,
            sourceLabel: today?.officialSource ?? model.method.shortName,
            days: days,
            updated: .now,
            hijriAdjustment: effectiveHijriAdjustment(model, place: place),
            hijriRuns: hijriRuns(model),
            style: model.prefs.todayStyle,
            fasts: fasts,
            fastWords: .init(imsak: words(.imsak), berbuka: words(.berbuka)),
            appLang: AppLanguageChoice.code(model.appWordsLang),
            appearance: model.prefs.appearance.rawValue,
            secondJumuah: SecondJumuah.at())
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
    /// Why the Haram Lock Screen card last failed to start, shown in Settings so it can be reported.
    static var haramError: String?

    static func refresh(_ model: AppModel, snapshot: WidgetSnapshot? = nil, force: Bool = false) {
        let running = Activity<PrayerActivityAttributes>.activities
        // Masjidil Haram and Masjid Nabawi: the jamaah timeline card, from before Subuh until after the Janazah part.
        if model.prefs.liveActivityEnabled, model.prefs.haramCard, isAvailable, let place = model.activePlace,
           let haram = haramState(model, place: place) {
            if let current = running.first, current.attributes.placeName == place.name {
                if force || current.content.state != haram.state {
                    let update = ActivityContent(state: haram.state, staleDate: haram.stale)
                    Task { await current.update(update) }
                }
                end(Array(running.dropFirst()))
            } else {
                end(running)
                do {
                    _ = try Activity.request(attributes: PrayerActivityAttributes(placeName: place.name),
                                             content: ActivityContent(state: haram.state, staleDate: haram.stale), pushType: nil)
                    haramError = nil
                } catch {
                    haramError = error.localizedDescription
                }
            }
            return
        }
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
        slim.hijriRuns = nil   // the card shows no Hijri date, and a Live Activity has little room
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

    /// The state for the Haram card, or nil when it is not a time for it (or it is Friday Zohor, which uses the normal card).
    private static func haramState(_ model: AppModel, place: Place) -> (state: PrayerActivityAttributes.ContentState, stale: Date)? {
        let now = Date.now
        let ramadan = model.isRamadanDay(now)
        guard let site = HaramJamaah.site(at: place.coordinates), let day = model.day(containing: now),
              let phase = HaramJamaah.phase(now: now, times: day.times, site: site, isFriday: model.isFriday(now), ramadan: ramadan) else { return nil }
        let prayer: Prayer, azan: Date
        var label = "", kicker: String? = nil, countTo: Date? = nil
        switch phase {
        case .friday: return nil
        case .beforeAzan(let p, let a, let firstCall):
            prayer = p; azan = a
            let imsak = a.addingTimeInterval(-HaramJamaah.imsakBefore)
            if ramadan && p == .fajr && now < imsak {
                kicker = W("haram.sahurTitle"); label = W("haram.lockSahurEnds"); countTo = imsak
            } else {
                if firstCall && !ramadan { kicker = W("haram.tahajjud") }
                label = W("haram.lockAzanIn", ["name": p.name(model.naming)]); countTo = a
            }
        case .waiting(let p, let a, let earliest, let latest, _):
            prayer = p; azan = a
            if site == .quba { label = W("haram.lockIqamah"); countTo = latest }
            else if now < earliest { label = W("haram.lockJamaahFrom"); countTo = earliest } else { label = W("haram.lockJamaahBy"); countTo = latest }
        case .passed(let p, let a, let latest):
            prayer = p; azan = a
            label = W(HaramJamaah.passedKeys(p, latest: latest, now: now, at: site, ramadan: ramadan).title)
        }
        let line = HaramJamaah.line(prayer, azan: azan, at: site, ramadan: ramadan)
        let labels = line.labels(prayer, at: site, ramadan: ramadan, friday: "", clock: { model.formatted($0) })
        let start = line.marks[0], end = line.marks[line.steps.count]
        let card = PrayerActivityAttributes.HaramCard(
            title: W(site.titleKey), tag: W("haram.tag"),
            kicker: kicker, label: label, countTo: countTo, start: start, end: end, seg: line.position(now).seg,
            names: labels.map { $0.name }, subs: labels.map { $0.note })
        let state = PrayerActivityAttributes.ContentState(
            prayerName: prayer.name(model.naming), symbol: prayer.symbol, time: azan, timeText: model.formatted(azan),
            endsAt: end, snapshot: nil, updated: nil, haram: card)
        return (state, end)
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
    static var haramError: String? { nil }
    static func refresh(_ model: AppModel, snapshot: WidgetSnapshot? = nil, force: Bool = false) {}
}
#endif
