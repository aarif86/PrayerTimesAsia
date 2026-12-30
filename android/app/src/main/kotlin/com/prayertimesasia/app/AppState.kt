package com.prayertimesasia.app

import android.content.Context
import android.location.Location
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import com.prayertimesasia.app.alarms.AlarmScheduler
import com.prayertimesasia.app.data.Directories
import com.prayertimesasia.app.data.LocationService
import com.prayertimesasia.app.data.OfficialRepository
import com.prayertimesasia.app.data.TRAVEL_FOLLOW_AVAILABLE
import com.prayertimesasia.app.data.PrefsStore
import com.prayertimesasia.app.data.UsageCounter
import com.prayertimesasia.app.ui.theme.SkyColors
import com.prayertimesasia.app.widget.WidgetUpdater
import com.prayertimesasia.core.withNotifyAllFive
import com.prayertimesasia.core.withAllFive
import com.prayertimesasia.core.CommunityCard
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.Coordinates
import com.prayertimesasia.core.Geo
import com.prayertimesasia.core.Kaaba
import com.prayertimesasia.core.MasjidLink
import com.prayertimesasia.core.Musafir
import com.prayertimesasia.core.Place
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.app.ui.today.PhoneMaker
import com.prayertimesasia.core.Rugs
import com.prayertimesasia.core.Sunnah
import com.prayertimesasia.core.nextAlertChoice
import com.prayertimesasia.core.withAlertChoice
import com.prayertimesasia.core.withAlertOf
import com.prayertimesasia.core.alertMode
import com.prayertimesasia.core.withAlertMode
import com.prayertimesasia.core.withFridayMode
import com.prayertimesasia.core.PrayerDay
import com.prayertimesasia.core.Preferences
import com.prayertimesasia.core.Resolver
import com.prayertimesasia.core.TripStop
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import java.time.Instant
import java.time.LocalDate
import java.util.Locale
import com.prayertimesasia.app.ui.components.word
import com.prayertimesasia.app.alarms.Notifications

enum class Tab { PRAYER, QIBLA, FALAK, MASJID, SETTINGS }

/** The Journey to the Kaaba sheets (ui/qibla/KaabaJourney.kt). */
sealed class KaabaSheet {
    data object Start : KaabaSheet()
    /** One journey: the one under way when [id] is null. */
    data class Journey(val id: String? = null) : KaabaSheet()
    data object Past : KaabaSheet()
}

/** What the activity can ask the user for; the app state asks through it. */
interface Permissions {
    suspend fun notifications(): Boolean
    suspend fun location(): Boolean
    suspend fun camera(): Boolean
    /** "Allow all the time" location, for Follow me when I travel. */
    suspend fun backgroundLocation(): Boolean
}

/**
 * The app's single source of truth: where you are, which rules apply there, and
 * the times (through [Resolver]). Screens read it; only it writes Preferences.
 */
