import CoreLocation
import Foundation
import UserNotifications
import Observation
import SwiftUI

/// The app's single source of truth: where you are, which rules apply there,
/// and today's times. Views read from it; only it writes Preferences.
@MainActor
@Observable
final class AppModel {
    /// Saved and acted on by `preferencesChanged(from:)`, which RootView calls
    /// from `.onChange(of: prefs)`.
    var prefs: Preferences { didSet { syncAppLanguage() } }

    let location = LocationService()
    let official = OfficialTimetables()
    let mosques = MosqueDirectory()
    let hijriCalendar = CalendarDirectory()
    /// The place resolved from the latest GPS fix.
    private(set) var gpsPlace: Place?
    private(set) var isResolvingPlace = false
    /// The quiet "You are now in ..." line. Lives in memory only, never saved.
    private(set) var cityNotice: String?
    @ObservationIgnored private var noticeBase: Place?
    @ObservationIgnored private var forceNextFix = false
    var selectedTab: Tab = .today
    /// Settings opens as a sheet from the gear on Today.
    /// Journey opens as a sheet (from Settings or the musafir chip).
    var showJourney = false
    /// Alerts and alarms (the alarm chip on the Prayer screen, Settings, or holding a bell).
    var showWakeUp = false
    /// The phone lets this app show notifications. Alerts that are on but not allowed must not look as if they work.
    var notificationsAllowed = false
    /// Show the "Get an alert" card: alerts are off, or on but the phone has not allowed them.
    var showAlertsPrompt: Bool { (!prefs.notificationsEnabled || !notificationsAllowed) && !prefs.alertsPromptDismissed }
    /// "All five on" is only true when the phone allows it (bells and the line under the list depend on this).
    var allFiveOnAndAllowed: Bool { prefs.allFiveNotify && notificationsAllowed }

    func refreshNotificationStatus() async {
        let s = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsAllowed = s == .authorized || s == .provisional || s == .ephemeral
    }
    /// The page Alerts and alarms opens on: a prayer's page when a bell was held.
    var alertsStart: AlertsPage?

    /// Alerts and alarms, opened on one prayer's page (or the main list when nil).
    func openAlerts(_ page: AlertsPage? = nil) {
        alertsStart = page
        showWakeUp = true
    }
    /// "Welcome back" after a reinstall brought the settings back.
    var showWelcomeBack = false
    /// The Prayer screen tip asks the root view to open the quick guide.
    var showTourRequest = false
    /// A masjid from a screen's QR code, waiting for the user to say yes.
    var pendingMasjid: MasjidLink?
    /// The Journey to the Kaaba sheet that is open, or nil.
    var kaabaSheet: KaabaSheet?
    /// A new country (or Makkah) not yet marked on the journey under way. In memory only:
    /// asked once, when the app opens there.
    private(set) var kaabaAsk: Place?

    /// `settings` is not a tab; `-tab settings` opens the Settings sheet.
    enum Tab: String, Hashable { case today, qibla, falak, nearby, journey, wakeup, settings }

    @ObservationIgnored private let geocoder = CLGeocoder()
    @ObservationIgnored private var lastGeocoded: CLLocation?

    init() {
        prefs = Preferences.load()
        if let demo = Self.demoPreferences() { prefs = demo }
        AppLanguage.shared.lang = AppWords.appLanguage(choice: prefs.appLanguageOverride)
        if Preferences.didRestore, !Self.isDemo {
            // A reinstall: settings came back from the keychain. Ask again for
            // what iOS forgets when an app is deleted.
            showWelcomeBack = true
            if prefs.useGPS { location.requestPermission() }
            if prefs.notificationsEnabled || prefs.anyAlarm {
                Task { _ = await NotificationScheduler.requestPermission(); scheduleNotifications() }
            }
        }
        ensureTrackerStart()
        if ProcessInfo.processInfo.arguments.contains("-masjid-link") { pendingMasjid = Self.demoMasjid }
        // Open on the last place GPS found, so the times show at once instead of
        // "Finding where you are" while the phone gets a fresh fix. The fresh fix
        // then updates the place (and the country's method) in place.
        if !Self.isDemo { gpsPlace = Self.loadLastGPSPlace(); noticeBase = prefs.useGPS ? gpsPlace : prefs.manualPlace }
        // Follow me when I travel: iOS can start the app in the background for a big move.
        // Listen from the first moment so that fix is not missed.
        if !Self.isDemo {
            location.onFix = { [weak self] fix in self?.backgroundFix(fix) }
            if prefs.followTravel { location.setFollowing(true) }
        }
        askKaabaStop(activePlace)
    }

    // MARK: Follow me when I travel

    /// The one-time question (Turn on first, Not now). Shown once, a little after the
    /// prayer times and the alerts question, to people who use their location. iOS still
    /// asks for "Always" itself, so nothing starts without the person's own tap.
    var showTravelAsk = false