class AppState(
    val context: Context,
    private val store: PrefsStore?,
    val official: OfficialRepository,
    val directories: Directories,
    initialPrefs: Preferences = store?.load() ?: Preferences(),
    /** A fixed instant (demo mode and screenshots): the clock never moves. */
    val fixedNow: Instant? = null,
    /** Alarms, widgets, downloads and GPS. Off for screenshots. */
    val sideEffects: Boolean = true,
    /** Fixed locale for tests and screenshots. Null follows the app language pick, else the phone. */
    private val localeOverride: Locale? = null,
) {
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    val location = LocationService(context)

    var prefs by mutableStateOf(initialPrefs)
        private set
    /**
     * The place resolved from the latest GPS fix. Starts on the last one saved, so the
     * times show at once instead of "Finding where you are" while the phone gets a fresh fix.
     */
    var gpsPlace by mutableStateOf<Place?>(if (sideEffects) store?.lastGpsPlace() else null)
        private set
    /** The quiet "You are now in ..." line. Lives in memory only, never saved. */
    /** The "Follow me when I travel" question (explanation box). Shown once after setup, and whenever the Settings switch is turned on. */
    var showTravelAsk by mutableStateOf(false)
    /** The "Keep your azan working" guide for Oppo, Realme, Vivo and Xiaomi phones. Null when closed. */
    var phoneMakerGuide by mutableStateOf<PhoneMakerAsk?>(null)
    var cityNotice by mutableStateOf<String?>(null)
        private set
    private var noticeBase: Place? = if (initialPrefs.useGPS) gpsPlace else initialPrefs.manualPlace
    /** A fresh fix has arrived since the app started (until then the place is the last saved one). */
    var hasFreshFix by mutableStateOf(false)
        private set
    /** Counts up each time the Fajr alert is switched on, so the Prayer screen can say a warm word (a little surprise). */
    var fajrSetCount by mutableStateOf(0)
        private set

    /** A live position with how rough it is in metres, and when it came (milliseconds since the phone started). */
    data class LiveSpot(val coordinates: com.prayertimesasia.core.Coordinates, val accuracy: Double, val at: Long)

    /** The newest precise fix, only kept up to date while the Qibla screen is open near the Kaaba. In memory only. */
    var liveSpot by mutableStateOf<LiveSpot?>(null)
        private set

    enum class SpotAsk { IDLE, ASKING, REFUSED, FAILED }
    /** The "Use my location" button on the Qibla screen: waiting for a fix, refused, or none came. */
    var spotAsk by mutableStateOf(SpotAsk.IDLE)
        private set

    /** Showing the last known place while the phone checks where it is now. */
    val isCheckingLocation: Boolean
        get() = prefs.useGPS && location.hasPermission && !hasFreshFix && gpsPlace != null
    var now by mutableStateOf(fixedNow ?: Instant.now())
    private var tab by mutableStateOf(Tab.PRAYER)
    var selectedTab: Tab
        get() = tab
        set(value) {
            tab = value
            usageScreen(value)
            if (sideEffects) when (value) {
                Tab.PRAYER -> com.prayertimesasia.app.data.EventLog.Event.PRAYER_SCREEN
                Tab.QIBLA -> com.prayertimesasia.app.data.EventLog.Event.QIBLA_SCREEN
                Tab.FALAK -> com.prayertimesasia.app.data.EventLog.Event.FALAK_SCREEN
                Tab.MASJID -> com.prayertimesasia.app.data.EventLog.Event.MASJID_SCREEN
                Tab.SETTINGS -> com.prayertimesasia.app.data.EventLog.Event.SETTINGS_SCREEN
            }?.let { com.prayertimesasia.app.data.EventLog.record(context, it) }
        }
    var showJourney by mutableStateOf(false)
    /** The Prayer screen tip asks the root view to open the quick guide. */
    var showTourRequest by mutableStateOf(false)
    var showTracker by mutableStateOf(false)
    /** The sunnah card: which prayer and which day (any instant of it). Null when closed. */
    var sunnahCard by mutableStateOf<Pair<Prayer, Instant>?>(null)
    var showRamadan by mutableStateOf(false)
    /** Alerts and alarms (the alarm clock on the Prayer screen, Settings, or holding a bell). */
    var showWakeUp by mutableStateOf(false)
    /** The page Alerts and alarms opens on: "check", "friday", a prayer's raw name, or null for the list. */
    var alertsPage by mutableStateOf<String?>(null)

    /** Alerts and alarms, opened on one page (or the main list when null). */
    fun openAlerts(page: String? = null) {
        alertsPage = page
        showWakeUp = true
    }
    /** A day picked in the month calendar, to show on the Prayer screen (days from today). */
    var showDayRequest by mutableStateOf<Int?>(null)
    /** A masjid from a screen's QR code, waiting for the user to say yes. */
    var pendingMasjid by mutableStateOf<MasjidLink?>(null)
    /** The Journey to the Kaaba sheet that is open, or null. */
    var kaabaSheet by mutableStateOf<KaabaSheet?>(null)
    /** A new country (or Makkah) not yet marked on the journey under way. In memory only: asked once, when the app opens there. */
    var kaabaAsk by mutableStateOf<Place?>(null)
        private set
    var locationRequested by mutableStateOf(false)
    var permissions: Permissions? = null
    /** Screenshots: pretend the phone faces the qibla. */
    var demoAligned = false
    /** Screenshots: pretend the phone points this many degrees from north (the web's ?heading=). */
    var demoHeading: Double? = null
    /** Screenshots: a Ramadan preview without the testers' PREVIEW tag (store pictures). */
    var demoMode = false
    /** Store pictures (`--es place`): demo mode that still reads the official table and the masjid list. */
    var demoLive = false
    /** Screenshots: show the Google Play review button before the app is live. */
    var demoShowsStores = false

    /** The rules and times for right now. Cheap to build; read it fresh each time. */
    val resolver: Resolver get() = resolverFor(prefs, gpsPlace)

    /** The app language picked in Settings (read fresh, so a change shows at once), else the phone's. */
    private fun currentLocale(): Locale =
        com.prayertimesasia.app.ui.components.AppWords.picked(context)?.let { Locale.forLanguageTag(it) } ?: Locale.getDefault()

    private fun resolverFor(prefs: Preferences, gps: Place?) =
        Resolver(prefs, gps, { s, y, m, d -> official.times(s, y, m, d) }, directories.mosques, localeOverride ?: currentLocale(),
            announcements = directories.calendar.announcements, monthStarts = directories.calendar.monthStarts)

    /**
     * For the home screen widgets. The launcher can ask a widget to redraw (on a resize, say) when the
     * app's process has just been started, before GPS has answered, so the live place is empty even
     * though the phone knows where you are. Fall back to the last GPS place, then home, then any
     * saved place, so a widget only ever asks for a location when there truly is none.
     */
    fun widgetResolver(): Resolver {
        val live = resolver
        if (live.activePlace != null) return live
        val fallback = store?.lastGpsPlace() ?: prefs.home ?: prefs.savedPlaces.firstOrNull() ?: return live
        return resolverFor(prefs.copy(useGPS = false, manualPlace = fallback), null)
    }

    fun tick() {
        if (fixedNow == null) { now = Instant.now(); ensureTrackerStart() }
    }

    /** Applies a change to the preferences, saves, and reschedules what depends on them. */
    fun update(transform: (Preferences) -> Preferences) {
        val old = prefs
        val new = transform(old)
        if (new == old) return
        prefs = new
        preferencesChanged(old)
        // Picked a city by hand: no location question is waiting, so ask about alerts right away. GPS users are asked when the app comes back from that question.
        if (!old.hasOnboarded && new.hasOnboarded && !new.useGPS) askNotificationsOnce()
    }

    /** The quick tour tip is for people who have not taken the tour, on their first 3 days, and not once closed today. */
    val tourTipDue: Boolean get() {
        val p = prefs
        if (!p.hasOnboarded || p.guideShown == true) return false
        val today = LocalDate.now().toString()
        val days = if (p.tourTipDay == today) p.tourTipDays else p.tourTipDays + 1
        return days <= 3 && p.tourTipClosedDay != today
    }

    /** Called when the tip is on screen: counts today once. */
    fun countTourTip() {
        val today = LocalDate.now().toString()
        if (prefs.tourTipDay == today) return
        update { it.copy(tourTipDays = it.tourTipDays + 1, tourTipDay = today) }
    }

    fun closeTourTip() = update { it.copy(tourTipClosedDay = LocalDate.now().toString()) }

    /** Settings, Help us fix things, Clear my data: back to a fresh install on this phone. */
    fun clearAllData() {
        store?.clearExtras()
        gpsPlace = null
        update { Preferences() }
    }

    private fun preferencesChanged(old: Preferences) {
        if (!sideEffects) return
        store?.save(prefs)
        // Ticking a prayer in the tracker shouldn't reschedule every alarm.
        val a = prefs.copy(prayedLog = emptyMap(), madeUpLog = emptyMap(), rugArchived = 0, sunnahLog = emptyMap(), sunnahArchived = 0.0, showSunnah = true, showNowPill = true, ramadanPicks = emptyMap(), ramadanEarned = emptyMap(), trackerStart = null, trackerLastSeen = null, fairFrom = null, madeUpToday = emptyMap(), rugChosen = emptyList(), excusedDays = emptySet(), trackerPausedSince = null, showMore = false,
            fastLog = emptyMap(), fastOwed = emptyList(), fastMadeUp = 0, restEndedAt = null, restReason = "", tarawihLog = emptySet(), tarawihRakaat = null, quranLog = emptySet(), zakatPaid = emptySet(), kaabaJourneys = emptyList())
        val b = old.copy(prayedLog = emptyMap(), madeUpLog = emptyMap(), rugArchived = 0, sunnahLog = emptyMap(), sunnahArchived = 0.0, showSunnah = true, showNowPill = true, ramadanPicks = emptyMap(), ramadanEarned = emptyMap(), trackerStart = null, trackerLastSeen = null, fairFrom = null, madeUpToday = emptyMap(), rugChosen = emptyList(), excusedDays = emptySet(), trackerPausedSince = null, showMore = false,
            fastLog = emptyMap(), fastOwed = emptyList(), fastMadeUp = 0, restEndedAt = null, restReason = "", tarawihLog = emptySet(), tarawihRakaat = null, quranLog = emptySet(), zakatPaid = emptySet(), kaabaJourneys = emptyList())
        if (a == b) {
            // Starting or ending rest days changes which alerts are quiet (the pause itself is blanked above).
            if (old.trackerPausedSince != prefs.trackerPausedSince) rescheduleAlerts()
            return
        }
        refreshOfficialTimetable()
        rescheduleAlerts()
    }

    // MARK: Sky and appearance

    /** Between Maghrib and sunrise; null until today's times are known. */
    val isNightNow: Boolean?
        get() = resolver.day(now)?.let { now < it.time(Prayer.SUNRISE) || now >= it.time(Prayer.MAGHRIB) }

    /** Light or Dark as chosen; Automatic follows the sky (null: follow the phone until the times are known). */
    val darkTheme: Boolean?
        get() = when (prefs.appearance) {
            Appearance.LIGHT -> false
            Appearance.DARK -> true
            Appearance.SYSTEM -> isNightNow
        }

    /** The sky right now, shared by every tab. */
    val skyNow: SkyColors get() = resolver.day(now)?.let { SkyColors.at(now, it) } ?: SkyColors.night

    // MARK: Follow me when I travel

    init { ensureTrackerStart(); if (sideEffects) applyFollowing(); askKaabaStop(resolver.activePlace) }

    /** Watches for big moves when the switch is on and the phone allows it; stops otherwise. */
    fun applyFollowing() {
        if (TRAVEL_FOLLOW_AVAILABLE && prefs.followTravel && location.hasPermission && location.hasBackgroundPermission) location.startFollowing()
        else location.stopFollowing()
    }

    /** The Settings switch. Turning on asks for location, then for "Allow all the time". */
    fun setFollowTravel(on: Boolean) {
        if (!TRAVEL_FOLLOW_AVAILABLE) return
        scope.launch {
            if (on) {
                if (!location.hasPermission && permissions?.location() != true) return@launch
                if (!location.hasBackgroundPermission) permissions?.backgroundLocation()
            }
            update { it.copy(followTravel = on) }
            applyFollowing()
        }
    }

    /** A big move while the app is closed: work out the place, move alarms and widgets, say hello in a new country. */
    suspend fun onBackgroundLocation(fix: Location) {
        if (!prefs.followTravel || !prefs.useGPS) return
        val countryBefore = prefs.lastCountryCode
        val place = location.place(fix)
        hasFreshFix = true
        val previous = gpsPlace
        if (previous == null || !previous.isNear(place) || previous.name != place.name) adoptGps(place)
        rescheduleAlerts()
        val code = place.countryCode
        if (code != null && countryBefore != null && code != countryBefore && place.name != "Current location") {
            val name = place.countryName ?: place.name
            Notifications.post(context, "travel-welcome", context.word(R.string.travel_welcomeTitle, "place" to name),
                context.word(R.string.travel_welcomeBody, "place" to name), AlarmScheduler.Kind.EARLY)
        }
    }

    // MARK: Places

    fun onLocation(location: Location) {
        hasFreshFix = true
        // Show times at once with an offline guess (the phone's time zone gives the
        // country) when we've moved, then refine with the geocoder's town name.
        val guess = this.location.offlinePlace(location)
        val before = gpsPlace
        if (before == null || !before.isNear(guess)) adoptGps(guess)
        scope.launch {
            val place = this@AppState.location.place(location)
            val previous = gpsPlace
            if (previous == null || !previous.isNear(place) || previous.name != place.name) adoptGps(place)
        }
    }

    private fun adoptGps(place: Place) {
        gpsPlace = place
        if (sideEffects) store?.saveLastGpsPlace(place)
        if (prefs.useGPS) arrived(place)
        refreshOfficialTimetable()
    }

    fun choose(place: Place) {
        noticeBase = place
        cityNotice = null
        update { p ->
            p.copy(
                manualPlace = place, useGPS = false,
                savedPlaces = if (p.savedPlaces.any { it.isNear(place) }) p.savedPlaces else listOf(place) + p.savedPlaces,
            )
        }
        arrived(place)
    }

    /** The Qibla screen is open near the Kaaba: follow precise fixes until [stopPreciseSpot]. */
    fun startPreciseSpot() {
        if (!sideEffects) return
        dropOldSpot()
        if (!location.hasPermission || !location.isPhoneLocationOn) liveSpot = null
        location.startPrecise { fix ->
            val at = android.os.SystemClock.elapsedRealtime()
            val here = com.prayertimesasia.core.Coordinates(fix.latitude, fix.longitude)
            val old = liveSpot
            if (old == null || Geo.betterFix((at - old.at) / 1000.0, old.accuracy, fix.accuracy.toDouble(),
                    Geo.distanceKm(old.coordinates, here) * 1000)) {
                liveSpot = LiveSpot(here, fix.accuracy.toDouble(), at)
                // The rest of the app only needs to hear about a real move.
                if (prefs.useGPS && fix.accuracy < 1000 && gpsPlace?.isNear(location.offlinePlace(fix)) != true) onLocation(fix)
            }
        }
    }

    /** After two minutes with no fix the person may have walked on, and an old spot is worse than none. */
    fun dropOldSpot() {
        val spot = liveSpot ?: return
        if (android.os.SystemClock.elapsedRealtime() - spot.at > 120_000) liveSpot = null
    }

    fun stopPreciseSpot() = location.stopPrecise()

    /**
     * "Use my location" on the Qibla screen near the Kaaba. The picked place stays in use until a precise fix is
     * here: an older saved place could be another country, and would change the prayer times and alerts.
     * The Qibla screen keeps the precise fixes coming while this waits.
     */
    fun useExactSpot() {
        if (!sideEffects || spotAsk == SpotAsk.ASKING) return
        spotAsk = SpotAsk.ASKING
        val picked = prefs.manualPlace
        val wasGps = prefs.useGPS
        // A new question starts from nothing, so an earlier, sharper fix cannot turn the new ones away.
        if (!wasGps) liveSpot = null
        scope.launch {
            // Also asked when only approximate location is allowed: near the Kaaba that is too rough.
            if (!location.hasPrecisePermission) permissions?.location()
            if (!location.hasPermission) { spotAsk = SpotAsk.REFUSED; return@launch }
            val asked = android.os.SystemClock.elapsedRealtime()
            val spot = withTimeoutOrNull(20_000) {
                // A rough fix can be across a border, so wait for a good one.
                snapshotFlow { liveSpot }.first { it != null && it.accuracy < 1000 && it.at > asked - 5_000 }
            }
            // Another place was picked while waiting. That choice wins.
            if (prefs.useGPS != wasGps || prefs.manualPlace != picked) { spotAsk = SpotAsk.IDLE; return@launch }
            if (spot != null && !prefs.useGPS) {
                val fix = Location("qibla").apply {
                    latitude = spot.coordinates.latitude
                    longitude = spot.coordinates.longitude
                    accuracy = spot.accuracy.toFloat()
                    time = System.currentTimeMillis()
                }
                onLocation(fix)
                update { it.copy(useGPS = true) }
                gpsPlace?.let { arrived(it) }
            }
            spotAsk = if (spot == null) SpotAsk.FAILED else SpotAsk.IDLE
        }
    }

    fun useGPS() {
        update { it.copy(useGPS = true) }
        scope.launch {
            val granted = location.hasPermission || (permissions?.location() ?: false)
            locationRequested = true
            if (granted) location.refresh { onLocation(it) }
        }
        gpsPlace?.let { arrived(it) }
    }

    /** "Check my location again" and pull down to refresh: ask afresh, not from a saved answer. */
    fun recheckLocation() {
        if (!sideEffects || !location.hasPermission) return
        location.refresh { onLocation(it) }
    }

    fun dismissCityNotice() { cityNotice = null }

    /** One quiet line when the city changes, also inside the same country. */
    private fun noticeCityChange(place: Place) {
        if (place.name == "Current location") return
        val before = noticeBase
        noticeBase = place
        if (before == null || before.name == "Current location") return
        if (before.name == place.name && before.isNear(place)) return
        cityNotice = place.name
    }

    /** Does the local authority publish today's Hijri date? Then there is nothing to correct by hand. */
    fun hijriIsPublished(): Boolean {
        val authority = resolver.communityAuthority ?: return false
        return com.prayertimesasia.core.Season.publishedHijri(
            java.time.LocalDate.now(resolver.zone), directories.calendar.monthStarts, authority) != null
    }

    fun refreshLocation() {
        if (sideEffects && prefs.useGPS && location.hasPermission) location.refresh { onLocation(it) }
    }

    /** Home, picked by the user. Also counts as saying "this is home". */
    fun setHome(place: Place) = update { it.copy(home = place, homeConfirmed = true) }

    /** "Yes, this is home" for the home the app guessed. */
    fun confirmHome() = update { it.copy(homeConfirmed = true) }

    /** prayertimesasia://masjid?... from a masjid screen's QR code (or the web app's "Open in the app"). */
    fun openLink(uri: String?) {
        if (uri == null || !uri.startsWith("prayertimesasia:")) return
        MasjidLink.parse(uri)?.let { pendingMasjid = it }
    }

    fun followPendingMasjid() {
        val link = pendingMasjid ?: return
        pendingMasjid = null
        update { it.copy(myMasjid = link) }
    }

    fun forgetMasjid() = update { it.copy(myMasjid = null) }

    /** Picked on the Masjid tab: pinned at the top. Keeps iqamah times a QR code already gave the same masjid. */
    fun chooseMasjid(name: String, c: Coordinates) {
        val old = prefs.myMasjid
        if (old != null && kotlin.math.abs(old.lat - c.latitude) < 0.003 && kotlin.math.abs(old.lng - c.longitude) < 0.003) return
        val place = resolver.activePlace
        update {
            it.copy(myMasjid = MasjidLink(name.take(80), Math.round(c.latitude * 10_000) / 10_000.0, Math.round(c.longitude * 10_000) / 10_000.0,
                place?.timeZoneId ?: java.time.ZoneId.systemDefault().id, place?.countryCode))
        }
    }

    /** Travel mode: notice a new country, remember when we got here, show the welcome card. */
    private fun arrived(place: Place) {
        noticeCityChange(place)
        askKaabaStop(place)
        update { prev ->
            var p = prev
            if (p.home == null && place.countryCode != null && place.name != "Current location") p = p.copy(home = place)
            val code = place.countryCode
            if (code != null && code != p.lastCountryCode) {
                val firstEver = p.lastCountryCode == null
                val stop = TripStop(countryCode = code, countryName = place.countryName ?: code, placeName = place.name,
                    arrived = System.currentTimeMillis())
                p = p.copy(lastCountryCode = code, arrivedAt = System.currentTimeMillis(), stayFrom = place.coordinates, musafirChipDismissed = false,
                    stayLonger = false, wasTraveller = false, arrivalBannerDismissed = firstEver, trip = (listOf(stop) + p.trip).take(30))
            } else if (p.arrivedAt != null && place.name != "Current location") {
                // Same country. Remember where this stay began, and start a new count after a trip of the travel distance (Makkah to Taif).
                val from = p.stayFrom
                if (from == null) p = p.copy(stayFrom = place.coordinates)
                else if (Musafir.startsNewStay(p.home?.coordinates, from, place.coordinates, resolver.musafirRules)) p = restartedStay(p, place)
            }
            p
        }
    }

    private fun restartedStay(p: Preferences, place: Place): Preferences =
        p.copy(arrivedAt = System.currentTimeMillis(), stayFrom = place.coordinates, musafirChipDismissed = false, stayLonger = false, wasTraveller = false)

    /** "Start a new journey from here": the stay count starts again where you are now. Home does not change. */
    fun startNewJourney() {
        val place = resolver.activePlace ?: return
        update { restartedStay(it, place) }
    }

    // MARK: Journey to the Kaaba (core Kaaba.kt). Stays on this phone until it is shared.

    /** The journey under way, if any. */
    val kaabaJourney: Kaaba.Journey? get() = prefs.kaabaJourneys.firstOrNull { it.isActive }

    private val nowMillis: Long get() = now.toEpochMilli()

    private fun replaceKaaba(j: Kaaba.Journey) = update { p -> p.copy(kaabaJourneys = p.kaabaJourneys.map { if (it.id == j.id) j else it }) }

    /** Start from where the phone is now. Only one journey runs at a time; keeps the last 20. */
    fun startKaabaJourney(kind: Kaaba.Kind) {
        val here = resolver.activePlace ?: return
        if (kaabaJourney != null) return
        kaabaAsk = null
        update { it.copy(kaabaJourneys = (listOf(Kaaba.start(kind, Kaaba.Here.of(here), nowMillis)) + it.kaabaJourneys).take(20)) }
    }

    /** "I'm here": marks the place the app asked about, else where the phone is now. */
    fun markKaabaHere() {
        val j = kaabaJourney ?: return
        val here = kaabaAsk ?: resolver.activePlace ?: return
        kaabaAsk = null
        replaceKaaba(Kaaba.markHere(j, Kaaba.Here.of(here), nowMillis))
    }

    /** "Not now" on the question: not asked again in this country. */
    fun dismissKaabaAsk() {
        val j = kaabaJourney
        val code = kaabaAsk?.countryCode
        kaabaAsk = null
        if (j != null) replaceKaaba(Kaaba.markAsked(j, code))
    }

    /** Takes back the last stop (never the first), on the journey under way or the latest one. */
    fun undoKaabaStop() {
        val j = kaabaJourney ?: prefs.kaabaJourneys.firstOrNull() ?: return
        replaceKaaba(Kaaba.undoLast(j))
    }

    fun endKaabaJourney() {
        val j = kaabaJourney ?: return
        replaceKaaba(j.copy(doneAt = nowMillis))
    }

    fun deleteKaabaJourney(id: String) = update { p -> p.copy(kaabaJourneys = p.kaabaJourneys.filter { it.id != id }) }

    private fun askKaabaStop(place: Place?) {
        if (place == null || place.name == "Current location") return
        // Back home, or the journey went quiet: end it so it never asks again.
        if (Kaaba.shouldEnd(kaabaJourney, Kaaba.Here.of(place), nowMillis)) { endKaabaJourney(); kaabaAsk = null; return }
        if (Kaaba.shouldAsk(kaabaJourney, Kaaba.Here.of(place))) kaabaAsk = place
    }

    // MARK: Fair calendar (core Rugs.kt)

    fun canEditDay(key: String): Boolean = resolver.fairState(key, now) == Rugs.DayState.OPEN

    /** Sets the first day of the count, the day the 5 threads a day cap starts, and the latest day seen. Safe to call any time. */
    fun ensureTrackerStart() = update { p ->
        val today = resolver.dayKey(now)
        val start = p.trackerStart ?: Rugs.startDay(p.prayedLog.keys + p.excusedDays + p.sunnahLog.keys, today)
        val from = p.fairFrom ?: today
        val seen = Rugs.nextLastSeen(today, p.trackerLastSeen)
        if (start == p.trackerStart && from == p.fairFrom && seen == p.trackerLastSeen) p
        else p.copy(trackerStart = start, fairFrom = from, trackerLastSeen = seen)
    }

    /**
     * Has this prayer's time come? Earlier days yes, later days no, today once its start time has passed.
     * A prayer can only be ticked once it has started. Taking a tick off is always allowed.
     */
    fun hasStarted(prayer: Prayer, key: String, at: Instant = now): Boolean {
        val today = resolver.dayKey(at)
        if (key < today) return true
        if (key > today) return false
        val start = resolver.day(at, 0)?.times?.get(prayer) ?: return true
        return !start.isAfter(at)
    }

    /** Tick or untick a prayer on a day inside the window (the month page's day sheet). [madeUp] keeps the made up mark. */
    fun setPrayerOnDay(prayer: Prayer, key: String, prayed: Boolean, madeUp: Boolean) = update { p ->
        if (!canEditDay(key)) return@update p
        if (prayed && !hasStarted(prayer, key)) return@update p
        val ticked = p.prayedLog[key] ?: emptySet()
        val set = if (prayed) ticked + prayer else ticked - prayer
        val made = (p.madeUpLog[key] ?: emptySet()).let { if (prayed && madeUp) it + prayer else it - prayer }
        p.copy(
            prayedLog = if (set.isEmpty()) p.prayedLog - key else p.prayedLog + (key to set),
            madeUpLog = if (made.isEmpty()) p.madeUpLog - key else p.madeUpLog + (key to made),
        )
    }

    /** Set or clear a rest day on a day inside the window. */
    fun setRestOnDay(key: String, rest: Boolean) = update { p ->
        if (!Rugs.canSetRest(resolver.fairState(key, now)) || (key in p.excusedDays) == rest) return@update p
        p.withWomensDays(womensDays(p).toggleExcused(key, resolver::isRamadanKey))
    }

    /** "Made up today": one earlier prayer made up today. Weaves a thread only while today has room. Never shown as missed. */
    fun addMadeUpToday() = update { p ->
        val key = resolver.trackerToday(now)
        if (!canEditDay(key)) return@update p
        p.copy(madeUpToday = p.madeUpToday + (key to ((p.madeUpToday[key] ?: 0) + 1).coerceAtMost(Prayer.obligatory.size)))
    }

    fun removeMadeUpToday() = update { p ->
        val key = resolver.trackerToday(now)
        val n = p.madeUpToday[key] ?: return@update p
        p.copy(madeUpToday = if (n > 1) p.madeUpToday + (key to n - 1) else p.madeUpToday - key)
    }

    // MARK: Choosing the next rug

    /** Pick the rug that comes after the one weaving now. The rug weaving now never changes. */
    fun chooseRug(id: String) = update { p ->
        val r = Rugs.byId(id) ?: return@update p
        val order = resolver.rugOrder()
        val finished = Rugs.progress(resolver.rugThreads(now)).finished
        val done = resolver.finishedRugs(now)
        val current = resolver.rugAt(finished)
        if (r.ramadan || r.id == current?.id || r in done || !Rugs.isOpen(r, p.home?.countryCode ?: resolver.activePlace?.countryCode, done, order)) return@update p
        p.copy(rugChosen = Rugs.choosing(id, finished + 1, order, p.rugChosen))
    }

    fun surpriseRug() {
        val order = resolver.rugOrder()
        val done = resolver.finishedRugs(now)
        val home = prefs.home?.countryCode ?: resolver.activePlace?.countryCode
        val finished = Rugs.progress(resolver.rugThreads(now)).finished
        val r = Rugs.surprise(order.filter { Rugs.isOpen(it, home, done, order) }, done, resolver.rugAt(finished)) { (0 until it).random() } ?: return
        chooseRug(r.id)
    }

    // MARK: Tracker

    /** A tap ticks a prayer as prayed on time, or takes the tick away (made up or not). */
    fun togglePrayed(prayer: Prayer, on: Instant) {
        if (prayer !in prefs.prayedLog[resolver.dayKey(on)].orEmpty() && !hasStarted(prayer, resolver.dayKey(on))) return
        if (sideEffects) com.prayertimesasia.app.data.EventLog.record(context, com.prayertimesasia.app.data.EventLog.Event.TRACKER_TICKED)
        setPrayed(prayer, on, madeUp = false)
    }

    /** Press and hold: ticks a prayer as made up (qada). On a made up prayer it takes the tick away. */
    fun toggleMadeUp(prayer: Prayer, on: Instant) = setPrayed(prayer, on, madeUp = true)

    private fun setPrayed(prayer: Prayer, on: Instant, madeUp: Boolean) = update { p ->
        val key = resolver.dayKey(on)
        if (!canEditDay(key)) return@update p
        val ticked = (p.prayedLog[key] ?: emptySet())
        if (prayer !in ticked && !hasStarted(prayer, key)) return@update p
        val wasMadeUp = prayer in (p.madeUpLog[key] ?: emptySet())
        // Tap on a ticked prayer unticks it. Hold on a made up prayer unticks it. Hold on an on time tick turns it into made up.
        val remove = prayer in ticked && (!madeUp || wasMadeUp)
        val set = if (remove) ticked - prayer else ticked + prayer
        val made = (p.madeUpLog[key] ?: emptySet()).let { if (remove || !madeUp) it - prayer else it + prayer }
        var log = if (set.isEmpty()) p.prayedLog - key else p.prayedLog + (key to set)
        var madeLog = if (made.isEmpty()) p.madeUpLog - key else p.madeUpLog + (key to made)
        var archived = p.rugArchived
        // Keep about a year of history. Threads of days that fall off the end move to the archive, so the collection never shrinks.
        while (log.size > 400) {
            val oldest = log.keys.min()
            if (oldest !in p.excusedDays) archived += Rugs.dayThreads(log[oldest].orEmpty().count { it in Prayer.obligatory }, false)
            log = log - oldest
            madeLog = madeLog - oldest
        }
        // The first tick shows the person has found it, so the tick tip on the Prayer screen never comes back.
        p.copy(prayedLog = log, madeUpLog = madeLog, rugArchived = archived, tickTipSeen = p.tickTipSeen || !remove)
    }

    /** Tick or untick a sunnah. Only used while the tracker is on. Kept apart from the five so streaks and the Ramadan count never see it. */
    fun setSunnah(id: Sunnah.Id, on: Instant, done: Boolean) = update { p ->
        val key = resolver.dayKey(on)
        if (!canEditDay(key)) return@update p
        val set = (p.sunnahLog[key] ?: emptySet()).let { if (done) it + id.key else it - id.key }
        var log = if (set.isEmpty()) p.sunnahLog - key else p.sunnahLog + (key to set)
        var archived = p.sunnahArchived
        while (log.size > 400) {
            val oldest = log.keys.min()
            archived += Sunnah.dayThreads(log[oldest].orEmpty().size, resolver.isRamadanKey(oldest))
            log = log - oldest
        }
        p.copy(sunnahLog = log, sunnahArchived = archived)
    }

    /** Pick the Ramadan rug to work toward. Locked from the 21st night, and once one is earned. */
    fun pickRamadanRug(rugId: String) = update { p ->
        if (!Rugs.RAMADAN_EARNING_ENABLED) return@update p
        val r = resolver.ramadanRug(now) ?: return@update p
        if (!r.canPick || r.earned != null) return@update p
        p.copy(ramadanPicks = p.ramadanPicks + (r.year to rugId))
    }

    /** On the last day of Ramadan the picked rug is added to the collection if enough days counted. Safe to call any time. */
    fun settleRamadanRug() = update { p ->
        if (!Rugs.RAMADAN_EARNING_ENABLED) return@update p
        val r = resolver.ramadanRug(now) ?: return@update p
        val grant = Rugs.grant(r) ?: return@update p
        p.copy(ramadanEarned = p.ramadanEarned + (r.year to grant))
    }

    /** Pause for haid, nifas or illness: today and every day until it's ended count as excused, so the streak waits.
     *  In Ramadan the paused days read as "Period" in the fast record too. */
    fun pauseTracker(on: Instant) = update { it.copy(trackerPausedSince = resolver.dayKey(on)) }

    /** End the pause: the paused days are kept as excused days, today included, and as "Period" fasts in Ramadan. */
    fun endTrackerPause(on: Instant) = update { p ->
        if (p.trackerPausedSince == null) return@update p
        p.withWomensDays(womensDays(p).endPause(resolver.dayKey(on), resolver::isRamadanKey)).copy(restEndedAt = resolver.dayKey(on))
    }

    /** "Just today": in Ramadan it marks that fast "Period" too, and again undoes both. */
    fun toggleExcused(on: Instant) = update { p ->
        // A rest day can only be set inside the window or from today on, never far back.
        if (!Rugs.canSetRest(resolver.fairState(resolver.dayKey(on), now))) return@update p
        p.withWomensDays(womensDays(p).toggleExcused(resolver.dayKey(on), resolver::isRamadanKey))
    }

    // MARK: Ramadan

    /** Marks how a day's fast went; null clears it. "Period" pauses the tracker too, and changing it back undoes both. Keeps about two years. */
    fun setFast(key: String, mark: com.prayertimesasia.core.FastMark?) = update { p ->
        val w = womensDays(p).setFast(key, mark, resolver.dayKey(Instant.now()), resolver::isRamadanKey)
        var log = w.fastLog
        if (log.size > 800) log = log - log.keys.min()
        p.withWomensDays(w.copy(fastLog = log))
    }

    private fun womensDays(p: Preferences) = com.prayertimesasia.core.WomensDays(p.fastLog, p.excusedDays, p.trackerPausedSince)
    private fun Preferences.withWomensDays(w: com.prayertimesasia.core.WomensDays) =
        copy(fastLog = w.fastLog, excusedDays = w.excusedDays, trackerPausedSince = w.trackerPausedSince)

    fun setTarawihRakaat(n: Int) = update { it.copy(tarawihRakaat = n.takeIf { v -> v in com.prayertimesasia.core.Tarawih.CHOICES }) }
    /** The counter reached the total: tick tonight's Tarawih (never unticks). */
    fun markTarawih(key: String) = update { p -> if (key in p.tarawihLog) p else p.copy(tarawihLog = p.tarawihLog + key) }
    fun toggleTarawih(key: String) = update { p -> p.copy(tarawihLog = if (key in p.tarawihLog) p.tarawihLog - key else p.tarawihLog + key) }
    fun toggleJuz(key: String) = update { p -> p.copy(quranLog = if (key in p.quranLog) p.quranLog - key else p.quranLog + key) }

    /** A Ramadan or Haram alert switch: asks for notification permission when turned on. */
    fun setRamadanAlert(on: Boolean, apply: (Preferences, Boolean) -> Preferences) {
        if (!on) { update { apply(it, false) }; return }
        scope.launch {
            val granted = permissions?.notifications() ?: true
            update { apply(it, granted) }
        }
    }

    // MARK: Alerts

    /** Asks for notification permission when needed, then turns alerts on for [prayers]. */
    fun enableAlerts(prayers: Set<Prayer>? = null) {
        scope.launch {
            val granted = permissions?.notifications() ?: true
            if (!granted) return@launch
            update { it.copy(notificationsEnabled = true, notifyPrayers = prayers ?: it.notifyPrayers) }
        }
    }

    /** "Notify me for all 5 prayers": every prayer that is Off goes to Notify; one on Alarm stays on Alarm. */
    fun notifyAllFive() {
        update { it.withNotifyAllFive() }
        scope.launch { permissions?.notifications() }
    }

    /**
     * New installs have alerts on, so ask the phone once, after the welcome screen, if it may show them.
     * The answer is the phone's; the choice stays and "Check my phone" explains how to change it.
     */
    private fun askNotificationsOnce() {
        if (!sideEffects || !prefs.hasOnboarded || !prefs.notificationsEnabled) return
        val install = context.getSharedPreferences("install", Context.MODE_PRIVATE)
        if (install.getBoolean("notificationsAsked", false)) return
        install.edit().putBoolean("notificationsAsked", true).apply()
        scope.launch { if (permissions?.notifications() == true) rescheduleAlerts() }
    }

    /** Once after setup, ask about "Follow me when I travel" (Turn on is the main button). It stays in Settings either way. */
    fun askTravelOnce() {
        if (!TRAVEL_FOLLOW_AVAILABLE || !sideEffects || !prefs.hasOnboarded || prefs.followTravel) return
        val install = context.getSharedPreferences("install", Context.MODE_PRIVATE)
        if (install.getBoolean("travelAsked", false)) return
        install.edit().putBoolean("travelAsked", true).apply()
        showTravelAsk = true
    }

    /**
     * Once, on Oppo, Realme, Vivo and Xiaomi phones only, and only when an alert is on: offer the short guide that stops the phone's
     * battery tools from silencing the azan. "Not now" asks once more after 7 days, then never. "I did this" ends it. It stays in Check my phone.
     */
    fun askPhoneMakerOnce(now: Long = System.currentTimeMillis()) {
        if (!sideEffects || !prefs.hasOnboarded || phoneMakerGuide != null) return
        val maker = PhoneMaker.detect() ?: return
        if (Prayer.entries.none { prefs.alertMode(it) != com.prayertimesasia.core.AlertMode.OFF }) return
        val install = context.getSharedPreferences("install", Context.MODE_PRIVATE)
        val asks = install.getInt("makerGuideAsks", 0)
        if (asks >= 2 || now < install.getLong("makerGuideNext", 0L)) return
        install.edit().putInt("makerGuideAsks", asks + 1).putLong("makerGuideNext", now + 7L * 24 * 3600 * 1000).apply()
        phoneMakerGuide = PhoneMakerAsk(maker, firstTime = true)
    }

    /** Opened by hand from Check my phone: straight to the steps. */
    fun openPhoneMakerGuide() {
        PhoneMaker.detect()?.let { phoneMakerGuide = PhoneMakerAsk(it, firstTime = false) }
    }

    /** "I did this": never ask by itself again. */
    fun phoneMakerGuideDone() {
        context.getSharedPreferences("install", Context.MODE_PRIVATE).edit().putInt("makerGuideAsks", 2).apply()
    }

    /** "Reminder before prayer": asks for notification permission, then rings [minutes] before each chosen prayer. */
    fun enableReminder(minutes: Int = AlarmScheduler.DEFAULT_REMINDER_MINUTES) {
        scope.launch {
            val granted = permissions?.notifications() ?: true
            if (!granted) return@launch
            update { it.copy(reminderMinutesBefore = minutes) }
        }
    }

    /** "Remind me when I am out": asks for notification permission first, then turns it on or off. */
    fun setAwayReminder(on: Boolean) {
        scope.launch {
            if (on && permissions?.notifications() == false) return@launch
            update { it.copy(awayReminder = on) }
        }
    }

    fun setAwayMinutes(prayer: com.prayertimesasia.core.Prayer, minutes: Int) =
        update { it.copy(awayMinutes = it.awayMinutes + (prayer.raw to minutes)) }

    fun setEndMinutes(prayer: com.prayertimesasia.core.Prayer, minutes: Int) {
        scope.launch {
            if (minutes > 0 && permissions?.notifications() == false) return@launch
            update { it.copy(endMinutes = it.endMinutes + (prayer.raw to minutes)) }
        }
    }

    /** The Subuh alarm: asks for notification permission first (the alarm rings as one). */
    fun setWakeUp(timing: com.prayertimesasia.core.WakeUpTiming) {
        scope.launch {
            permissions?.notifications()
            update { it.copy(wakeUp = timing) }
        }
    }

    /** The earlier sahur alarm, as [setWakeUp]. */
    fun setSahurAlarm(timing: com.prayertimesasia.core.SahurTiming) {
        scope.launch {
            permissions?.notifications()
            update { it.copy(sahurAlarm = timing) }
        }
    }

    /** An alarm for one of the other four prayers, as [setWakeUp]; null turns it off. */
    fun setPrayerAlarm(prayer: com.prayertimesasia.core.Prayer, timing: com.prayertimesasia.core.PrayerAlarmTiming?) {
        scope.launch {
            if (timing != null) permissions?.notifications() else stopRinging()
            update { it.withAlarm(prayer, timing) }
        }
    }

    /** Subuh alarm Off; anything ringing or snoozed stops too. */
    fun turnOffWakeUp() {
        stopRinging()
        update { it.copy(wakeUp = null) }
    }

    /** Sahur alarm Off; anything ringing or snoozed stops too. */
    fun turnOffSahurAlarm() {
        stopRinging()
        update { it.copy(sahurAlarm = null) }
    }

    /** Every alarm Off in one tap, and anything ringing or snoozed stops now. */
    fun turnOffAllAlarms() {
        stopRinging()
        update { p ->
            com.prayertimesasia.core.PrayerAlarmTiming.prayers.fold(p.copy(wakeUp = null, sahurAlarm = null, jumuahLeaveAlarm = false)) { acc, prayer -> acc.withAlarm(prayer, null) }
        }
    }

    /** Stops what is ringing or snoozed (the planned alarms stay). */
    fun stopRinging() {
        if (sideEffects) AlarmScheduler.stopRinging(context)
        snoozeTick++
    }

    /** Bumped when a snooze is stopped, so the alarm sheet looks again. */
    var snoozeTick by mutableStateOf(0)

    /** "Ring as an alarm" for the leave reminder, like the other alarms. Off also stops it if it is ringing. */
    fun setJumuahLeaveAlarm(on: Boolean) {
        scope.launch {
            if (on) permissions?.notifications() else stopRinging()
            update { it.copy(jumuahLeaveAlarm = on) }
        }
    }

    /** "Leave for Jumaat": asks for notification permission, then reminds [minutes] before Jumaat on Fridays. */
    fun enableJumuahReminder(minutes: Int) {
        scope.launch {
            val granted = permissions?.notifications() ?: true
            if (!granted) return@launch
            update { it.copy(jumuahReminderMinutes = minutes) }
        }
    }

    /** Azan, Notification, Alarm or Off for one prayer (Alerts and alarms). Asks for permission when something turns on. */
    fun setAlertChoice(prayer: Prayer, choice: com.prayertimesasia.core.AlertChoice) {
        if (prayer == Prayer.FAJR && choice != com.prayertimesasia.core.AlertChoice.OFF && prefs.littleSurprises) fajrSetCount++
        if (choice == com.prayertimesasia.core.AlertChoice.OFF) {
            stopRinging()
            update { it.withAlertChoice(choice, prayer) }
            return
        }
        scope.launch {
            permissions?.notifications()
            update { it.withAlertChoice(choice, prayer) }
        }
    }

    /** Off, Notify or Alarm for one prayer (Alerts and alarms). Asks for permission when something turns on. */
    fun setAlertMode(prayer: Prayer, mode: com.prayertimesasia.core.AlertMode) {
        if (prayer == Prayer.FAJR && mode != com.prayertimesasia.core.AlertMode.OFF && prefs.littleSurprises) fajrSetCount++
        if (mode == com.prayertimesasia.core.AlertMode.OFF) {
            stopRinging()
            update { it.withAlertMode(mode, prayer) }
            return
        }
        scope.launch {
            permissions?.notifications()
            update { it.withAlertMode(mode, prayer) }
        }
    }

    /**
     * "Send a test alert": a sample alert about 3 seconds later, the way a real one arrives, with the
     * azan when that sound is on. False when the phone will not show alerts (the page says so).
     */
    suspend fun sendTestAlert(title: String, body: String): Boolean {
        if (permissions?.notifications() == false) return false
        if (!com.prayertimesasia.app.alarms.Notifications.canPost(context)) return false
        scope.launch {
            delay(3000)
            val quiet = prefs.buzzOnly
            val sound = if (prefs.azanSound && !quiet && com.prayertimesasia.app.alarms.Azan.isAvailable(context)) AlarmScheduler.Sound.AZAN else AlarmScheduler.Sound.STANDARD
            com.prayertimesasia.app.alarms.Notifications.post(context, "test", title, body, AlarmScheduler.Kind.PRAYER, sound, silent = quiet)
        }
        return true
    }

    /** "Set for all prayers": one level for the five prayers, and an optional early reminder. Asks for permission when something turns on. */
    fun setAllFive(level: com.prayertimesasia.core.AllLevel, early: Int?, includeFajr: Boolean) {
        if (level == com.prayertimesasia.core.AllLevel.OFF) {
            stopRinging()
            update { it.withAllFive(level, early, includeFajr) }
            return
        }
        scope.launch {
            permissions?.notifications()
            update { it.withAllFive(level, early, includeFajr) }
        }
    }

    /** The bell on the Prayer screen: Off, then Notify, then Alarm. */
    fun cycleAlert(prayer: Prayer) = setAlertChoice(prayer, prefs.nextAlertChoice(prayer, com.prayertimesasia.app.alarms.Azan.isAvailable(context)))

    /** What a bell tap on the Prayer screen just set, and the settings from before it for Undo. */
    class BellNote(val prayer: Prayer, val choice: com.prayertimesasia.core.AlertChoice, val before: Preferences)

    /** The short note at the bottom of the Prayer screen after a bell tap. Lives in memory only. */
    var bellNote by mutableStateOf<BellNote?>(null)

    /** A bell tap on a prayer row: the next choice, as [cycleAlert], and a note that says what it did. */
    fun bellTap(prayer: Prayer) {
        val before = prefs
        val next = before.nextAlertChoice(prayer, com.prayertimesasia.app.alarms.Azan.isAvailable(context))
        bellNote = BellNote(prayer, next, before)
        setAlertChoice(prayer, next)
    }

    /** Undo on the bell note: that prayer's alert exactly as it was before the tap, planned again like any change. */
    fun undoBell(note: BellNote) {
        bellNote = null
        if (prefs.withAlertOf(note.before, note.prayer).alertMode(note.prayer) == com.prayertimesasia.core.AlertMode.OFF) stopRinging()
        update { it.withAlertOf(note.before, note.prayer) }
    }

    /** Off, Notify or Alarm for Leave for Jumaat. */
    fun setFridayMode(mode: com.prayertimesasia.core.AlertMode) {
        if (mode == com.prayertimesasia.core.AlertMode.OFF) {
            stopRinging()
            update { it.withFridayMode(mode) }
            return
        }
        scope.launch {
            permissions?.notifications()
            update { it.withFridayMode(mode) }
        }
    }

    fun rescheduleAlerts() {
        if (!sideEffects) return
        AlarmScheduler.reschedule(context, resolver)
        scope.launch { WidgetUpdater.updateAll(context) }
    }

    // MARK: Lifecycle

    /** Downloads this year's official table for where you are (and next year's in December). */
    fun refreshOfficialTimetable() {
        if (!sideEffects && !demoLive) return
        val r = resolver
        if (r.officialSource == null) return
        val today = LocalDate.now(r.zone)
        val years = if (today.monthValue == 12) listOf(today.year, today.year + 1) else listOf(today.year)
        scope.launch {
            var changed = false
            for (y in years) r.officialSourceIn(y)?.let { changed = official.ensure(it, y) || changed }
            if (changed) rescheduleAlerts()
        }
    }

    fun appBecameActive() {
        tick()
        if (!sideEffects) return
        refreshLocation()
        refreshOfficialTimetable()
        val h = resolver.hijriOf(now)
        scope.launch {
            directories.refreshIfStale(soon = (h.month == 8 || h.month == 9) && h.day >= 28)
            rescheduleAlerts()
        }
        rescheduleAlerts()
        askNotificationsOnce()
        countOpen()
        countOpenDay()
    }

    /** Counts separate days the app was opened, on this phone only (for the review line and star box). */
    private fun countOpenDay() {
        if (!prefs.hasOnboarded) return
        val d = java.time.LocalDate.now()
        val key = "${d.year}-${d.monthValue}-${d.dayOfMonth}"
        if (prefs.lastOpenDay == key) return
        update { it.copy(lastOpenDay = key, openDayCount = it.openDayCount + 1) }
    }

    private val usage by lazy { UsageCounter(context) }

    /** Anonymous count of this open, a few seconds in so the GPS place has usually arrived. */
    private fun countOpen() {
        if (!prefs.shareUsage || !prefs.hasOnboarded) return
        scope.launch {
            delay(8_000)
            if (prefs.shareUsage) usage.countOpen(resolver.activePlace)
        }
    }

    private val usageOn: Boolean get() = prefs.shareUsage && prefs.hasOnboarded && sideEffects && fixedNow == null

    /** Minutes on screen, opens and screens used today, sent as one summary the next day. */
    fun usageVisible(visible: Boolean) {
        if (!visible) { if (sideEffects) usage.tallyStop(); return }
        if (!usageOn) return
        scope.launch { usage.tallyStart(resolver.activePlace, prefs) }
        usageScreen(selectedTab)
    }

    /** Something done today worth counting (Qibla compass on, a Falak tool opened). Checks Settings first. */
    fun usageAction(action: String) {
        if (usageOn) usage.tallyAction(action)
    }

    private fun usageScreen(tab: Tab) {
        if (usageOn) usage.tallyScreen(tab.name.lowercase())
    }

    /** Anonymous count of a Barakah Picks card seen (once a day) or tapped (docs/community-cards.md). */
    fun countCard(event: UsageCounter.CardEvent, card: CommunityCard, placement: String) {
        if (!prefs.shareUsage || !sideEffects || fixedNow != null) return
        scope.launch { usage.countCard(event, card, placement, resolver.activePlace) }
    }

    /** The day [offset] days from today, or today. */
    fun day(offset: Int = 0): PrayerDay? = resolver.day(now, offset)

    /** Where the user lives, for which of the makers' offers is relevant: home country, else where they are now. */
    val offerCountry: String get() = prefs.home?.countryCode ?: resolver.profile.code
}

/** Which phone maker the guide is for, and whether it opens on the short question (first time) or the steps. */
data class PhoneMakerAsk(val maker: PhoneMaker, val firstTime: Boolean)