    func askAboutTravelIfNeeded() {
        guard !Self.isDemo, prefs.hasOnboarded, prefs.useGPS, !prefs.travelAsked, !prefs.followTravel else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(12))
            guard !prefs.travelAsked, !prefs.followTravel, !location.isDenied,
                  UIApplication.shared.applicationState == .active else { return }
            prefs.travelAsked = true
            showTravelAsk = true
        }
    }

    /// The country we were in before a background move, to tell if it changed.
    @ObservationIgnored private var countryBeforeBackgroundMove: String?
    @ObservationIgnored private var backgroundMovePending = false
    @ObservationIgnored private var lastBackgroundFix: CLLocation?
    @ObservationIgnored private var backgroundLookupRetried = false
    /// Keeps the app running for a short while after iOS wakes it for a move, so the place name lookup,
    /// the new times and the widget refresh all finish before the phone suspends the app again.
    @ObservationIgnored private var backgroundMoveTask: UIBackgroundTaskIdentifier = .invalid

    private func beginBackgroundMoveTask() {
        guard backgroundMoveTask == .invalid else { return }
        backgroundMoveTask = UIApplication.shared.beginBackgroundTask(withName: "travel-move") { [weak self] in
            Task { @MainActor in self?.endBackgroundMoveTask() }
        }
        // Never hold on longer than 25 seconds.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(25))
            self?.endBackgroundMoveTask()
        }
    }

    private func endBackgroundMoveTask() {
        guard backgroundMoveTask != .invalid else { return }
        // Whether the lookup failed or iPhone stops us first, try again in a while.
        #if !targetEnvironment(macCatalyst)
        if placeNameMissing { AlertTopUp.schedule(soon: true) }
        #endif
        UIApplication.shared.endBackgroundTask(backgroundMoveTask)
        backgroundMoveTask = .invalid
    }

    /// A fix that arrived while the app is closed or in the background. Works the place out
    /// as usual (which also rewrites alarms and widgets), then says hello in a new country.
    private func backgroundFix(_ fix: CLLocation) {
        guard prefs.followTravel, prefs.useGPS, UIApplication.shared.applicationState != .active else { return }
        // Keep the first "before" country while a lookup is still pending (the phone's time zone
        // guess may already have moved lastCountryCode on).
        if !backgroundMovePending { countryBeforeBackgroundMove = prefs.lastCountryCode }
        backgroundMovePending = true
        beginBackgroundMoveTask()
        // A border can be about 1 km wide (Woodlands to Johor Bahru), so never skip this fix as
        // "same place as before". Always work out the country.
        forceNextFix = true
        lastBackgroundFix = fix
        backgroundLookupRetried = false
        handle(location: fix)
    }

    /// Called once the city name is known. Notifies only when the country changed.
    private func finishBackgroundMove(at place: Place) {
        guard backgroundMovePending else { return }
        backgroundMovePending = false
        // The place, the times and the widgets are written by now (adopt runs first).
        WidgetBridge.publish(self)
        EventLog.record(.moveWidgetsRefreshed)
        defer { endBackgroundMoveTask() }
        guard let code = place.countryCode, let before = countryBeforeBackgroundMove, before != code,
              place.name != "Current location" else { return }
        // Someone who crosses every day for work hears the Welcome once per country per day.
        let welcomeKey = "travel.welcomeDay." + code
        let today = Calendar.current.startOfDay(for: .now).timeIntervalSince1970
        if UserDefaults.standard.double(forKey: welcomeKey) == today { return }
        UserDefaults.standard.set(today, forKey: welcomeKey)
        let content = UNMutableNotificationContent()
        let name = place.countryName ?? place.name
        content.title = W("travel.welcomeTitle", ["place": name])
        content.body = W("travel.welcomeBody", ["place": name])
        // A traveller who has not chosen how to join yet is asked once, in the same alert.
        if prefs.musafirEnabled, prefs.joinChoice == .none, asrSchool != .hanafi, musafirStatus?.isTraveller == true {
            content.body += " " + W("notify.joinWelcome")
        }
        content.sound = .default
        let request = UNNotificationRequest(identifier: "travel-welcome", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: Last GPS place

    private static let lastGPSPlaceKey = "lastGPSPlace.v1"

    private static func loadLastGPSPlace() -> Place? {
        guard let data = UserDefaults.standard.data(forKey: lastGPSPlaceKey) else { return nil }
        return try? JSONDecoder().decode(Place.self, from: data)
    }

    private static func saveLastGPSPlace(_ place: Place) {
        if let data = try? JSONEncoder().encode(place) { UserDefaults.standard.set(data, forKey: lastGPSPlaceKey) }
    }

    /// Showing the last known place while the phone checks where it is now
    /// (the location arrow pulses until the fresh fix lands).
    var isCheckingLocation: Bool {
        prefs.useGPS && location.isAuthorized && location.location == nil && gpsPlace != nil
    }

    /// For screenshots only: a made-up masjid in Pasir Ris with typical iqamah gaps.
    static let demoMasjid = MasjidLink(
        name: "Example Masjid, Pasir Ris", lat: 1.3735, lng: 103.9490, tz: "Asia/Singapore", cc: "SG",
        jamaah: ["fajr": .init(after: 15), "dhuhr": .init(after: 10), "asr": .init(after: 10),
                 "maghrib": .init(after: 5), "isha": .init(after: 10)],
        jumuah: "13:00")

    // MARK: Your masjid

    /// prayertimesasia://masjid?... from a masjid screen's QR code (or the web app's "Open in the app").
    func open(url: URL) {
        guard url.scheme == "prayertimesasia", let link = MasjidLink.parse(url.absoluteString) else { return }
        pendingMasjid = link
    }

    func followPendingMasjid() {
        if let link = pendingMasjid { prefs.myMasjid = link }
        pendingMasjid = nil
    }

    func forgetMasjid() { prefs.myMasjid = nil }

    /// "Make it my masjid" on the Masjid tab. Saved on this phone only, like every
    /// setting. Keeps the iqamah times when it's already the masjid from its QR code.
    func chooseMasjid(name: String, coordinates c: Coordinates) {
        if let m = prefs.myMasjid, abs(m.lat - c.latitude) < 0.003, abs(m.lng - c.longitude) < 0.003 { return }
        prefs.myMasjid = MasjidLink(name: String(name.prefix(80)), lat: c.latitude, lng: c.longitude,
                                    tz: activePlace?.timeZoneID ?? TimeZone.current.identifier,
                                    cc: activePlace?.countryCode, jamaah: [:], jumuah: nil)
    }

    /// True when this spot is your masjid (within about 300 m).
    func isMyMasjid(_ c: Coordinates) -> Bool {
        guard let m = prefs.myMasjid else { return false }
        return abs(m.lat - c.latitude) < 0.003 && abs(m.lng - c.longitude) < 0.003
    }

    /// Your masjid, when the place shown is within reach of it (not while travelling).
    var myMasjidHere: MasjidLink? {
        guard let m = prefs.myMasjid, let place = activePlace,
              Geo.distanceKm(m.coordinates, place.coordinates) <= MasjidLink.radiusKm else { return nil }
        return m
    }

    /// `-demo` (home in Singapore) or `-demo-travel` (just landed in Hanoi)
    /// launch arguments give CI a fixed place for simulator screenshots.
    /// Not saved: preferencesChanged only runs on later edits.
    private static func demoPreferences() -> Preferences? {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-demo") || args.contains("-demo-travel") || args.contains("-demo-makkah")
                || args.contains("-demo-visitor") else { return nil }
        let home = Place(name: "Pasir Ris", region: nil, countryCode: "SG", countryName: "Singapore",
                         timeZoneID: "Asia/Singapore", coordinates: Coordinates(latitude: 1.3721, longitude: 103.9474))
        var p = Preferences()
        p.hasOnboarded = true
        // Screenshots skip the quick guide unless they ask for it.
        p.guideShown = !args.contains("-guide")
        p.useGPS = false
        p.home = home
        p.homeConfirmed = true
        p.manualPlace = home
        p.lastCountryCode = "SG"
        // Show the tracker with a three-day streak.
        p.trackerEnabled = true
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Singapore")!
        // -sunnah-done: one sunnah already ticked today. -sunnah-off: the setting off.
        if args.contains("-sunnah-done") {
            let c = cal.dateComponents([.year, .month, .day], from: .now)
            p.sunnahLog[String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)] = [.fajrBefore]
        }
        if args.contains("-sunnah-off") { p.showSunnah = false }
        for back in 1...3 {
            let c = cal.dateComponents([.year, .month, .day], from: Date.now.addingTimeInterval(Double(-back) * 86_400))
            p.prayedLog[String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)] = Set(Prayer.obligatory)
        }
        // `-words-ms` and `-words-id` shoot the screens in Malay and Indonesian.
        p.appLanguageOverride = AppLanguageChoice.allCases.first { args.contains("-words-\($0.rawValue)") }
        // `-naming <style>` (test only): shoot prayer names in any language, for example french or urdu.
        if let i = args.firstIndex(of: "-naming"), i + 1 < args.count, let n = NamingStyle(rawValue: args[i + 1]) { p.namingOverride = n }
        p.appearance = args.contains("-light") ? .light : args.contains("-auto") ? .system : .dark
        p.todayStyle = args.contains("-sunpath") ? .sunPath : args.contains("-bands") ? .bands : args.contains("-simple") ? .simple : args.contains("-gold") ? .gold : .centre
        if args.contains("-masjid") { p.myMasjid = demoMasjid }
        // `-kaaba <step>` (screenshots): a journey to the Kaaba up to start, doha, jeddah, haram or done.
        if let i = args.firstIndex(of: "-kaaba"), i + 1 < args.count { p.kaabaJourneys = Kaaba.demo(args[i + 1], now: Kaaba.millis(.now)) }
        // -arrival: the Welcome card at home too (as after a reinstall).
        if args.contains("-arrival") { p.arrivalBannerDismissed = false }
        if args.contains("-largetext") { p.largeText = true }
        // `-review` (screenshots): ten days of use, so the gentle review line shows.
        if args.contains("-review") { p.openDayCount = 10 }
        // -season ramadan (or sighting, lastTen, raya, syawal): the tester's Ramadan preview.
        if let i = args.firstIndex(of: "-season"), i + 1 < args.count, let season = SeasonPreview(rawValue: args[i + 1]) {
            p.seasonPreview = season
            p.khatamPlan = season == .ramadan || season == .lastTen
            let back = [SeasonPreview.ramadan: 11, .lastTen: 25, .raya: 30, .syawal: 37][season] ?? 0
            for i in stride(from: 1, through: min(back, 30), by: 1) {
                let c = cal.dateComponents([.year, .month, .day], from: Date.now.addingTimeInterval(Double(-i) * 86_400))
                let key = String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
                if season == .syawal && i < 7 { if i == 2 || i == 4 { p.fastLog[key] = .syawal }; continue }
                p.fastLog[key] = [7, 8].contains(back - i + 1) ? .period : (back - i + 1) == 14 ? .travel : .fasted
            }
        }
        if args.contains("-wake") {
            p.wakeUp = .fajrMinus30
            p.sahurAlarm = .fajrMinus90
            p.sahurDays = [.ramadan, .monThu]
            p.asrAlarm = .plus10
            p.ishaAlarm = .atStart
            p.alarmSound = .chime
        }
        // Screenshots of the guided setup: a Subuh alarm before sunrise and a Tahajjud alarm.
        if args.contains("-wake-subuh") { p.wakeUp = .sunriseMinus30; p.tahajjudAlarm = .fajrMinus30 }
        // Screenshots of Alerts and alarms: Subuh kept quiet so the list shows Azan and Notification side by side.
        if args.contains("-quiet-subuh") { p.quietPrayers = [.fajr] }
        if args.contains("-demo-visitor") {
            // A visitor from Sydney in Kuala Lumpur: International names, Malay underneath.
            p.home = Place(name: "Sydney", region: nil, countryCode: "AU", countryName: "Australia",
                           timeZoneID: "Australia/Sydney", coordinates: Coordinates(latitude: -33.8688, longitude: 151.2093))
            p.homeConfirmed = true
            p.manualPlace = Place(name: "Kuala Lumpur", region: nil, countryCode: "MY", countryName: "Malaysia",
                                  timeZoneID: "Asia/Kuala_Lumpur", coordinates: Coordinates(latitude: 3.139, longitude: 101.6869))
            p.lastCountryCode = "MY"
            p.trackerEnabled = false
        }
        if args.contains("-demo-makkah") {
            // A place where it is daytime while CI runs (European/Asian evening).
            p.manualPlace = Place(name: "Makkah", region: nil, countryCode: "SA", countryName: "Saudi Arabia",
                                  timeZoneID: "Asia/Riyadh", coordinates: Geo.kaaba)
            p.lastCountryCode = "SA"
            p.musafirEnabled = true
        }
        if args.contains("-demo-travel") {
            let hanoi = Place(name: "Hoàn Kiếm", region: "Hanoi", countryCode: "VN", countryName: "Vietnam",
                              timeZoneID: "Asia/Ho_Chi_Minh", coordinates: Coordinates(latitude: 21.0285, longitude: 105.8542))
            p.manualPlace = hanoi
            p.lastCountryCode = "VN"
            p.musafirEnabled = true
            p.arrivedAt = .now
            p.musafirChipDismissed = false
            p.arrivalBannerDismissed = false
            p.trip = [TripStop(countryCode: "VN", countryName: "Vietnam", placeName: "Hoàn Kiếm", arrived: .now),
                      TripStop(countryCode: "SG", countryName: "Singapore", placeName: "Pasir Ris",
                               arrived: .now.addingTimeInterval(-86_400 * 30))]
        }
        // `-place <key>` (store pictures): a famous city, a clean screen (no tips, cards or hadith) and a 24 hour clock.
        if let i = args.firstIndex(of: "-place"), i + 1 < args.count, let place = storePlace(args[i + 1]) {
            p.manualPlace = place
            p.lastCountryCode = place.countryCode
            p.use24Hour = true
            p.showHadith = false
            p.showOffers = false
            p.showNowPill = false
            p.nowLineTipSeen = true
            p.tickTipSeen = true
            p.alertsPromptDismissed = true
            p.arrivalBannerDismissed = true
            p.travelAsked = true
            if args.contains("-traveller") {
                p.home = Place(name: "Singapore", region: nil, countryCode: "SG", countryName: "Singapore",
                               timeZoneID: "Asia/Singapore", coordinates: Coordinates(latitude: 1.2966, longitude: 103.852))
                p.musafirEnabled = true
                p.musafirChipDismissed = false
                p.arrivedAt = .now
                p.trip = [TripStop(countryCode: place.countryCode ?? "", countryName: place.countryName ?? "", placeName: place.name, arrived: .now),
                          TripStop(countryCode: "SG", countryName: "Singapore", placeName: "Singapore",
                                   arrived: .now.addingTimeInterval(-86_400 * 30))]
            }
            // `-weave`: 24 days ticked and the Heritage rug on the loom.
            if args.contains("-weave") {
                p.prayedLog = [:]
                for back in 0..<24 {
                    let c = cal.dateComponents([.year, .month, .day], from: Date.now.addingTimeInterval(Double(-back) * 86_400))
                    p.prayedLog[String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)] =
                        back == 0 ? [.fajr, .dhuhr, .asr, .maghrib] : Set(Prayer.obligatory)
                }
                p.trackerStart = "2026-08-20"
                p.rugArchived = 415
                p.rugChosen = ["id/batik", "my/royal-nusantara", "id/islamic", "sg/heritage"]
                p.shareBaselined = true
            }
        }
        return p
    }

    /// The cities used in the store pictures, by a short key.
    private static func storePlace(_ key: String) -> Place? {
        let all: [String: (String, String, String, String, Double, Double)] = [
            "london": ("London", "GB", "United Kingdom", "Europe/London", 51.5074, -0.1278),
            "makkah": ("Makkah", "SA", "Saudi Arabia", "Asia/Riyadh", 21.4225, 39.8262),
            "jakarta": ("Jakarta", "ID", "Indonesia", "Asia/Jakarta", -6.1754, 106.8272),
            "kl": ("Kuala Lumpur", "MY", "Malaysia", "Asia/Kuala_Lumpur", 3.139, 101.6869),
            "singapore": ("Singapore", "SG", "Singapore", "Asia/Singapore", 1.2966, 103.852),
            "istanbul": ("Istanbul", "TR", "Türkiye", "Europe/Istanbul", 41.0082, 28.9784),
        ]
        return all[key].map { Place(name: $0.0, region: nil, countryCode: $0.1, countryName: $0.2,
                                    timeZoneID: $0.3, coordinates: Coordinates(latitude: $0.4, longitude: $0.5)) }
    }

    /// The sky right now, shared by every tab; moved on once a minute by `tickSky()`.
    private(set) var skyNow: SkyColors = .night
    /// Between Maghrib and sunrise; nil until today's times are known.
    private(set) var isNightNow: Bool?

    func tickSky(_ date: Date = .now) {
        let day = day(containing: date)
        let sky = day.map { SkyColors.at(date, day: $0) } ?? .night
        if sky != skyNow { skyNow = sky }
        let night = day.map { date < $0.time(.sunrise) || date >= $0.time(.maghrib) }
        if night != isNightNow { isNightNow = night }
    }

    /// Light or Dark as chosen; Automatic follows the sky - light from sunrise
    /// to Maghrib, the soft night after (nil: follow the phone until we know the times).
    var colorScheme: ColorScheme? {
        switch prefs.appearance {
        case .light: .light
        case .dark: .dark
        case .system: isNightNow.map { $0 ? .dark : .light }
        }
    }

    /// Applies a `-tab <name>` launch argument once the UI is up (screenshots).
    func applyDemoTab() {
        let args = ProcessInfo.processInfo.arguments
        // Store pictures show the official times, not the worked out ones.
        if args.contains("-place") { refreshOfficialTimetable() }
        if let i = args.firstIndex(of: "-tab"), i + 1 < args.count, let tab = Tab(rawValue: args[i + 1]) {
            if tab == .journey { showJourney = true } else if tab == .wakeup { showWakeUp = true } else { selectedTab = tab }
        }
    }

    // MARK: Where and which rules

    var activePlace: Place? { prefs.useGPS ? (gpsPlace ?? prefs.manualPlace) : prefs.manualPlace }

    var profile: CountryProfile { activePlace?.profile ?? AsiaRegions.fallback }

    var method: CalculationMethod {
        prefs.methodOverrideID.flatMap(CalculationMethod.with(id:)).map(profile.here) ?? profile.method
    }

    var isMethodAutomatic: Bool { prefs.methodOverrideID == nil }
    /// Whose times these are, in plain words (official timetable, the authority's method, or a standard one).
    var sourceSummary: String { OfficialTimetables.summary(officialSource) ?? profile.sourceSummary(method: method, pinned: !isMethodAutomatic) }
    /// The same in one sentence or two, for the welcome card.
    var sourceShort: String { OfficialTimetables.summary(officialSource, short: true) ?? profile.sourceSummary(method: method, pinned: !isMethodAutomatic, short: true) }
    var asrSchool: AsrSchool { prefs.asrOverride ?? profile.asr }
    /// Your prayer names, from your phone's language (English unless it has
    /// names in it), not from where you are, so they stay the same as you travel.
    var naming: NamingStyle { prefs.namingOverride ?? personalNaming }
    /// The language of the app's words. Not the prayer names: those follow `naming`.
    var appWordsLang: AppLang { AppWords.appLanguage(choice: prefs.appLanguageOverride) }
    /// The language of the longer content (Ramadan page, hadith, alert lines),
    /// which is in English, Malay and Indonesian so far.
    var appLang: RamadanContent.Lang { appWordsLang.content }
    /// Hands the app language to the words every screen reads (AppLanguage.shared).
    func syncAppLanguage() {
        if AppLanguage.shared.lang != appWordsLang { AppLanguage.shared.lang = appWordsLang }
    }
    /// Prayer names when you have not picked any: they follow the app language
    /// (your App words pick, else the phone's language), so switching the app
    /// to Arabic gives Arabic names. English when we have no names in it.
    var personalNaming: NamingStyle { NamingStyle.forLanguage(appWordsLang.rawValue) ?? .international }
    /// The words used where you are (the masjid's signs, the azan app locals use).
    var localNaming: NamingStyle { profile.naming }

    /// The local word for a prayer, when it differs from yours.
    func localName(_ prayer: Prayer, at time: Date) -> String? {
        guard prefs.showLocalNames, localNaming != naming else { return nil }
        // At home you already know the local words; the hint is for travel.
        if let home = prefs.home?.countryCode, home == profile.code { return nil }
        let local = prayer.name(localNaming, isFriday: isFriday(time))
        return local == prayer.name(naming, isFriday: isFriday(time)) ? nil : local
    }
    /// Whose Ramadan and Eid dates you follow (calendar sanad).
    var communityAuthority: String? {
        prefs.communityAuthority ?? CalendarSanad.defaultAuthority(country: (prefs.home ?? activePlace)?.profile.code ?? profile.code)
    }
    var timeZone: TimeZone { activePlace?.timeZone ?? .current }

    var musafirRules: Musafir.Rules {
        Musafir.Rules(school: asrSchool, thresholdKm: asrSchool == .hanafi ? 78 : prefs.musafirThresholdKm)
    }

    var daysHere: Int {
        // Calendar days, so the day you arrive is day 0 and does not count.
        guard let arrived = prefs.arrivedAt else { return 0 }
        let cal = Calendar.current
        return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: arrived), to: cal.startOfDay(for: .now)).day ?? 0)
    }

    /// Nil until home is set and the user has said it is home, so a guessed
    /// home never tells anyone they are a traveller (or at home) by mistake.
    var musafirStatus: Musafir.Status? {
        guard let place = activePlace, prefs.homeConfirmed else { return nil }
        return Musafir.status(home: prefs.home?.coordinates, current: place.coordinates,
                              daysHere: daysHere, rules: musafirRules, stayLonger: prefs.stayLonger)
    }

    // MARK: Times

    /// The official table that applies here (MUIS / JAKIM), if any.
    var officialSource: OfficialTimetables.Source? { officialSource(in: civil(.now).year) }

    /// The official table for a day in `year`. Selangor's zone codes change on 1 January 2027.
    func officialSource(in year: Int) -> OfficialTimetables.Source? {
        guard let place = activePlace else { return nil }
        return OfficialTimetables.source(for: place, method: method, zoneOverride: prefs.jakimZoneOverride, year: year)
    }

    /// The mosque profile (Grade B) covering where you are, if any.
    var nearbyMosque: MosqueProfile? {
        activePlace.flatMap { mosques.profile(near: $0.coordinates) }
    }

    /// Resolver (brief §6.3): official table (A) → nearby mosque's own timetable
    /// (B) → calculation with the country's method (D; A when the method itself
    /// is the authority's exact published rule, as with Umm al-Qura).
    func day(containing date: Date) -> PrayerDay? {
        guard let place = activePlace else { return nil }
        let mosque = mosques.profile(near: place.coordinates)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = place.timeZone

        var result: PrayerDay
        let computed = PrayerEngine.compute(for: date, in: place.timeZone, at: place.coordinates,
                                            method: method, asr: asrSchool)
        if let source = officialSource(in: computed.year),
           let table = official.times(source, year: computed.year, month: computed.month, day: computed.day),
           let times = Self.times(from: table, on: computed, calendar: cal, keepAsrFrom: asrSchool == .hanafi ? computed : nil) {
            result = PrayerDay(year: computed.year, month: computed.month, day: computed.day, times: times,
                               officialSource: source.label, grade: .official)
            if let mosque, let mosqueMethod = mosque.method {
                let theirs = PrayerEngine.compute(for: date, in: place.timeZone, at: place.coordinates, method: mosqueMethod,
                                                  asr: prefs.asrOverride ?? mosque.asrSchool ?? asrSchool)
                result.alternate = Self.disagreements(result, theirs)
                result.alternateSource = result.alternate.isEmpty ? nil : mosque.name
            }
        } else if isMethodAutomatic, let mosque, let mosqueMethod = mosque.method {
            result = PrayerEngine.compute(for: date, in: place.timeZone, at: place.coordinates, method: mosqueMethod,
                                          asr: prefs.asrOverride ?? mosque.asrSchool ?? asrSchool)
            result.grade = mosque.grade
            result.officialSource = "\(mosque.name) timetable"
        } else {
            result = computed
            result.grade = method.id == "ummalqura" ? .official : .calculated
        }
        // "Match my masjid": only on times worked out on this phone, never on a published timetable.
        if Nudge.allowed(timeKind(result)) { result = Nudge.apply(result, prefs.prayerNudge) }
        // Jamaah: your own masjid first, else a published masjid profile here.
        if let jamaahFrom = myMasjidHere?.profile ?? mosque {
            result.mosqueName = jamaahFrom.name
            result.jamaah = jamaahFrom.jamaahTimes(for: result, timeZone: place.timeZone, isFriday: isFriday(result.time(.dhuhr)))
        }
        return result
    }

    /// Prayers where `other` differs from `day` by more than 2 minutes.
    nonisolated static func disagreements(_ day: PrayerDay, _ other: PrayerDay) -> [Prayer: Date] {
        var out: [Prayer: Date] = [:]
        for prayer in Prayer.obligatory where abs(other.time(prayer).timeIntervalSince(day.time(prayer))) > 120 {
            out[prayer] = other.time(prayer)
        }
        return out
    }

    private static func times(from table: [Prayer: String], on day: PrayerDay, calendar: Calendar,
                              keepAsrFrom computed: PrayerDay?) -> [Prayer: Date]? {
        var times: [Prayer: Date] = [:]
        for prayer in Prayer.allCases {
            // Official tables are Shafi'i; a Hanafi user keeps the calculated Asr.
            if prayer == .asr, let computed { times[prayer] = computed.time(.asr); continue }
            let parts = table[prayer]!.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2, let d = calendar.date(from: DateComponents(
                year: day.year, month: day.month, day: day.day, hour: parts[0], minute: parts[1])) else { return nil }
            times[prayer] = d
        }
        return times
    }

    /// Downloads this year's official table for where you are (and next year's in December).
    func refreshOfficialTimetable() {
        guard officialSource != nil else { return }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let now = cal.dateComponents([.year, .month], from: .now)
        let years = now.month == 12 ? [now.year!, now.year! + 1] : [now.year!]
        Task {
            var changed = false
            for year in years {
                guard let source = officialSource(in: year) else { continue }
                changed = await official.ensure(source, year: year) || changed
            }
            if changed { scheduleNotifications() }
        }
    }

    /// The next obligatory prayer (or sunrise, which ends Subuh) after `now`.
    func next(after now: Date) -> (prayer: Prayer, time: Date)? {
        guard let today = day(containing: now) else { return nil }
        if let upcoming = today.ordered.first(where: { $0.time > now }) {
            return SecondJumuah.apply(upcoming, dhuhr: today.time(.dhuhr), now: now)
        }
        guard let tomorrow = day(containing: noon(now, plus: 1)) else { return nil }
        return (.fajr, tomorrow.time(.fajr))
    }

    /// The period we're in: the last time that has passed (Isha carries over past midnight).
    func current(at now: Date) -> (prayer: Prayer, time: Date)? {
        guard let today = day(containing: now) else { return nil }
        if let passed = today.ordered.last(where: { $0.time <= now }) { return passed }
        guard let yesterday = day(containing: noon(now, plus: -1)) else { return nil }
        return (.isha, yesterday.time(.isha))
    }

    func formatted(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = prefs.use24Hour ? "HH:mm" : "h:mm a"
        return f.string(from: date)
    }

    /// The prayer open now and when its time runs out; nil between sunrise and Zohor.
    func window(at now: Date) -> PrayerWindow? {
        guard let today = day(containing: now),
              let yesterday = day(containing: noon(now, plus: -1)),
              let tomorrow = day(containing: noon(now, plus: 1)) else { return nil }
        return PrayerWindow.open(at: now, yesterday: yesterday, today: today, tomorrow: tomorrow)
    }

    /// A time of day given as minutes past midnight, "11:00 PM" or "23:00".
    func clock(_ minutes: Int) -> String {
        let h = (minutes / 60) % 24, m = String(format: "%02d", minutes % 60)
        if prefs.use24Hour { return String(format: "%02d", h) + ":" + m }
        return "\(h % 12 == 0 ? 12 : h % 12):\(m) \(h < 12 ? "AM" : "PM")"
    }

    /// Minutes past local midnight at the active place.
    private func minuteOfDay(_ date: Date) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.hour, .minute], from: date)
        return c.hour! * 60 + c.minute!
    }

    func inQuietHours(_ date: Date) -> Bool {
        PrayerWindow.inQuietHours(minuteOfDay(date), from: prefs.quietFrom, to: prefs.quietTo)
    }

    /// Quiet hours and "Buzz only". Subuh always keeps its sound: it is a wake up.
    func isSilent(_ date: Date, prayer: Prayer) -> Bool {
        if prefs.buzzOnly { return true }
        if prayer == .fajr { return false }
        return prefs.quietHours && inQuietHours(date)
    }

    /// "5:29" and "AM" separately, so the suffix can be set smaller on the same
    /// line and never wraps on its own. No suffix in 24-hour mode.
    func timeParts(_ date: Date) -> (time: String, suffix: String?) {
        let f = DateFormatter()
        f.timeZone = timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = prefs.use24Hour ? "HH:mm" : "h:mm"
        let time = f.string(from: date)
        guard !prefs.use24Hour else { return (time, nil) }
        f.dateFormat = "a"
        return (time, f.string(from: date))
    }

    func isFriday(_ date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        // "I pray Zohor" (always, or for this Friday): no Jumaat name, reminders, pop-up or line.
        return cal.component(.weekday, from: date) == 6 && !SecondJumuah.zohorAlways && SecondJumuah.zohorDay != Self.dayKey(date)
    }

    // MARK: Prayer tracker

    /// Local noon `days` calendar days after `date` here, safe on clock change days.
    func noon(_ date: Date, plus days: Int) -> Date {
        DayStep.noon(date, plus: days, in: timeZone)
    }

    /// Local calendar key ("yyyy-MM-dd") for a date at the active place.
    func dayKey(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    func isPrayed(_ prayer: Prayer, on date: Date) -> Bool {
        prefs.prayedLog[dayKey(date)]?.contains(prayer) ?? false
    }

    /// Has this prayer's time come? Earlier days yes, later days no, today once its start time has passed.
    /// A prayer can only be ticked once it has started. Taking a tick off is always allowed.
    func hasStarted(_ prayer: Prayer, onKey key: String, now: Date = .now) -> Bool {
        let today = dayKey(now)
        if key < today { return true }
        if key > today { return false }
        guard let start = day(containing: now)?.times[prayer] else { return true }
        return start <= now
    }

    /// Tap: ticked as prayed on time, or tap again to take the tick off (a made up tick goes too).
    func togglePrayed(_ prayer: Prayer, on date: Date) {
        let key = dayKey(date)
        guard canEditDay(key) else { return }
        var set = prefs.prayedLog[key] ?? []
        guard set.contains(prayer) || hasStarted(prayer, onKey: key) else { return }
        EventLog.record(.trackerTicked)
        var madeUp = prefs.madeUpLog[key] ?? []
        if set.contains(prayer) { set.remove(prayer); madeUp.remove(prayer) } else { set.insert(prayer) }
        store(set, madeUp, key)
    }

    /// Press and hold: ticked as made up (qada). Done again, it takes the tick off.
    func toggleMadeUp(_ prayer: Prayer, on date: Date) {
        let key = dayKey(date)
        guard canEditDay(key) else { return }
        var set = prefs.prayedLog[key] ?? []
        guard set.contains(prayer) || hasStarted(prayer, onKey: key) else { return }
        var madeUp = prefs.madeUpLog[key] ?? []
        if madeUp.contains(prayer) { set.remove(prayer); madeUp.remove(prayer) } else { set.insert(prayer); madeUp.insert(prayer) }
        store(set, madeUp, key)
    }

    func isMadeUp(_ prayer: Prayer, on date: Date) -> Bool {
        prefs.madeUpLog[dayKey(date)]?.contains(prayer) ?? false
    }

    private func store(_ set: Set<Prayer>, _ madeUp: Set<Prayer>, _ key: String) {
        prefs.prayedLog[key] = set.isEmpty ? nil : set
        // The first tick: the tick tip on the Prayer screen has done its job and never comes back.
        if !set.isEmpty && !prefs.tickTipSeen { prefs.tickTipSeen = true }
        let kept = madeUp.intersection(set)
        prefs.madeUpLog[key] = kept.isEmpty ? nil : kept
        // Keep about a year of history. The threads of the day that drops off stay woven in the rug.
        if prefs.prayedLog.count > 400, let oldest = prefs.prayedLog.keys.min() {
            if !prefs.excusedDays.contains(oldest) {
                let n = (prefs.prayedLog[oldest] ?? []).intersection(Prayer.obligatory).count
                prefs.rugArchived += Double(Rugs.dayThreads(prayed: n, excused: false))
            }
            prefs.prayedLog[oldest] = nil
            prefs.madeUpLog[oldest] = nil
        }
    }

    func isExcused(_ date: Date) -> Bool { isExcused(key: dayKey(date)) }

    /// Marked excused on its own, or inside a pause (from the day it began up to today).
    func isExcused(key: String) -> Bool {
        if prefs.excusedDays.contains(key) { return true }
        guard let since = prefs.trackerPausedSince else { return false }
        return key >= since && key <= dayKey(.now)
    }

    /// How a day went: prayers ticked and whether it was excused.
    func trackerDay(_ key: String) -> (prayed: Int, excused: Bool) {
        ((prefs.prayedLog[key] ?? []).intersection(Prayer.obligatory).count, isExcused(key: key))
    }

    var trackerPaused: Bool { prefs.trackerPausedSince != nil }

    /// How many of this day's prayers were made up.
    func madeUpCount(_ key: String) -> Int {
        (prefs.madeUpLog[key] ?? []).intersection(Prayer.obligatory).count
    }


    // MARK: Fair calendar (Core/Rugs.swift)

    /// Today for the tracker: the phone's clock, but never earlier than a day already seen, so setting the clock back
    /// cannot reopen closed days.
    var trackerToday: String { Rugs.effectiveToday(clock: dayKey(.now), lastSeen: prefs.trackerLastSeen) }

    /// The phone's own calendar day, for the start of the count (the place may not be known yet at launch).
    private var phoneDayKey: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// Sets the first day of the count (install day for a new person, the first tick already made for an existing one),
    /// the day the 5 threads a day cap starts, and remembers the latest day seen. Safe to call any time.
    func ensureTrackerStart() {
        let today = dayKey(.now)
        var changed = false
        if prefs.trackerStart == nil {
            let keys = Array(prefs.prayedLog.keys) + Array(prefs.excusedDays) + Array(prefs.sunnahLog.keys)
            prefs.trackerStart = Rugs.startDay(existingKeys: keys, today: min(today, phoneDayKey))
            changed = true
        }
        if prefs.fairFrom == nil { prefs.fairFrom = min(today, phoneDayKey); changed = true }
        // Remember the latest day seen, but only a day ahead of the clock at most, so one wrong clock cannot lock
        // real days for good. A value far ahead of the clock is dropped.
        let seen = Rugs.nextLastSeen(clock: today, lastSeen: prefs.trackerLastSeen)
        if seen != prefs.trackerLastSeen { prefs.trackerLastSeen = seen; changed = true }
        if changed { prefs.save() }
    }

    /// Where a day sits: before the count, open (today and the 2 before), closed, or in the future.
    func fairState(_ key: String) -> Rugs.DayState {
        let today = trackerToday
        return Rugs.dayState(key, today: today, start: prefs.trackerStart.map { min($0, today) })
    }

    func canEditDay(_ key: String) -> Bool { fairState(key) == .open }

    /// Tick or untick one prayer on a day in the window (the month page's day sheet). Made up keeps its own mark.
    func setPrayer(_ prayer: Prayer, onKey key: String, prayed: Bool, madeUp: Bool = false) {
        guard canEditDay(key) else { return }
        if prayed && !hasStarted(prayer, onKey: key) { return }
        var set = prefs.prayedLog[key] ?? []
        var made = prefs.madeUpLog[key] ?? []
        if prayed { set.insert(prayer); if madeUp { made.insert(prayer) } else { made.remove(prayer) } }
        else { set.remove(prayer); made.remove(prayer) }
        store(set, made, key)
    }

    /// Set or clear a rest day on a day in the window.
    func setRest(onKey key: String, rest: Bool) {
        guard Rugs.canSetRest(fairState(key)), prefs.excusedDays.contains(key) != rest else { return }
        linkWomensDays { $0.toggleExcused(key, isRamadan: isRamadanKey) }
    }

    /// "Made up today": one earlier prayer made up today. Weaves a thread only while today has room (5 at most).
    /// Never shown as missed, never touches the five of today.
    func addMadeUpToday() {
        let key = trackerToday
        guard prefs.trackerEnabled, canEditDay(key) else { return }
        prefs.madeUpToday[key] = min(Prayer.obligatory.count, (prefs.madeUpToday[key] ?? 0) + 1)
    }

    /// Takes one back, for a tap by mistake.
    func removeMadeUpToday() {
        let key = trackerToday
        guard let n = prefs.madeUpToday[key], n > 0 else { return }
        prefs.madeUpToday[key] = n > 1 ? n - 1 : nil
    }

    func madeUpTodayCount(_ key: String) -> Int { prefs.madeUpToday[key] ?? 0 }

    /// Room left in today's rug, so the button can say whether another thread will weave.
    var todayHasRoom: Bool {
        let key = trackerToday
        let d = trackerDay(key)
        return !d.excused && d.prayed + madeUpTodayCount(key) < Rugs.threadsPerDay
    }

    // MARK: Prayer rugs (Core/Rugs.swift, same rules as the web)

    /// The country rugs follow: home if it is set, otherwise where the app is now.
    var rugCountry: String? { prefs.home?.countryCode ?? activePlace?.countryCode }

    func isSunnahDone(_ id: Sunnah.ID, on date: Date) -> Bool {
        prefs.sunnahLog[dayKey(date)]?.contains(id) ?? false
    }

    /// Tick or untick a sunnah. Only offered while the tracker is on. Never touches `prayedLog`.
    func setSunnah(_ id: Sunnah.ID, on date: Date, done: Bool) {
        let key = dayKey(date)
        guard canEditDay(key) else { return }
        var set = prefs.sunnahLog[key] ?? []
        if done { set.insert(id) } else { set.remove(id) }
        prefs.sunnahLog[key] = set.isEmpty ? nil : set
        // Same year of history as the five prayers. The half threads of the day that drops off stay woven.
        if prefs.sunnahLog.count > 400, let oldest = prefs.sunnahLog.keys.min() {
            prefs.rugArchived += Sunnah.dayThreads(done: prefs.sunnahLog[oldest]?.count ?? 0, ramadan: isRamadanKey(oldest))
            prefs.sunnahLog[oldest] = nil
        }
    }

    /// Every thread woven into prayer rugs so far: one per prayer ticked, five for a rest day,
    /// half a thread per sunnah (doubled in Ramadan).
    var rugThreads: Double {
        let today = dayKey(.now)
        var days = Set(prefs.prayedLog.keys).union(prefs.excusedDays).union(prefs.madeUpToday.keys)
        if let since = prefs.trackerPausedSince, since <= today { days.formUnion(Self.days(from: since, to: today)) }
        var perDay: [String: Double] = [:]
        for k in days {
            let d = trackerDay(k)
            perDay[k] = Double(Rugs.dayThreads(prayed: d.prayed + (d.excused ? 0 : madeUpTodayCount(k)), excused: d.excused))
        }
        for (k, ids) in prefs.sunnahLog { perDay[k, default: 0] += Sunnah.dayThreads(done: ids.count, ramadan: isRamadanKey(k)) }
        // A day weaves at most 5 threads in all, from the day the fair calendar began. Older days keep what they wove.
        var total = prefs.rugArchived
        for (k, v) in perDay { total += Rugs.cappedThreads(v, day: k, from: prefs.fairFrom) }
        return total
    }


    // MARK: My rugs: choosing what comes next

    /// The everyday rugs in the usual order for this person's country.
    var rugOrder: [RugInfo] { Rugs.order(RugCatalog.all, country: rugCountry) }

    /// The rug at a position, the person's own choice first.
    func rugAt(_ index: Int) -> RugInfo? {
        Rugs.rug(at: index, order: rugOrder, chosen: prefs.rugChosen, all: RugCatalog.all)
    }

    /// Rugs finished so far, as they were woven.
    var finishedRugs: [RugInfo] {
        Rugs.finishedRugs(count: finishedRugCount, order: rugOrder, chosen: prefs.rugChosen, all: RugCatalog.all)
    }

    /// The rug weaving now.
    var currentRug: RugInfo? { rugAt(finishedRugCount) }

    func isRugOpen(_ rug: RugInfo) -> Bool {
        Rugs.isOpen(rug, home: rugCountry, finished: finishedRugs, order: rugOrder)
    }

    /// Everyday rugs not yet finished and open to pick, apart from the one weaving now.
    var pickableRugs: [RugInfo] {
        let done = Set(finishedRugs.map(\.id))
        return rugOrder.filter { !done.contains($0.id) && $0.id != currentRug?.id && isRugOpen($0) }
    }

    /// The rug picked to come after the one weaving now, if any.
    var nextChosenRug: RugInfo? {
        let i = finishedRugCount + 1
        guard prefs.rugChosen.count > i else { return nil }
        return rugAt(i)
    }

    /// Pick the rug that comes after the one weaving now. The rug weaving now never changes, so threads woven stay put.
    var canChooseRug: Bool { true }

    func chooseRug(_ id: String) {
        guard let r = RugCatalog.all.first(where: { $0.id == id && !$0.ramadan }), isRugOpen(r),
              r.id != currentRug?.id, !finishedRugs.contains(r) else { return }
        prefs.rugChosen = Rugs.choosing(id, at: finishedRugCount + 1, order: rugOrder, chosen: prefs.rugChosen, all: RugCatalog.all)
    }

    func surpriseRug() {
        guard canChooseRug,
              let r = Rugs.surprise(open: rugOrder.filter { isRugOpen($0) }, finished: finishedRugs, current: currentRug, pick: { Int.random(in: 0..<$0) })
        else { return }
        chooseRug(r.id)
    }

    /// Everyday rugs finished so far.
    var finishedRugCount: Int { Rugs.progress(totalThreads: rugThreads).finished }

    /// Notices a rug that has just been finished and records it for the share card. The first time it runs,
    /// rugs finished earlier are set aside quietly so an old rug is never offered.
    func detectShareMoments(now: Date = .now) {
        let finished = finishedRugCount
        let t = now.timeIntervalSince1970
        let updated = ShareNudges.record(prefs.shareNudges, finished: finished, baselined: prefs.shareBaselined, now: t) { [self] n in
            rugAt(n - 1)?.id
        }
        if updated != prefs.shareNudges { prefs.shareNudges = updated }
        if !prefs.shareBaselined { prefs.shareBaselined = true }
    }

    /// A random headline and question for one share, never the same pair as last time.
    func nextSharePair() -> SharePair {
        let pair = SharePair.next(after: prefs.shareLastPair) { Int.random(in: 0..<$0) }
        prefs.shareLastPair = pair.key
        return pair
    }

    /// This Ramadan's rug: how many days count, whether the pick can still change, and what is picked or earned.
    /// Nil outside the stretch from mid Syaaban to the first days of Syawal.
    var ramadanRug: Rugs.RamadanState? {
        let s = season(at: .now)
        if s.phase == .none || (s.phase == .syawal && (s.syawalDay ?? 99) > 7) { return nil }
        // Walk to 1 Ramadan from anywhere in Syaaban to Syawal, then to its last day.
        var g = civil(.now)
        var h = hijri(of: g)
        var steps = 0
        while !(h.month == 9 && h.day == 1) && steps < 80 {
            g = g.adding(h.month >= 10 || (h.month == 9 && h.day > 1) ? -1 : 1)
            h = hijri(of: g)
            steps += 1
        }
        var days: [String] = []
        while hijri(of: g).month == 9 && days.count < 30 { days.append(g.key); g = g.adding(1) }
        guard let lastDay = days.last else { return nil }
        let today = dayKey(.now)
        let year = String(s.hijri.year)
        let locked = (s.phase != .syaaban && s.phase != .ramadan) ? true : (s.nightTonight ?? 0) >= Rugs.ramadanPickLockNight
        var counted = 0
        for k in days where k <= today {
            let d = trackerDay(k)
            if Rugs.ramadanDayCounts(prayed: d.prayed, excused: d.excused) { counted += 1 }
        }
        return Rugs.RamadanState(year: year, counted: counted, required: Rugs.ramadanRequiredDays, lastDay: lastDay,
                                 ended: today >= lastDay, canPick: !locked,
                                 pick: prefs.ramadanPicks[year], earned: prefs.ramadanEarned[year])
    }

    func pickRamadanRug(_ rugID: String) {
        guard Rugs.ramadanEarningEnabled, let r = ramadanRug, r.canPick, r.earned == nil else { return }
        prefs.ramadanPicks[r.year] = rugID
    }

    /// On the last day of Ramadan, the picked rug is added to the collection if enough days counted. Safe to call any time.
    func settleRamadanRug() {
        guard Rugs.ramadanEarningEnabled, let r = ramadanRug, let grant = Rugs.ramadanGrant(r) else { return }
        prefs.ramadanEarned[r.year] = grant
    }

    /// Pause for haid, nifas or illness: today and every day until it's ended
    /// count as excused, so the streak waits.
    /// In Ramadan the paused days read as "Period" in the fast record too.
    func pauseTracker(_ date: Date = .now) { linkWomensDays { $0.pause(today: dayKey(date)) } }

    /// End the pause: the paused days are kept as excused days, today included,
    /// and as "Period" fasts in Ramadan.
    func endTrackerPause(_ date: Date = .now) {
        guard prefs.trackerPausedSince != nil else { return }
        let today = dayKey(date)
        linkWomensDays { $0.endPause(today: today, isRamadan: isRamadanKey) }
        prefs.restEndedAt = today
    }

    /// The fast record and the tracker pause kept in step (Core/WomensDays.swift).
    private func linkWomensDays(_ change: (inout WomensDays) -> Void) {
        var w = WomensDays(fastLog: prefs.fastLog, excusedDays: prefs.excusedDays, trackerPausedSince: prefs.trackerPausedSince)
        change(&w)
        if w.fastLog != prefs.fastLog { prefs.fastLog = w.fastLog }
        if w.excusedDays != prefs.excusedDays { prefs.excusedDays = w.excusedDays }
        if w.trackerPausedSince != prefs.trackerPausedSince { prefs.trackerPausedSince = w.trackerPausedSince }
    }

    /// Is this "yyyy-MM-dd" a Ramadan day for this community.
    func isRamadanKey(_ key: String) -> Bool { CivilDay(key).map { hijri(of: $0).month == 9 } ?? false }

    /// Every "yyyy-MM-dd" from `from` to `to`, both included (at most a year).
    nonisolated static func days(from: String, to: String) -> [String] {
        let parts = from.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return [] }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        guard let start = cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return [] }
        var out: [String] = []
        for i in 0..<366 {
            let c = cal.dateComponents([.year, .month, .day], from: cal.date(byAdding: .day, value: i, to: start)!)
            let key = String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
            if key > to { break }
            out.append(key)
        }
        return out
    }

    /// "Just today": in Ramadan it marks that fast "Period" too, and again undoes both.
    func toggleExcused(_ date: Date) {
        let key = dayKey(date)
        // A rest day can only be set inside the window or from today on, never far back.
        guard Rugs.canSetRest(fairState(key)) else { return }
        linkWomensDays { $0.toggleExcused(key, isRamadan: isRamadanKey) }
    }

    /// Consecutive days with all five prayers marked (or excused). Today counts
    /// once complete; an unfinished today doesn't break the streak.
    var streak: Int {
        var count = 0
        var date = Date.now
        for i in 0..<400 {
            let key = dayKey(date)
            let complete = isExcused(key: key) || (prefs.prayedLog[key]?.count ?? 0) >= Prayer.obligatory.count
            if complete { count += 1 } else if i > 0 { break }
            date = noon(date, plus: -1)
        }
        return count
    }

    // MARK: Lifecycle

    func preferencesChanged(from old: Preferences) {
        prefs.save()
        if prefs.followTravel != old.followTravel { location.setFollowing(prefs.followTravel) }
        // Ticking a prayer in the tracker shouldn't reschedule every alarm.
        var a = prefs, b = old
        a.prayedLog = [:]; b.prayedLog = [:]
        a.excusedDays = []; b.excusedDays = []
        a.trackerPausedSince = nil; b.trackerPausedSince = nil
        a.madeUpLog = [:]; b.madeUpLog = [:]
        a.rugArchived = 0; b.rugArchived = 0
        a.sunnahLog = [:]; b.sunnahLog = [:]
        a.showSunnah = true; b.showSunnah = true
        a.showNowPill = true; b.showNowPill = true
        a.ramadanPicks = [:]; b.ramadanPicks = [:]
        a.ramadanEarned = [:]; b.ramadanEarned = [:]
        a.trackerStart = nil; b.trackerStart = nil
        a.trackerLastSeen = nil; b.trackerLastSeen = nil
        a.fairFrom = nil; b.fairFrom = nil
        a.madeUpToday = [:]; b.madeUpToday = [:]
        a.rugChosen = []; b.rugChosen = []
        a.shareNudges = [:]; b.shareNudges = [:]
        a.shareBaselined = false; b.shareBaselined = false
        a.shareLastPromptAt = 0; b.shareLastPromptAt = 0
        a.shareLastPair = nil; b.shareLastPair = nil
        a.shareActiveID = nil; b.shareActiveID = nil
        a.hiddenHadith = []; b.hiddenHadith = []
        a.fastLog = [:]; b.fastLog = [:]
        a.fastOwed = []; b.fastOwed = []
        a.fastMadeUp = 0; b.fastMadeUp = 0
        a.restEndedAt = nil; b.restEndedAt = nil
        a.restReason = ""; b.restReason = ""
        a.tarawihLog = []; b.tarawihLog = []
        a.tarawihRakaat = nil; b.tarawihRakaat = nil
        a.quranLog = []; b.quranLog = []
        a.zakatPaid = []; b.zakatPaid = []
        a.kaabaJourneys = []; b.kaabaJourneys = []
        guard a != b else {
            // ...unless a nudge is waiting on that tick (or the pause) to be dropped.
            // Starting or ending rest days changes which alerts are quiet.
            if (prefs.trackerEnabled && prefs.windowNudge) || prefs.trackerPausedSince != old.trackerPausedSince { scheduleNotifications() }
            return
        }
        refreshOfficialTimetable()
        scheduleNotifications()
    }

    /// Adds ticks made on your other devices (through your own iCloud Keychain). Never removes any.
    private func pullSharedTracker() {
        let read = TrackerSync.read()
        guard read.readable else { return }          // locked or unreadable: try again next time
        defer { TrackerSync.markPulled() }
        guard let found = read.record else { return }
        let local = prefs.trackerRecord
        // A full year already held here: older days from another device were woven into the rug already.
        let shared = found.dropping(prayedBefore: prefs.prayedLog.count >= 399 ? prefs.prayedLog.keys.min() : nil,
                                    sunnahBefore: prefs.sunnahLog.count >= 399 ? prefs.sunnahLog.keys.min() : nil)
        let merged = local.merged(with: shared)
        if merged != local { prefs.apply(merged) }
    }

    func appBecameActive() {
        pullSharedTracker()
        Task { await refreshNotificationStatus() }
        location.refresh()
        refreshOfficialTimetable()
        Task { await mosques.refreshIfStale() }
        Task {
            let h = hijri(of: .now)
            // Around the evening the moon is looked for, look every 10 minutes (the card waits on the phone).
            await hijriCalendar.refreshIfStale(soon: (h.month == 8 || h.month == 9) && h.day >= 28)
            #if !targetEnvironment(macCatalyst)
            MoonFollow.sync(hijriCalendar.dataset)
            #endif
        }
        scheduleNotifications()
        countOpen()
        countOpenDay()
    }

    /// Counts separate days the app was opened, on this phone only (for the review line and star box).
    private func countOpenDay() {
        guard prefs.hasOnboarded, !Self.isDemo else { return }
        let c = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        let key = "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
        guard prefs.lastOpenDay != key else { return }
        prefs.lastOpenDay = key
        prefs.openDayCount += 1
    }

    /// A calm moment for a review line or Apple's star box: today, after `days` days of
    /// use, not within 15 minutes before a prayer or 15 minutes after one began.
    func isCalmForReview(at now: Date, days: Int) -> Bool {
        guard prefs.openDayCount >= days else { return false }
        if let n = next(after: now), n.time.timeIntervalSince(now) < 15 * 60 { return false }
        if let c = current(at: now), now.timeIntervalSince(c.time) < 15 * 60 { return false }
        return true
    }

    /// Anonymous count of this open, a few seconds in so the GPS place has usually arrived.
    private func countOpen() {
        guard prefs.shareUsage, prefs.hasOnboarded, !Self.isDemo else { return }
        Task {
            try? await Task.sleep(for: .seconds(8))
            guard prefs.shareUsage else { return }
            UsageCounter.countOpen(place: activePlace)
        }
    }

    private var usageOn: Bool { prefs.shareUsage && prefs.hasOnboarded && !Self.isDemo }

    /// Minutes on screen, opens and screens used today, sent as one summary the next day.
    func usageVisible(_ visible: Bool) {
        guard usageOn else { if !visible { UsageCounter.tallyStop() }; return }
        if visible {
            UsageCounter.tallyStart(place: activePlace, settings: UsageCounter.settingsPayload(prefs, widgets: UsageCounter.widgetCount, languageInUse: appWordsLang.rawValue))
            UsageCounter.refreshWidgetCount()
            usageScreen(selectedTab)
        } else {
            UsageCounter.tallyStop()
        }
    }

    /// Something done today worth counting (Qibla compass on, a Falak tool opened). Checks Settings first.
    func usageAction(_ action: String) {
        guard usageOn else { return }
        UsageCounter.tallyAction(action)
    }

    func usageScreen(_ tab: Tab) {
        guard usageOn else { return }
        switch tab {
        case .today: UsageCounter.tallyScreen("prayer")
        case .qibla: UsageCounter.tallyScreen("qibla")
        case .falak: UsageCounter.tallyScreen("falak")
        case .nearby: UsageCounter.tallyScreen("masjid")
        case .settings: UsageCounter.tallyScreen("settings")
        case .journey, .wakeup: break
        }
    }

    /// Anonymous count of a Barakah Picks card seen (once a day) or tapped (docs/community-cards.md).
    func countCard(_ event: UsageCounter.CardEvent, card: CommunityCard, placement: String) {
        guard prefs.shareUsage, !Self.isDemo else { return }
        UsageCounter.countCard(event, card: card, placement: placement, place: activePlace)
    }

    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-demo") || $0 == "-widget-preview" } }

    /// Called when GPS moves. Reverse-geocodes when online; falls back to the
    /// phone's time zone for the country when offline, so times still appear.
    func handle(location newLocation: CLLocation) {
        let forced = forceNextFix
        forceNextFix = false
        if !forced, let last = lastGeocoded, newLocation.distance(from: last) < 1_000, gpsPlace != nil { return }
        lastGeocoded = newLocation
        let coords = Coordinates(latitude: newLocation.coordinate.latitude, longitude: newLocation.coordinate.longitude)

        // Show times immediately with an offline guess, then refine.
        let tz = TimeZone.current
        let guessCode = AsiaRegions.countryCode(forTimeZone: tz.identifier)
        let offline = Place(name: "Current location", region: nil, countryCode: guessCode,
                            countryName: AsiaRegions.profile(for: guessCode)?.name,
                            timeZoneID: tz.identifier, coordinates: coords)
        if gpsPlace == nil || !(gpsPlace!.isNear(offline)) { adopt(gps: offline) }

        isResolvingPlace = true
        geocoder.cancelGeocode()
        geocoder.reverseGeocodeLocation(newLocation) { [weak self] placemarks, error in
            Task { @MainActor in
                guard let self else { return }
                self.isResolvingPlace = false
                guard let mark = placemarks?.first else {
                    // A newer lookup replaced this one. It will report for itself.
                    if (error as? CLError)?.code == .geocodeCanceled { return }
                    if self.backgroundMovePending { EventLog.record(.moveLookupFailed) }
                    // Weak roaming data can fail the name lookup. Try once more a few seconds later,
                    // only while iOS still lets the app run and the fix is fresh.
                    if self.backgroundMovePending, let fix = self.lastBackgroundFix {
                        if !self.backgroundLookupRetried, fix.timestamp.timeIntervalSinceNow > -120 {
                            self.backgroundLookupRetried = true
                            let task = UIApplication.shared.beginBackgroundTask(withName: "travel-lookup-retry")
                            try? await Task.sleep(for: .seconds(8))
                            if self.backgroundMovePending, UIApplication.shared.applicationState != .active {
                                self.forceNextFix = true
                                self.handle(location: fix)
                            } else if UIApplication.shared.applicationState == .active {
                                self.backgroundMovePending = false
                                self.endBackgroundMoveTask()
                            }
                            if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
                        } else {
                            self.backgroundMovePending = false
                            self.endBackgroundMoveTask()
                        }
                    }
                    return
                }
                let place = Self.place(mark, at: coords)
                self.adopt(gps: place)
                self.finishBackgroundMove(at: place)
            }
        }
    }

    var placeNameMissing: Bool { prefs.useGPS && gpsPlace?.name == "Current location" }

    /// The last move was saved without its town's name. Looks it up once more, for the background refresh.
    /// Not held back by an older lookup: iPhone may have stopped the app in the middle of it.
    func retryPlaceName() async {
        guard !Self.isDemo, prefs.useGPS, let spot = gpsPlace, spot.name == "Current location" else { return }
        let here = CLLocation(latitude: spot.coordinates.latitude, longitude: spot.coordinates.longitude)
        guard let mark = try? await CLGeocoder().reverseGeocodeLocation(here).first,
              gpsPlace?.name == "Current location", gpsPlace?.coordinates == spot.coordinates else { return }
        adopt(gps: Self.place(mark, at: spot.coordinates))
    }

    private static func place(_ mark: CLPlacemark, at coords: Coordinates) -> Place {
        let code = mark.isoCountryCode
        return Place(
            name: mark.subLocality ?? mark.locality ?? mark.administrativeArea ?? mark.country ?? "Current location",
            region: mark.subLocality != nil ? mark.locality : mark.administrativeArea,
            countryCode: code,
            countryName: AsiaRegions.profile(for: code)?.name ?? mark.country,
            timeZoneID: (mark.timeZone ?? .current).identifier,
            coordinates: coords,
            district: mark.subAdministrativeArea)
    }

    private func adopt(gps place: Place) {
        gpsPlace = place
        if !Self.isDemo { Self.saveLastGPSPlace(place) }
        if prefs.useGPS { arrived(at: place) }
        refreshOfficialTimetable()
    }

    /// "Check my location again" and pull down to refresh: ask afresh, not from a saved answer.
    func recheckLocation() {
        guard !Self.isDemo else { return }
        if location.isDenied { return }
        if !location.isAuthorized { location.requestPermission(); return }
        forceNextFix = true
        location.requestFresh()
    }

    func dismissCityNotice() { cityNotice = nil }

    /// One quiet line when the city changes, also inside the same country.
    private func noticeCityChange(_ place: Place) {
        guard place.name != "Current location" else { return }
        let before = noticeBase
        noticeBase = place
        guard let before, before.name != "Current location" else { return }
        if before.name == place.name, Geo.distanceKm(before.coordinates, place.coordinates) < 10 { return }
        cityNotice = place.name
    }

    /// Does the local authority publish today's Hijri date? Then there is nothing to correct by hand.
    func hijriIsPublished(_ date: Date) -> Bool {
        Season.publishedHijri(civil(date), starts: hijriCalendar.dataset.monthStarts, authority: communityAuthority) != nil
    }

    func choose(manual place: Place) {
        noticeBase = place
        cityNotice = nil
        prefs.manualPlace = place
        prefs.useGPS = false
        if !prefs.savedPlaces.contains(where: { $0.isNear(place) }) {
            prefs.savedPlaces.insert(place, at: 0)
        }
        arrived(at: place)
    }

    func useGPS() {
        prefs.useGPS = true
        location.requestPermission()
        location.refresh()
        if let gpsPlace { arrived(at: gpsPlace) }
    }

    enum SpotAsk { case idle, asking, failed }
    /// "Use my location" on the Qibla screen: waiting for a fix, or none came.
    private(set) var spotAsk = SpotAsk.idle

    /// "Use my location" on the Qibla screen near the Kaaba. The picked place stays in use until a precise fix is
    /// here: an older saved place could be another country, and would change the prayer times and alerts.
    /// The Qibla screen keeps the precise fixes coming while this waits.
    func useExactSpot() {
        guard !Self.isDemo, spotAsk != .asking, !location.isDenied else { return }
        spotAsk = .asking
        let picked = prefs.manualPlace, wasGPS = prefs.useGPS
        if !wasGPS { location.forgetSpot() }
        Task { @MainActor in
            if !location.isAuthorized { location.requestPermission() }
            while location.authorization == .notDetermined { try? await Task.sleep(for: .milliseconds(300)) }
            guard location.isAuthorized else { spotAsk = .idle; return }
            let asked = Date()
            while asked.timeIntervalSinceNow > -20 {
                // Another place was picked while waiting. That choice wins.
                guard prefs.useGPS == wasGPS, prefs.manualPlace == picked else { spotAsk = .idle; return }
                // A rough fix can be across a border, so wait for a good one.
                if let fix = location.spot, fix.horizontalAccuracy < 1000, fix.timestamp > asked.addingTimeInterval(-5) {
                    spotAsk = .idle
                    if !prefs.useGPS {
                        forceNextFix = true
                        handle(location: fix)
                        prefs.useGPS = true
                        if let gpsPlace { arrived(at: gpsPlace) }
                    }
                    return
                }
                try? await Task.sleep(for: .milliseconds(300))
            }
            spotAsk = .failed
        }
    }

    /// Home, picked by the user. Also counts as saying "this is home".
    func setHome(_ place: Place) {
        var p = prefs
        p.home = place
        p.homeConfirmed = true
        prefs = p
    }

    /// "Yes, this is home" for the home the app guessed.
    func confirmHome() { prefs.homeConfirmed = true }

    private func restartStay(_ p: inout Preferences, at place: Place) {
        p.arrivedAt = .now
        p.stayFrom = place.coordinates
        p.musafirChipDismissed = false
        p.stayLonger = false
        p.wasTraveller = false
    }

    /// "Start a new journey from here": the stay count starts again where you are now. Home does not change.
    func startNewJourney() {
        guard let place = activePlace else { return }
        var p = prefs
        restartStay(&p, at: place)
        prefs = p
    }

    /// Travel mode: notice a new country, remember when we got here, show the welcome card.
    private func arrived(at place: Place) {
        noticeCityChange(place)
        var p = prefs
        if p.home == nil, place.countryCode != nil, place.name != "Current location" { p.home = place }
        if let code = place.countryCode, code != p.lastCountryCode {
            let isFirstEver = p.lastCountryCode == nil
            p.lastCountryCode = code
            p.arrivedAt = .now
            p.stayFrom = place.coordinates
            p.musafirChipDismissed = false
            p.stayLonger = false
            p.wasTraveller = false
            p.arrivalBannerDismissed = isFirstEver
            p.trip.insert(TripStop(countryCode: code, countryName: place.countryName ?? code,
                                   placeName: place.name, arrived: .now), at: 0)
            if p.trip.count > 30 { p.trip.removeLast(p.trip.count - 30) }
        } else if p.arrivedAt != nil, place.name != "Current location" {
            // Same country. Remember where this stay began, and start a new count after a trip of the travel distance (Makkah to Taif).
            if let from = p.stayFrom {
                if Musafir.startsNewStay(home: p.home?.coordinates, stayFrom: from, current: place.coordinates, rules: musafirRules) {
                    restartStay(&p, at: place)
                }
            } else {
                p.stayFrom = place.coordinates
            }
        }
        prefs = p
        askKaabaStop(place)
        checkWelcomeHome()
        // Fetch this area's masjid list now, while there's signal, so the
        // Masjid tab works at once (and offline) later. Tiny, and only once a week.
        if !Self.isDemo {
            let coordinates = place.coordinates, country = place.countryCode
            Task { _ = await MasjidList.shared.download(near: coordinates, country: country) }
        }
        refreshOfficialTimetable()
        scheduleNotifications()
    }

    // MARK: Journey to the Kaaba (Core/KaabaJourney.swift). Stays on this phone until it is shared.

    /// The journey under way, if any.
    var kaabaJourney: Kaaba.Journey? { prefs.kaabaJourneys.first { $0.isActive } }

    private func replaceKaaba(_ j: Kaaba.Journey) {
        prefs.kaabaJourneys = prefs.kaabaJourneys.map { $0.id == j.id ? j : $0 }
    }

    /// Start from where the phone is now. Only one journey runs at a time; keeps the last 20.
    func startKaabaJourney(_ kind: Kaaba.Kind) {
        guard let here = activePlace, kaabaJourney == nil else { return }
        kaabaAsk = nil
        prefs.kaabaJourneys = Array(([Kaaba.start(kind, from: Kaaba.Here(here), now: Kaaba.millis(.now))] + prefs.kaabaJourneys).prefix(20))
    }

    /// "I'm here": marks the place the app asked about, else where the phone is now.
    func markKaabaHere() {
        guard let j = kaabaJourney, let here = kaabaAsk ?? activePlace else { return }
        kaabaAsk = nil
        replaceKaaba(Kaaba.markHere(j, Kaaba.Here(here), now: Kaaba.millis(.now)))
    }

    /// "Not now" on the question: not asked again in this country.
    func dismissKaabaAsk() {
        let code = kaabaAsk?.countryCode
        kaabaAsk = nil
        if let j = kaabaJourney { replaceKaaba(Kaaba.markAsked(j, code)) }
    }

    /// Takes back the last stop (never the first), on the journey under way or the latest one.
    func undoKaabaStop() {
        guard let j = kaabaJourney ?? prefs.kaabaJourneys.first else { return }
        replaceKaaba(Kaaba.undoLast(j))
    }

    func endKaabaJourney() {
        guard var j = kaabaJourney else { return }
        j.doneAt = Kaaba.millis(.now)
        replaceKaaba(j)
    }

    func deleteKaabaJourney(_ id: String) {
        prefs.kaabaJourneys.removeAll { $0.id == id }
    }

    private func askKaabaStop(_ place: Place?) {
        guard let place, place.name != "Current location" else { return }
        // Back home, or the journey went quiet: end it so it never asks again.
        if Kaaba.shouldEnd(kaabaJourney, Kaaba.Here(place), now: Kaaba.millis(.now)) { endKaabaJourney(); kaabaAsk = nil; return }
        guard Kaaba.shouldAsk(kaabaJourney, Kaaba.Here(place)) else { return }
        kaabaAsk = place
    }

    /// The concession (shorten and join) can still hold at this time.
    private func concessionHolds(at time: Date) -> Bool {
        guard prefs.musafirEnabled, !prefs.stayLonger, let status = musafirStatus, status.isTraveller,
              let arrived = prefs.arrivedAt, let last = Musafir.lastDay(arrivedAt: arrived, rules: musafirRules) else { return false }
        return time < Calendar.current.date(byAdding: .day, value: 1, to: last) ?? last
    }

    /// The short traveller line on a Zohor, Asar or Isyak alert, only while the concession can still hold at that time.
    private func travellerAlertLine(_ prayer: Prayer, at time: Date) -> String? {
        guard concessionHolds(at: time) else { return nil }
        guard let line = Musafir.alertLine(for: prayer, rules: musafirRules, naming: naming) else { return nil }
        // Not chosen yet: ask once more, in the same alert, how they join.
        if prefs.joinChoice == .none, asrSchool != .hanafi { return line + " " + W("notify.joinChoose") }
        return line
    }

    /// What a joined pair does to one prayer's alert, once the traveller has chosen.
    enum JoinKind { case early, niat, drop, later }

    /// Early: one "joined early" alert at the first prayer, none at the second. Later: a "make your niat to delay"
    /// alert at the first prayer, then the "pray both now" alert at the second. Friday Zohor and Maghrib and Isyak in
    /// Ramadan keep their own alert. The "time is running out" reminder for the last prayer is never dropped, so a
    /// prayer is not missed by mistake.
    private func joinPlan(_ prayer: Prayer, at time: Date) -> JoinKind? {
        guard prefs.joinChoice != .none, asrSchool != .hanafi, concessionHolds(at: time) else { return nil }
        guard prayer == .dhuhr || prayer == .asr || prayer == .maghrib || prayer == .isha else { return nil }
        // Friday Zohor is the Jumaat alert's day: never changed here.
        if prayer == .dhuhr, isFriday(time) { return nil }
        if prayer == .maghrib || prayer == .isha, isRamadanDay(time) { return nil }
        let isFirst = prayer == .dhuhr || prayer == .maghrib
        let early = prefs.joinChoice == .early
        if isFirst { return early ? .early : .niat }
        return early ? .drop : .later
    }

    /// The words for a joined alert, or nil when it cannot be worked out. `second end` is when the second prayer's time ends.
    private func joinAlertBody(_ kind: JoinKind, prayer: Prayer, pd: PrayerDay, at time: Date) -> String? {
        let pair: (first: Prayer, second: Prayer) = (prayer == .dhuhr || prayer == .asr) ? (.dhuhr, .asr) : (.maghrib, .isha)
        let firstEnd = pair.first == .dhuhr ? pd.time(.asr) : pd.time(.isha)
        let args: [String: CustomStringConvertible] = ["first": pair.first.name(naming), "second": pair.second.name(naming)]
        if kind == .niat {
            var a = args; a["end"] = formatted(firstEnd)
            return W("notify.joinNiat", a)
        }
        let secondEnd: Date?
        if pair.second == .asr { secondEnd = pd.time(.maghrib) }
        else { secondEnd = day(containing: pd.time(.dhuhr).addingTimeInterval(86_400))?.time(.fajr) }
        guard let end = secondEnd else { return nil }
        var a = args
        a["end"] = formatted(end)
        a["n"] = max(1, Int((end.timeIntervalSince(time) / 60).rounded()))
        return W(kind == .early ? "notify.joinEarly" : "notify.joinLater", a)
    }

    /// A traveller who is back within the travel distance of home hears it once: pray in full again.
    private func checkWelcomeHome() {
        guard !Self.isDemo, prefs.musafirEnabled, let status = musafirStatus else { return }
        if status.isTraveller { prefs.wasTraveller = true; return }
        guard prefs.wasTraveller else { return }
        switch status {
        case .home, .nearby: break
        default: return
        }
        prefs.wasTraveller = false
        let content = UNMutableNotificationContent()
        content.title = W("journey.homeAgainTitle")
        content.body = W("journey.homeAgainBody", ["km": Int(musafirRules.thresholdKm)])
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "travel-home-again", content: content, trigger: nil))
    }

    // MARK: Ramadan and Syawal

    /// The local calendar day containing `date`.
    func civil(_ date: Date) -> CivilDay { CivilDay(date, timeZone: timeZone) }

    /// The long summer days note: its key when today's Fajr and Isha come from a high
    /// latitude rule (twilight lasts all night) and the note for this place and summer
    /// hasn't been closed. Only for calculated times; an official timetable sets its own.
    func longDaysNote(_ now: Date) -> String? {
        guard let place = activePlace, officialSource == nil else { return nil }
        let d = civil(now)
        let c = place.coordinates
        guard LongDays.twilightLastsAllNight(year: d.year, month: d.month, day: d.day, latitude: c.latitude, method: method) else { return nil }
        let key = LongDays.key(year: d.year, month: d.month, latitude: c.latitude, longitude: c.longitude, countryCode: place.countryCode)
        return prefs.longDaysClosed.contains(key) ? nil : key
    }

    /// The 1 Rajab dua note: its key (one per Hijri year) on 1 Rajab, unless it was closed.
    func rajabNote(_ now: Date) -> String? {
        let h = hijri(of: now)
        guard h.month == 7, h.day == 1 else { return nil }
        let key = "rajab-\(h.year)"
        return prefs.longDaysClosed.contains(key) ? nil : key
    }

    func closeLongDaysNote(_ key: String) {
        prefs.longDaysClosed = Array((prefs.longDaysClosed.filter { $0 != key } + [key]).suffix(30))
    }

    // MARK: Time labels and travel notice (same rules as the web app)

    /// Whether "Match my masjid" applies here: only where the times are worked out on the phone.
    var nudgeAvailable: Bool {
        guard let place = activePlace, officialSource == nil else { return false }
        if isMethodAutomatic, let mosque = mosques.profile(near: place.coordinates), mosque.method != nil { return false }
        return Nudge.allowed(TimeKind.of(grade: method.id == "ummalqura" ? .official : .calculated, hasOfficialTimetable: false, method: method))
    }

    /// What kind of time a day's times are: published timetable, formula, masjid timetable or calculated.
    func timeKind(_ day: PrayerDay) -> TimeKind {
        TimeKind.of(grade: day.grade, hasOfficialTimetable: day.grade == .official && day.officialSource != nil, method: method)
    }

    /// A method pinned in Settings and used in another country: the country the times still follow.
    var awayFromSourceCountry: CountryProfile? {
        TimeKind.awayFromMethodCountry(pinned: !isMethodAutomatic, method: method, placeCountry: activePlace?.countryCode)
    }

    /// The note for a pinned method used abroad, unless it was closed for this method and country.
    func sourceAwayNote() -> (key: String, country: String, method: String)? {
        guard let away = awayFromSourceCountry, let here = activePlace?.countryCode, !here.isEmpty else { return nil }
        let key = "\(method.id)>\(here.uppercased())"
        return prefs.sourceAwayClosed.contains(key) ? nil : (key, away.name, method.name)
    }

    func closeSourceAwayNote(_ key: String) {
        prefs.sourceAwayClosed = Array((prefs.sourceAwayClosed.filter { $0 != key } + [key]).suffix(30))
    }

    /// "Follow where I am": let the app pick the method for the country you are in.
    func followWhereIAm() { prefs.methodOverrideID = nil }

    var isSeasonPreview: Bool { prefs.seasonPreview != .off }

    /// Days the tester's "Try Ramadan" moves the calendar by (0 when off).
    var seasonShift: Int {
        let today = civil(.now)
        if let cached = shiftCache, cached.key == "\(today.key)-\(prefs.seasonPreview.rawValue)" { return cached.shift }
        let shift = Season.previewShift(today: today, preview: prefs.seasonPreview)
        shiftCache = ("\(today.key)-\(prefs.seasonPreview.rawValue)", shift)
        return shift
    }
    @ObservationIgnored private var shiftCache: (key: String, shift: Int)?

    /// The Hijri date of a civil day as this community counts it (Core/Season.swift).
    func hijri(of g: CivilDay) -> Hijri.HijriDate {
        if isSeasonPreview { return Season.baseHijri(g.adding(seasonShift)) }
        return Season.communityHijri(g, adjustment: prefs.hijriAdjustment, announcements: hijriCalendar.dataset.announcements,
                                     authority: communityAuthority, monthStarts: hijriCalendar.dataset.monthStarts)
    }

    func hijri(of date: Date) -> Hijri.HijriDate { hijri(of: civil(date)) }

    func hijriLabel(_ date: Date) -> String {
        let h = hijri(of: date)
        let name = naming.hijriMonths[max(0, min(11, h.month - 1))]
        let shown = naming.isRightToLeft ? "\u{2068}" + name + "\u{2069}" : name
        return "\(h.day) \(shown) \(h.year)"
    }

    func isRamadanDay(_ date: Date) -> Bool { hijri(of: date).month == 9 }

    /// Ramadan on this day, and the user's authority has announced it (or published its calendar for it). The fun Ramadan lines wait for this.
    func isRamadanConfirmed(_ date: Date) -> Bool {
        guard isRamadanDay(date) else { return false }
        if isSeasonPreview { return true }
        let g = civil(date)
        let data = hijriCalendar.dataset
        if Season.publishedHijri(g, starts: data.monthStarts, authority: communityAuthority)?.month == 9 { return true }
        return Season.authorityDate(data.announcements, authority: communityAuthority, event: .ramadan, hijriYear: hijri(of: g).year)?.announced == true
    }

    func season(at date: Date) -> Season.Info {
        let h = hijri(of: date)
        var next: (event: HijriEvent, day: CivilDay, announced: Bool)?
        if !isSeasonPreview, h.day >= 27, h.month == 8 || h.month == 9 {
            let event: HijriEvent = h.month == 8 ? .ramadan : .syawal
            if let d = Season.authorityDate(hijriCalendar.dataset.announcements, authority: communityAuthority, event: event, hijriYear: h.year),
               civil(date).days(to: d.day) >= 0 {
                next = (event, d.day, d.announced)
            }
        }
        return Season.info(h, nextStart: next)
    }

    func day(of g: CivilDay) -> PrayerDay? { day(containing: g.noon(in: timeZone)) }

    /// Imsak: 10 minutes before Subuh, as MUIS, JAKIM and Kemenag publish it.
    func imsak(_ day: PrayerDay) -> Date { day.fajrAsCalculated.addingTimeInterval(-600) }

    enum FastingMomentKind { case imsak, berbuka }
    /// Where today's fast is: before Imsak (Sahur), until Maghrib (Fasting), then Iftar. Nil outside a Ramadan day.
    func fastingStep(_ now: Date) -> FastingStep? {
        guard let today = day(containing: now), isRamadanDay(now) else { return nil }
        if now < imsak(today) { return .sahur }
        return now < today.time(.maghrib) ? .fasting : .iftar
    }

    /// In Ramadan, the moment to count down to: Imsak before dawn, Berbuka after it,
    /// then tomorrow's Imsak (if tomorrow is a fast).
    func fastingMoment(_ now: Date) -> (kind: FastingMomentKind, time: Date)? {
        guard let today = day(containing: now) else { return nil }
        if isRamadanDay(now) {
            if now < imsak(today) { return (.imsak, imsak(today)) }
            if now < today.time(.maghrib) { return (.berbuka, today.time(.maghrib)) }
        }
        if let tomorrow = day(containing: noon(now, plus: 1)), isRamadanDay(tomorrow.time(.dhuhr)) {
            return (.imsak, imsak(tomorrow))
        }
        return nil
    }

    /// Every civil day of a Hijri month for this community, from the 1st.
    func monthDays(hijriYear: Int, month: Int) -> [CivilDay] {
        guard let est = Season.gregorian(hijriYear: hijriYear, month: month, day: 1) else { return [] }
        let guess = est.adding(isSeasonPreview ? -seasonShift : 0)
        var first: CivilDay?
        for delta in [0, 1, -1, 2, -2, 3, -3] {
            let d = guess.adding(delta), h = hijri(of: d)
            if h.year == hijriYear && h.month == month && h.day == 1 { first = d; break }
        }
        guard let first else { return [] }
        var out: [CivilDay] = []
        for i in 0..<30 {
            let d = first.adding(i)
            if hijri(of: d).month != month { break }
            out.append(d)
        }
        return out
    }

    struct FastSummary { var days: [CivilDay]; var fasted: Int; var missed: Int; var replaced: Int; var owed: Int; var syawal: Int }

    /// This Ramadan's fasts: kept, missed and still to replace, and Syawal fasts.
    func fastSummary(hijriYear: Int) -> FastSummary {
        let days = monthDays(hijriYear: hijriYear, month: 9)
        let today = civil(.now).key
        var fasted = 0, missed = 0
        for d in days where d.key <= today {
            switch fastMark(d.key) {
            case .fasted?: fasted += 1
            case let m? where m.isMissed: missed += 1
            default: break
            }
        }
        let after = days.last?.key ?? today
        let until = monthDays(hijriYear: hijriYear + 1, month: 9).first?.key ?? "9999"
        let syawalDays = Set(monthDays(hijriYear: hijriYear, month: 10).map(\.key))
        var replaced = 0, syawal = 0
        for (k, m) in prefs.fastLog where k > after && k < until {
            if m == .qadha { replaced += 1 }
            if m == .syawal && syawalDays.contains(k) { syawal += 1 }
        }
        return FastSummary(days: days, fasted: fasted, missed: missed, replaced: replaced, owed: max(0, missed - replaced), syawal: syawal)
    }

    struct FastsToMakeUp { var record: Int; var added: Int; var madeUp: Int; var total: Int }

    /// Every missed Ramadan fast in the record, plus days added by hand, less the fasts made up. Never below zero.
    var fastsToMakeUp: FastsToMakeUp {
        let record = prefs.fastLog.values.filter { $0.isMissed }.count
        let added = prefs.fastOwed.reduce(0) { $0 + max(0, $1.days) }
        let madeUp = prefs.fastMadeUp + prefs.fastLog.values.filter { $0 == .qadha }.count
        return FastsToMakeUp(record: record, added: added, madeUp: madeUp, total: max(0, record + added - madeUp))
    }

    /// How a fast day went. An unmarked Ramadan day inside a tracker pause reads as "Period".
    func fastMark(_ key: String) -> FastMark? {
        WomensDays(fastLog: prefs.fastLog, excusedDays: prefs.excusedDays, trackerPausedSince: prefs.trackerPausedSince)
            .mark(key, today: dayKey(.now), isRamadan: isRamadanKey)
    }

    /// Marking "Period" pauses the tracker too, and changing it back undoes both.
    func setFast(_ key: String, _ mark: FastMark?) {
        let today = dayKey(.now)
        linkWomensDays { $0.setFast(key, mark, today: today, isRamadan: isRamadanKey) }
        if prefs.fastLog.count > 800, let oldest = prefs.fastLog.keys.min() { prefs.fastLog[oldest] = nil }
    }

    /// Raya prayer time at your masjid, when its screen has one.
    var eidPrayer: String? { myMasjidHere?.eid }

    /// Ramadan's own alerts: Imsak (10 minutes before), Berbuka at Maghrib, qiyam in the last ten nights.
    private func ramadanAlerts(_ pd: PrayerDay, here: String, maghribAlertOn: Bool) -> [NotificationScheduler.Alert] {
        var out: [NotificationScheduler.Alert] = []
        let id = "\(pd.year)-\(pd.month)-\(pd.day)"
        let s = season(at: pd.time(.dhuhr))
        if s.phase == .ramadan {
            if prefs.imsakAlert {
                out.append(.init(id: id + "-imsak", title: W("notify.imsakIn", ["time": formatted(imsak(pd))]),
                                 body: W("notify.finishSahur", ["name": Prayer.fajr.name(naming), "time": formatted(pd.time(.fajr)), "place": here]),
                                 fireDate: imsak(pd).addingTimeInterval(-600), silent: isSilent(imsak(pd), prayer: .fajr)))
            }
            if prefs.berbukaAlert && !maghribAlertOn {
                out.append(.init(id: id + "-berbuka", title: W("notify.iftar", ["time": formatted(pd.time(.maghrib))]),
                                 body: W("phone.notify.breakFast", ["n": s.ramadanDay ?? 0, "name": here]),
                                 fireDate: pd.time(.maghrib), silent: isSilent(pd.time(.maghrib), prayer: .maghrib)))
            }
        }
        if prefs.qiyamAlert, s.lastTen, let night = s.nightTonight, let next = day(containing: pd.time(.dhuhr).addingTimeInterval(86_400)),
           let place = activePlace,
           let last = BlessedTime.compute(day: pd, nextDay: next, coordinates: place.coordinates, isRamadan: false).first(where: { $0.0 == .lastThird }) {
            out.append(.init(id: id + "-qiyam", title: W("notify.qiyamTitle", ["night": night]),
                             body: s.oddNight ? W("notify.qiyamOdd") : W("notify.qiyamEven"),
                             fireDate: last.1, silent: isSilent(last.1, prayer: .isha)))
        }
        return out
    }

    // MARK: Notifications

    /// Singapore's choice of the second Friday session applies only while the place shown is in Singapore.
    var secondJumuahHere: Bool {
        guard prefs.jumuahSession == .second, let place = activePlace else { return false }
        return MasjidExtras.inSingapore(place.coordinates, countryCode: place.countryCode)
    }

    /// When Jumaat starts on this Friday, for the "Leave for Jumaat" reminder: your masjid's
    /// own Jumaat time when it has one, else the start of Zohor. In Singapore you can pick
    /// the second session instead, from 2 PM.
    func jumuahStart(_ pd: PrayerDay) -> (at: Date, second: Bool, where_: String?) {
        if secondJumuahHere {
            let p = JumuahLeave.secondSessionFrom.split(separator: ":").compactMap { Int($0) }
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = timeZone
            if p.count == 2, let d = cal.date(from: DateComponents(year: pd.year, month: pd.month, day: pd.day, hour: p[0], minute: p[1])) {
                let mine = myMasjidHere
                let where_ = mine.flatMap { MasjidExtras.fridayAt($0.coordinates) != nil ? $0.name : nil }
                return (d, true, where_)
            }
        }
        let start = pd.jamaah[.dhuhr] ?? pd.time(.dhuhr)
        return (start, false, pd.jamaah[.dhuhr] != nil ? pd.mosqueName : nil)
    }

    /// 2 PM (or what the list says) on this Friday, in the place's time zone.
    func secondJumuahTime(_ pd: PrayerDay) -> Date? {
        let p = JumuahLeave.secondSessionFrom.split(separator: ":").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        guard p.count == 2 else { return nil }
        return cal.date(from: DateComponents(year: pd.year, month: pd.month, day: pd.day, hour: p[0], minute: p[1]))
    }

    /// The quiet "It is Jumuah today. Go early" line: only on a Friday, and only until your Jumaat starts
    /// (your masjid's time, or Zohor; 2 PM when the second Jumaat is chosen). Never for Zohor-only.
    func showJumuahLine(_ now: Date) -> Bool {
        guard isFriday(now), let pd = day(containing: now) else { return false }
        var end = jumuahStart(pd).at
        if SecondJumuah.secondDay == Self.dayKey(now), let second = secondJumuahTime(pd) { end = second }
        return now < end
    }

    /// Whether to ask "Which Jumaat today?": Singapore, a Friday, before the second session, once a day.
    var jumuahAsk = false

    func checkJumuahAsk(now: Date = .now) {
        // Never over the demo screenshots and the automatic screen checks.
        guard !ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-demo") || $0.hasPrefix("-UITest") || $0.hasPrefix("-uitest") }),
              let place = activePlace, MasjidExtras.inSingapore(place.coordinates, countryCode: place.countryCode),
              let pd = day(containing: now), isFriday(pd.time(.dhuhr)),
              let second = secondJumuahTime(pd), now < second else { return }
        let key = Self.dayKey(now)
        guard SecondJumuah.askedDay != key else { return }
        SecondJumuah.askedDay = key
        jumuahAsk = true
    }

    enum JumuahPick { case first, second, zohor }

    /// The pop-up's three buttons: the countdown goes to that Jumaat (or stays on Zohor), and the alerts and widgets are planned again.
    func answerJumuah(_ pick: JumuahPick) {
        let now = Date.now
        let pd = day(containing: now)
        let key = Self.dayKey(now)
        SecondJumuah.set(second: pick == .second ? pd.flatMap(secondJumuahTime) : nil, day: key)
        SecondJumuah.zohorDay = pick == .zohor ? key : nil
        scheduleNotifications()
    }

    /// The coming Friday's reminder (today's while it is still ahead): when it comes and when Jumaat starts.
    func nextJumuahLeave(now: Date = .now) -> (leave: Date, start: Date, second: Bool)? {
        let minutes = prefs.jumuahReminderMinutes
        guard minutes > 0, activePlace != nil else { return nil }
        for offset in 0..<8 {
            guard let pd = day(containing: noon(now, plus: offset)), isFriday(pd.time(.dhuhr)) else { continue }
            let j = jumuahStart(pd)
            let leave = j.at.addingTimeInterval(Double(-minutes) * 60)
            if leave > now { return (leave, j.at, j.second) }
        }
        return nil
    }

    /// New installs have alerts on, so ask the phone once, right after the welcome screen, if it may show them.
    /// Alerts are only scheduled once the answer is Allow; if not, "Check my phone" explains how to change it.
    static func dayKey(_ date: Date = .now) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The quick tour tip is for people who have not taken the tour, on their first 3 days, and not once closed today.
    /// The first-run cards above the prayer times, one at a time. Alerts come first because they are what
    /// keeps people praying on time, then the welcome to a country, then the quick tour. The rest wait
    /// until the one on top is closed.
    enum PrayerCard { case alerts, arrival, tour }
    var currentPrayerCard: PrayerCard? {
        if showAlertsPrompt { return .alerts }
        if !prefs.arrivalBannerDismissed { return .arrival }
        if tourTipDue { return .tour }
        return nil
    }

    var tourTipDue: Bool {
        let p = prefs
        guard p.hasOnboarded, !p.guideShown, activePlace != nil else { return false }
        let today = Self.dayKey()
        // A new day counts as one of the 3; the 4th day never shows it.
        let days = p.tourTipDay == today ? p.tourTipDays : p.tourTipDays + 1
        return days <= 3 && p.tourTipClosedDay != today
    }

    /// Called when the tip is on screen: counts today once.
    func countTourTip() {
        let today = Self.dayKey()
        guard prefs.tourTipDay != today else { return }
        prefs.tourTipDays += 1
        prefs.tourTipDay = today
    }

    func closeTourTip() { prefs.tourTipClosedDay = Self.dayKey() }

    func askForAlertsAfterWelcome() {
        guard prefs.notificationsEnabled else { return }
        Task {
            // Let the prayer times show first; the question comes a moment later.
            try? await Task.sleep(for: .seconds(2))
            let ok = await NotificationScheduler.requestPermission()
            await refreshNotificationStatus()
            if ok { scheduleNotifications() }
        }
    }

    /// Singapore only: what the "Remind me in 10 min" button needs. Isyak has none (open until Subuh), nor does sunrise.
    func remindInfo(_ prayer: Prayer, name: String, pd: PrayerDay, inSingapore: Bool) -> NotificationScheduler.Remind? {
        guard inSingapore else { return nil }
        let end: Date
        switch prayer {
        case .fajr: end = pd.time(.sunrise)
        case .dhuhr: end = pd.time(.asr)
        case .asr: end = pd.time(.maghrib)
        case .maghrib: end = pd.time(.isha)
        default: return nil
        }
        return .init(name: name, end: end, endText: formatted(end))
    }

    /// `done` runs once the alerts are in place (the background top-up tells iOS it has finished).
    /// Settings, Help us fix things, Clear my data: back to a fresh install on this phone.
    func clearAllData() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        // Prayer alarms too: with no place left, nothing else would ever cancel them.
        Task { _ = await WakeUpAlarm.schedule([]) }
        EventLog.clear()
        SettingsBackup.clear()
        TrackerSync.clear()
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        gpsPlace = nil
        prefs = Preferences()
    }

    /// Prayer alerts stay quiet while resting. Never for longer than 15 days (haid) or 40 (nifas), so forgetting to end rest days cannot silence them for good.
    var restQuietNow: Bool {
        guard prefs.restQuiet, let since = prefs.trackerPausedSince, let start = CivilDay(since) else { return false }
        return start.adding(prefs.restReason == "nifas" ? 40 : 15).key >= trackerToday
    }

    func scheduleNotifications(then done: (@Sendable () -> Void)? = nil) {
        guard let place = activePlace else { done?(); return }
        var alerts: [NotificationScheduler.Alert] = []
        let quiet = restQuietNow
        let atHome = quiet ? 0 : prefs.reminderMinutesBefore
        let away = AwayReminder.isAway(home: prefs.home, homeConfirmed: prefs.homeConfirmed, here: place)
        let anyEarly = !quiet && (atHome > 0 || (away && prefs.awayReminder && prefs.awayMinutes.values.contains { $0 > 0 }))
        let onTime = prefs.notificationsEnabled && !quiet
        let nudges = prefs.trackerEnabled && prefs.windowNudge && !trackerPaused
        let endOn = !quiet && prefs.endMinutes.values.contains { $0 > 0 }
        let jumuah = quiet ? 0 : prefs.jumuahReminderMinutes
        let inSingapore = MasjidExtras.inSingapore(place.coordinates, countryCode: place.countryCode)
        let here = place.isInAsia ? "\(place.name) \(place.profile.flag)" : place.name
        let maghribAlertOn = onTime && prefs.notifyPrayers.contains(.maghrib)
        let lineLang = appLang
        let haramHere = HaramJamaah.site(at: place.coordinates)
        var ramadan: [NotificationScheduler.Alert] = []
        // iOS keeps at most 64 pending, so fewer days when there are more alerts a day.
        let perDay = (onTime ? 6 : 0) + (anyEarly ? 6 : 0) + ((nudges || endOn) ? 4 : 0) + (jumuah > 0 ? 1 : 0)
        // The prayers on time set how many days we plan; the extras are trimmed first (NotificationScheduler.choose).
        let days = max(2, min(12, 60 / max(onTime ? 6 : perDay, 1)))
        for offset in -1..<days {
            guard let pd = day(containing: noon(.now, plus: offset)) else { continue }
            if nudges || endOn, let next = day(containing: pd.time(.dhuhr).addingTimeInterval(86_400)) {
                for w in PrayerWindow.windows(of: pd, next: next) {
                    let name = w.prayer.name(naming, isFriday: isFriday(w.start))
                    let id = "\(pd.year)-\(pd.month)-\(pd.day)-\(w.prayer.rawValue)-nudge"
                    // Already ticked or excused: no nudge (ticking reschedules).
                    let ticked = prefs.trackerEnabled && !trackerPaused && (isPrayed(w.prayer, on: w.start) || isExcused(w.start))
                    let chosen = prefs.endMinutes[w.prayer.rawValue] ?? 0
                    if chosen > 0 {
                        // "Before time ends": the person's own choice. It stands in for the tracker nudge, so there is one alert, not two.
                        guard let left = EndReminder.left(w, minutes: chosen), !ticked else { continue }
                        let at = w.end.addingTimeInterval(Double(-left) * 60)
                        alerts.append(.init(
                            id: id,
                            title: W("notify.nudgeTitle", ["name": name, "n": left]),
                            body: W("notify.endBody", ["name": name, "next": EndReminder.next(w.prayer).name(naming, isFriday: false), "time": formatted(w.end)]),
                            fireDate: at, silent: isSilent(at, prayer: w.prayer)))
                        continue
                    }
                    guard nudges, prefs.notifyPrayers.contains(w.prayer) else { continue }
                    // Joined later: the first prayer of the pair is prayed with the second, so no "running out" for it.
                    if joinPlan(w.prayer, at: w.start) == .niat { continue }
                    if isPrayed(w.prayer, on: w.start) || isExcused(w.start) { continue }
                    // Open until Subuh: a nudge then would only disturb sleep.
                    if w.prayer == .isha { continue }
                    let at = w.nudgeAt
                    let left = Int((w.end.timeIntervalSince(at) / 60).rounded())
                    alerts.append(.init(
                        id: id,
                        title: W("notify.nudgeTitle", ["name": name, "n": left]),
                        body: W("notify.nudgeBody", ["name": name, "time": formatted(w.end)]),
                        fireDate: at, silent: isSilent(at, prayer: w.prayer)))
                }
            }
            guard offset >= 0 else { continue }
            if offset < 6 && !quiet { ramadan += ramadanAlerts(pd, here: here, maghribAlertOn: maghribAlertOn) }
            // Rung as an alarm instead (wakeUpPlan) when Ring as an alarm is on.
            if jumuah > 0 && !prefs.jumuahLeaveAlarm && isFriday(pd.time(.dhuhr)) {
                let j = jumuahStart(pd)
                let at = j.at.addingTimeInterval(Double(-jumuah) * 60)
                let w = JumuahLeave.words(lineLang, minutes: jumuah, name: Prayer.dhuhr.name(naming, isFriday: true),
                                          second: j.second, at: formatted(j.at), where: j.where_)
                alerts.append(.init(id: "\(pd.year)-\(pd.month)-\(pd.day)-jumuah", title: w.title, body: w.body,
                                    fireDate: at, silent: isSilent(at, prayer: .dhuhr)))
            }
            // Singapore: a second heads-up 30 minutes before the first Jumaat (the 1 hour "leave" reminder stays),
            // unless the second Jumaat is chosen, for that day or as the standing choice.
            if inSingapore && onTime && jumuah != 30 && prefs.jumuahSession == .first && isFriday(pd.time(.dhuhr))
                && SecondJumuah.secondDay != Self.dayKey(pd.time(.dhuhr)) {
                let start = pd.jamaah[.dhuhr] ?? pd.time(.dhuhr)
                let at = start.addingTimeInterval(-30 * 60)
                alerts.append(.init(id: "\(pd.year)-\(pd.month)-\(pd.day)-jumuah30",
                                    title: W("notify.jumuah30Title", ["name": Prayer.dhuhr.name(naming, isFriday: true)]),
                                    body: W("notify.jumuah30Body", ["time": formatted(start)]),
                                    fireDate: at, silent: isSilent(at, prayer: .dhuhr)))
            }
            // Masjidil Haram, Masjid Nabawi and Masjid Quba: the first call before Subuh (not known at Quba) and "jamaah soon". Estimates, each has its own switch.
            if !quiet, let site = haramHere {
                for prayer in [Prayer.fajr, .dhuhr, .asr, .maghrib, .isha] {
                    let azan = pd.time(prayer)
                    let name = prayer.name(naming, isFriday: isFriday(azan))
                    let base = "\(pd.year)-\(pd.month)-\(pd.day)-\(prayer.rawValue)"
                    if prayer == .fajr, site != .quba, prefs.haramFirstCallAlert {
                        alerts.append(.init(id: base + "-haramfirst", title: W("haram.alertFirstTitle"),
                                            body: W("haram.alertFirstBody", ["name": name, "time": formatted(azan)]),
                                            fireDate: azan.addingTimeInterval(-50 * 60), silent: isSilent(azan.addingTimeInterval(-50 * 60), prayer: prayer)))
                    }
                    if prefs.haramSoonAlert, !(prayer == .dhuhr && isFriday(azan)), let g = HaramJamaah.gap(prayer, at: site, ramadan: isRamadanDay(azan)) {
                        let at = azan.addingTimeInterval(Double(max(g.low - 5, 2)) * 60)
                        let from = formatted(azan.addingTimeInterval(Double(g.low) * 60))
                        alerts.append(.init(id: base + "-haramsoon", title: W("haram.alertSoonTitle"),
                                            body: g.single ? W("haram.alertSoonOne", ["name": name, "time": from])
                                                : W("haram.alertSoonBody", ["name": name, "from": from, "to": formatted(azan.addingTimeInterval(Double(g.high) * 60))]),
                                            fireDate: at, silent: isSilent(at, prayer: prayer)))
                    }
                }
            }
            for prayer in Prayer.allCases where prefs.notifyPrayers.contains(prayer) {
                let time = pd.time(prayer)
                let name = prayer.name(naming, isFriday: isFriday(time))
                let id = "\(pd.year)-\(pd.month)-\(pd.day)-\(prayer.rawValue)"
                let silent = isSilent(time, prayer: prayer)
                let join = joinPlan(prayer, at: time)
                // One early reminder per prayer: the away choice when away from home, else the at-home choice.
                let early = AwayReminder.minutes(prayer, away: away, awayOn: prefs.awayReminder, awayMinutes: prefs.awayMinutes, atHome: atHome, hasAlarm: prefs.hasAlarm(prayer))
                if early > 0, join != .drop {
                    // The heads-up before the prayer, on its own switch: for when a
                    // meeting or work would otherwise run past the time.
                    let title = prayer == .sunrise ? W("notify.endsIn", ["name": Prayer.fajr.name(naming), "n": early]) : (early == 60 ? W("notify.nameInHour", ["name": name]) : W("notify.nameIn", ["name": name, "n": early]))
                    let at = time.addingTimeInterval(Double(-early) * 60)
                    let awayWords = away && prefs.awayReminder && prayer != .sunrise
                    alerts.append(.init(id: id + "-early", title: title,
                                        body: W(awayWords ? "notify.nameAtAway" : "notify.nameAt", ["name": name, "time": formatted(time)]),
                                        fireDate: at, silent: isSilent(at, prayer: prayer)))
                }
                guard onTime else { continue }
                // An alarm at the same minute rings instead, so it doesn't sound twice.
                if prefs.alarmAtStart(prayer) { continue }
                if prayer == .sunrise {
                    alerts.append(.init(id: id, title: "\(name) · \(formatted(time))",
                                        body: W("notify.ended", ["name": Prayer.fajr.name(naming)]), fireDate: time, silent: silent, essential: true))
                    continue
                }
                if prayer == .maghrib && isRamadanDay(time) {
                    alerts.append(.init(id: id, title: W("notify.iftarName", ["name": name, "time": formatted(time)]),
                                        body: FunLines.reminderLine(prefs.reminderMix, lang: lineLang, prayer: prayer, friday: false, ramadan: isRamadanConfirmed(time), hijriDay: hijri(of: time).day,
                                                                year: pd.year, month: pd.month, day: pd.day, name: name, iftar: true,
                                                                classic: { W("notify.breakFast") }), fireDate: time,
                                        sound: prefs.azanPlays(prayer) ? .azan(voice: prefs.azanVoice, full: prefs.azanFull, fajr: false) : .standard, silent: silent, essential: true))
                    continue
                }
                if join == .drop { continue }
                if let join {
                    // A traveller who chose to join gets a smarter alert, and none for a prayer already ticked.
                    if prefs.trackerEnabled, !trackerPaused, isPrayed(prayer, on: time) { continue }
                    if let body = joinAlertBody(join, prayer: prayer, pd: pd, at: time) {
                        alerts.append(.init(id: id, title: "\(name) · \(formatted(time))", body: body, fireDate: time,
                                            sound: prefs.azanPlays(prayer) ? .azan(voice: prefs.azanVoice, full: prefs.azanFull, fajr: false) : .standard, silent: silent, essential: true))
                        continue
                    }
                }
                let travelLine = travellerAlertLine(prayer, at: time)
                alerts.append(.init(id: id, title: "\(name) · \(formatted(time))",
                                    body: FunLines.reminderLine(prefs.reminderMix, lang: lineLang, prayer: prayer, friday: isFriday(time), ramadan: isRamadanConfirmed(time), hijriDay: hijri(of: time).day,
                                                                year: pd.year, month: pd.month, day: pd.day, name: name,
                                                                classic: { AlertLines.line(lineLang, prayer: prayer, friday: isFriday(time), year: pd.year, month: pd.month, day: pd.day, name: name) })
                                        + (travelLine.map { "\n" + $0 } ?? ""), fireDate: time,
                                    sound: prefs.azanPlays(prayer) ? .azan(voice: prefs.azanVoice, full: prefs.azanFull, fajr: prayer == .fajr) : .standard, silent: silent, essential: true,
                                    remind: remindInfo(prayer, name: name, pd: pd, inSingapore: inSingapore)))
            }
        }
        // Subuh wake-up: a real alarm (AlarmKit, iOS 26+) where possible,
        // otherwise a notification.
        // Subuh and sahur a week ahead (sahur may be days away); the other
        // prayers' alarms three days ahead, which the app refreshes on every open.
        let plan = wakeUpPlan(from: .now, days: 7)
        let soon = Date.now.addingTimeInterval(3 * 86_400)
        let wakeUps = plan.filter { $0.prayer == nil || $0.date < soon }.map { ($0.date, $0.title) }
        let sound = prefs.alarmSound
        // The "time is running out" nudge for one prayer can land at the very minute of the "Asar in 30 min"
        // heads-up for the next (same 30 minutes). Keep the nudge, which carries the tick-it message, and drop the duplicate.
        let nudgeTimes = alerts.filter { $0.id.hasSuffix("-nudge") }.map(\.fireDate)
        let deduped = alerts.filter { a in
            !(a.id.hasSuffix("-early") && nudgeTimes.contains { abs($0.timeIntervalSince(a.fireDate)) < 90 })
        }
        let notificationAlerts = ramadan + deduped
        let notificationsOn = onTime || anyEarly || nudges || (haramHere != nil && (prefs.haramFirstCallAlert || prefs.haramSoonAlert)) || (jumuah > 0 && !prefs.jumuahLeaveAlarm) || !ramadan.isEmpty
        // Demo screenshots never ask for alarm permission.
        let isDemo = ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-demo") }
        Task {
            let alarmsHandled = isDemo ? true : await WakeUpAlarm.schedule(wakeUps, sound: sound)
            var all = notificationsOn ? notificationAlerts : []
            if !alarmsHandled {
                all += wakeUps.map {
                    NotificationScheduler.Alert(id: "wake-\(Int($0.0.timeIntervalSince1970))", title: $0.1,
                                                body: place.name, fireDate: $0.0, sound: .alarm(sound), essential: true)
                }
            }
            NotificationScheduler.reschedule(enabled: !all.isEmpty, alerts: all, timeSensitive: prefs.breakThroughFocus,
                                             topUp: (W("alerts.nfTopupTitle"), W("alerts.nfTopupBody")))
            done?()
        }
        WidgetBridge.publish(self)
    }

    /// One alarm: the Subuh alarm, the earlier sahur alarm, or another prayer's.
    struct WakeUp: Equatable {
        let date: Date
        let title: String
        let isSahur: Bool
        /// The prayer, for the other four prayers' alarms.
        var prayer: Prayer? = nil
    }

    /// The next wake-up or sahur alarm, looking a week ahead (the sahur alarm
    /// may be days away). Stops at the first day that has one.
    /// When a choice would next ring: today if it is still ahead, else tomorrow.
    func nextTime(_ date: (PrayerDay) -> Date) -> String? {
        nextDate(date).map(formatted)
    }

    /// The same, as a date, for "rings tomorrow at 6:20 AM".
    func nextDate(_ date: (PrayerDay) -> Date) -> Date? {
        let now = Date.now
        for offset in 0..<2 {
            if let d = self.day(containing: noon(now, plus: offset)) {
                let t = date(d)
                if t > now { return t }
            }
        }
        return nil
    }

    /// When the last third of the night next begins here, for the Qiyam reminder's line.
    func nextLastThird() -> Date? {
        guard let place = activePlace else { return nil }
        return nextDate { pd in
            guard let next = day(containing: pd.time(.dhuhr).addingTimeInterval(86_400)),
                  let last = BlessedTime.compute(day: pd, nextDay: next, coordinates: place.coordinates, isRamadan: false)
                    .first(where: { $0.0 == .lastThird }) else { return .distantPast }
            return last.1
        }
    }

    func nextWakeUp(after now: Date) -> WakeUp? {
        guard prefs.anyAlarm else { return nil }
        for offset in 0..<8 {
            if let first = wakeUpPlan(from: now, days: 1, startingAt: offset).first { return first }
        }
        return nil
    }

    /// The wake-up and sahur alarms for the next `days` days, soonest first.
    func wakeUpPlan(from now: Date, days: Int, startingAt start: Int = 0) -> [WakeUp] {
        guard prefs.anyAlarm else { return [] }
        let fajr = Prayer.fajr.name(naming)
        var out: [WakeUp] = []
        for offset in start..<(start + days) {
            guard let pd = day(containing: noon(now, plus: offset)) else { continue }
            if let sahur = prefs.sahurAlarm,
               SahurDay.rings(on: pd, prefs.sahurDays, timeZone: timeZone, hijriAdjustment: prefs.hijriAdjustment) {
                out.append(WakeUp(date: sahur.date(in: pd), title: W("phone.notify.wakeSahur", ["a": fajr, "b": formatted(pd.time(.fajr))]), isSahur: true))
            }
            if let taha = prefs.tahajjudAlarm {
                out.append(WakeUp(date: taha.date(in: pd), title: W("phone.notify.wakeTahajjud", ["a": fajr, "b": formatted(pd.time(.fajr))]), isSahur: false))
            }
            if let timing = prefs.wakeUp {
                let title = timing == .fajrMinus30
                    ? W("phone.notify.wakeTahajjud", ["a": fajr, "b": formatted(pd.time(.fajr))])
                    : W("phone.notify.wakeFor", ["a": fajr, "b": formatted(pd.time(.sunrise))])
                out.append(WakeUp(date: timing.date(in: pd), title: title, isSahur: false))
            }
            for prayer in PrayerAlarmTiming.prayers {
                guard let timing = prefs.alarm(for: prayer) else { continue }
                let start = pd.time(prayer)
                let end = PrayerAlarmTiming.end(of: prayer, in: pd)
                let name = prayer.name(naming, isFriday: isFriday(start))
                let title = timing == .endMinus30
                    ? W("phone.notify.endsIn30", ["a": name, "b": formatted(end)])
                    : timing.isBeforeStart ? W("phone.notify.beginsIn", ["a": name, "n": timing.minutesBeforeStart ?? 0, "b": formatted(start)])
                    : prayer == .isha ? W("phone.notify.timeFor", ["a": name, "b": formatted(start)]) : W("phone.notify.timeForOpen", ["a": name, "b": formatted(end)])
                out.append(WakeUp(date: timing.date(start: start, end: end), title: title, isSahur: false, prayer: prayer))
            }
            // Leave for Jumaat, when it rings as an alarm.
            let leaveMinutes = prefs.jumuahReminderMinutes
            if prefs.jumuahLeaveAlarm && leaveMinutes > 0 && isFriday(pd.time(.dhuhr)) {
                let j = jumuahStart(pd)
                let w = JumuahLeave.words(appLang, minutes: leaveMinutes, name: Prayer.dhuhr.name(naming, isFriday: true),
                                          second: j.second, at: formatted(j.at), where: j.where_)
                out.append(WakeUp(date: j.at.addingTimeInterval(Double(-leaveMinutes) * 60), title: "\(w.title) · \(formatted(j.at))", isSahur: false))
            }
        }
        var seen = Set<Date>()
        return out.filter { $0.date > now && seen.insert($0.date).inserted }.sorted { $0.date < $1.date }
    }
}
