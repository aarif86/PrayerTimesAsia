package com.prayertimesasia.core

import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlin.math.abs
import kotlin.math.max

/**
 * Where you are, which rules apply there, and the day's times - the iOS
 * AppModel's logic without any UI, so the app, the alarms and the widgets all
 * agree. Immutable: build a new one when anything changes.
 */
class Resolver(
    val prefs: Preferences,
    /** The place resolved from the latest GPS fix. */
    val gpsPlace: Place? = null,
    /** A downloaded official table row, if cached. */
    private val officialTimes: (OfficialSource, Int, Int, Int) -> Map<Prayer, String>? = { _, _, _, _ -> null },
    val mosques: MosqueDataset = MosqueDataset.empty,
    /** The phone's language and region, for your names when you haven't chosen. */
    private val locale: java.util.Locale = java.util.Locale.getDefault(),
    private val systemZone: ZoneId = ZoneId.systemDefault(),
    /** Ramadan and Eid announcements from data/calendar.json. */
    val announcements: List<CalendarAnnouncement> = emptyList(),
    /** The authority's published Islamic calendar (month starts) from data/calendar.json. */
    val monthStarts: List<MonthStart> = emptyList(),
) {
    /**
     * The language of the app's own words (Ramadan page, alert lines, hadith cards, widgets): the app's
     * language, Malay or Indonesian only when the phone or the app language setting says so, else English.
     * Never the prayer names setting, which only changes how Fajr or Subuh is written.
     */
    val appLang: RamadanContent.Lang
        get() = when (locale.language.lowercase()) { "ms" -> RamadanContent.Lang.MS; "in", "id" -> RamadanContent.Lang.ID; else -> RamadanContent.Lang.EN }

    val activePlace: Place? get() = if (prefs.useGPS) gpsPlace ?: prefs.manualPlace else prefs.manualPlace

    val profile: CountryProfile get() = activePlace?.profile ?: AsiaRegions.fallback

    val method: CalculationMethod
        get() = CalculationMethod.withId(prefs.methodOverrideId)?.let(profile::here) ?: profile.method

    val isMethodAutomatic: Boolean get() = prefs.methodOverrideId == null
    /** Whose times these are, in plain words (official timetable, the authority's method, or a standard one). */
    val sourceSummary: String get() = Official.summary(officialSource) ?: profile.sourceSummary(method, pinned = !isMethodAutomatic)
    /** The same in one sentence or two, for the welcome card. */
    val sourceShort: String get() = Official.summary(officialSource, short = true) ?: profile.sourceSummary(method, pinned = !isMethodAutomatic, short = true)
    val asrSchool: AsrSchool get() = prefs.asrOverride ?: profile.asr

    /** Your prayer names, from your phone's language (English unless it has names in it), not from where you are. */
    val naming: NamingStyle get() = prefs.namingOverride ?: personalNaming
    val personalNaming: NamingStyle get() = NamingStyle.personal(locale)
    /** The words used where you are (the masjid's signs). */
    val localNaming: NamingStyle get() = profile.naming

    /** The local word for a prayer, when it differs from yours. */
    fun localName(prayer: Prayer, time: Instant): String? {
        if (!prefs.showLocalNames || localNaming == naming) return null
        // At home you already know the local words; the hint is for travel.
        if (prefs.home?.countryCode == profile.code) return null
        val local = prayer.name(localNaming, isFriday(time))
        return if (local == prayer.name(naming, isFriday(time))) null else local
    }

    /** Whose Ramadan and Eid dates you follow (calendar sanad). */
    val communityAuthority: String?
        get() = prefs.communityAuthority
            ?: CalendarSanad.defaultAuthority((prefs.home ?: activePlace)?.profile?.code ?: profile.code)

    val zone: ZoneId get() = activePlace?.zone ?: systemZone

    val musafirRules: Musafir.Rules
        get() = Musafir.Rules(asrSchool, if (asrSchool == AsrSchool.HANAFI) 78.0 else prefs.musafirThresholdKm)

    fun daysHere(now: Instant): Int {
        val arrived = prefs.arrivedAt ?: return 0
        // Calendar days, so the day you arrive is day 0 and does not count.
        return max(0, ChronoUnit.DAYS.between(Instant.ofEpochMilli(arrived).atZone(systemZone).toLocalDate(), now.atZone(systemZone).toLocalDate()).toInt())
    }

    /** Null until home is set and confirmed, so a guessed home never says "traveller" or "home" by mistake. */
    fun musafirStatus(now: Instant): Musafir.Status? {
        val place = activePlace ?: return null
        if (!prefs.homeConfirmed) return null
        return Musafir.status(prefs.home?.coordinates, place.coordinates, daysHere(now), musafirRules, prefs.stayLonger)
    }

    /** The official table that applies here (MUIS / JAKIM / Kemenag), if any. */
    val officialSource: OfficialSource?
        get() = activePlace?.let { Official.source(it, method, prefs.jakimZoneOverride) }

    /** Your masjid, when the place shown is within reach of it (not while travelling). */
    val myMasjidHere: MasjidLink?
        get() {
            val m = prefs.myMasjid ?: return null
            val place = activePlace ?: return null
            return if (Geo.distanceKm(m.coordinates, place.coordinates) <= MasjidLink.RADIUS_KM) m else null
        }

    /** The mosque profile (Grade B) covering where you are, if any. */
    val nearbyMosque: MosqueProfile? get() = activePlace?.let { mosques.profile(it.coordinates) }

    /**
     * Official table (A) → nearby mosque's own timetable (B) → calculation with
     * the country's method (D; A when the method itself is the authority's exact
     * published rule, as with Umm al-Qura).
     */
    fun day(containing: Instant): PrayerDay? {
        val place = activePlace ?: return null
        val mosque = mosques.profile(place.coordinates)
        val zone = place.zone
        val computed = PrayerEngine.compute(containing, zone, place.coordinates, method, asrSchool)
        val source = officialSource
        val table = source?.let { officialTimes(it, computed.year, computed.month, computed.day) }
        val tableTimes = table?.let { times(it, computed, zone, keepAsrFrom = if (asrSchool == AsrSchool.HANAFI) computed else null) }
        var result: PrayerDay
        if (source != null && tableTimes != null) {
            result = PrayerDay(computed.year, computed.month, computed.day, tableTimes,
                officialSource = source.label, grade = SourceGrade.OFFICIAL)
            val mosqueMethod = mosque?.method
            if (mosque != null && mosqueMethod != null) {
                val theirs = PrayerEngine.compute(containing, zone, place.coordinates, mosqueMethod,
                    prefs.asrOverride ?: mosque.asrSchool ?: asrSchool)
                val alt = disagreements(result, theirs)
                result = result.copy(alternate = alt, alternateSource = if (alt.isEmpty()) null else mosque.name)
            }
        } else if (isMethodAutomatic && mosque?.method != null) {
            result = PrayerEngine.compute(containing, zone, place.coordinates, mosque.method!!,
                prefs.asrOverride ?: mosque.asrSchool ?: asrSchool)
            result = result.copy(grade = mosque.grade, officialSource = "${mosque.name} timetable")
        } else {
            result = computed.copy(grade = if (method.id == "ummalqura") SourceGrade.OFFICIAL else SourceGrade.CALCULATED)
        }
        // "Match my masjid": only on times worked out on this phone, never on a published timetable.
        if (Nudge.allowed(timeKind(result))) result = Nudge.apply(result, prefs.prayerNudge)
        // Jamaah: your own masjid first, else a published masjid profile here.
        val jamaahFrom = myMasjidHere?.profile ?: mosque
        if (jamaahFrom != null) {
            result = result.copy(
                mosqueName = jamaahFrom.name,
                jamaah = jamaahFrom.jamaahTimes(result, zone, isFriday(result.time(Prayer.DHUHR))),
            )
        }
        return result
    }

    /** The next obligatory prayer (or sunrise, which ends Subuh) after [now]. */
    fun next(after: Instant): Pair<Prayer, Instant>? {
        val today = day(after) ?: return null
        today.ordered.firstOrNull { it.second > after }?.let { return it }
        val tomorrow = day(after, 1) ?: return null
        return Prayer.FAJR to tomorrow.time(Prayer.FAJR)
    }

    /** The period we're in: the last time that has passed (Isha carries over past midnight). */
    fun current(at: Instant): Pair<Prayer, Instant>? {
        val today = day(at) ?: return null
        today.ordered.lastOrNull { it.second <= at }?.let { return it }
        val yesterday = day(at, -1) ?: return null
        return Prayer.ISHA to yesterday.time(Prayer.ISHA)
    }

    /**
     * The prayer day [offset] local days from the one containing [now]. Steps by
     * calendar day, so a 23 or 25 hour day (clocks changing) is never skipped or counted twice.
     */
    fun day(now: Instant, offset: Int): PrayerDay? {
        if (offset == 0) return day(now)
        val local = now.atZone(zone).toLocalDate().plusDays(offset.toLong())
        return day(local.atTime(LocalTime.NOON).atZone(zone).toInstant())
    }

    /** The prayer open now and when its time runs out; null between sunrise and Zohor. */
    fun window(now: Instant): PrayerWindow? {
        val today = day(now, 0) ?: return null
        val yesterday = day(now, -1) ?: return null
        val tomorrow = day(now, 1) ?: return null
        return PrayerWindow.open(now, yesterday, today, tomorrow)
    }

    /** Minutes past local midnight at the active place. */
    fun minuteOfDay(instant: Instant): Int = instant.atZone(zone).let { it.hour * 60 + it.minute }

    fun inQuietHours(instant: Instant): Boolean = PrayerWindow.inQuietHours(minuteOfDay(instant), prefs.quietFrom, prefs.quietTo)

    /** Quiet hours and "Buzz only". Subuh always keeps its sound: it is a wake up. */
    fun isSilent(instant: Instant, prayer: Prayer): Boolean = when {
        prefs.buzzOnly -> true
        prayer == Prayer.FAJR -> false
        else -> prefs.quietHours && inQuietHours(instant)
    }

    /** A time of day given as minutes past midnight, "11:00 PM" or "23:00". */
    fun clock(minutes: Int): String {
        val h = (minutes / 60) % 24
        val m = fmt("%02d", minutes % 60)
        if (prefs.use24Hour) return fmt("%02d:%s", h, m)
        return "${if (h % 12 == 0) 12 else h % 12}:$m ${if (h < 12) "AM" else "PM"}"
    }

    /** The traveller concession (shorten and join) can still hold at this time. */
    fun concessionHolds(time: Instant, now: Instant): Boolean {
        if (!prefs.musafirEnabled || prefs.stayLonger) return false
        if (musafirStatus(now)?.isTraveller != true) return false
        val arrived = prefs.arrivedAt ?: return false
        val last = Musafir.lastDay(Instant.ofEpochMilli(arrived).atZone(zone).toLocalDate(), musafirRules)
        return time.isBefore(last.plusDays(1).atStartOfDay(zone).toInstant())
    }

    /** The join choice for this prayer at this time, only while the traveller concession can hold (Shafi'i, not Hanafi). */
    fun joinPlanFor(prayer: Prayer, time: Instant, now: Instant): Musafir.JoinKind? {
        if (prefs.joinChoice == JoinChoice.NONE || asrSchool == AsrSchool.HANAFI || !concessionHolds(time, now)) return null
        return Musafir.joinPlan(prayer, prefs.joinChoice, isFriday(time), isRamadanDay(time))
    }

    /** The short traveller line on a Zohor, Asar or Isyak alert. Not chosen yet: it also asks how they join. */
    fun travellerAlertLine(prayer: Prayer, time: Instant, now: Instant): String? {
        if (!concessionHolds(time, now)) return null
        val joins = asrSchool != AsrSchool.HANAFI
        val line = when (prayer) {
            Prayer.DHUHR -> if (joins) NotifyWords.line(appLang, "notify.travShortenJoin", "name" to Prayer.ASR.name(naming)) else NotifyWords.line(appLang, "notify.travShorten")
            Prayer.ISHA -> if (joins) NotifyWords.line(appLang, "notify.travShortenJoin", "name" to Prayer.MAGHRIB.name(naming)) else NotifyWords.line(appLang, "notify.travShorten")
            Prayer.ASR -> if (joins) NotifyWords.line(appLang, "notify.travAsrJoined", "name" to Prayer.DHUHR.name(naming)) else NotifyWords.line(appLang, "notify.travShorten")
            else -> return null
        }
        return if (prefs.joinChoice == JoinChoice.NONE && joins) line + " " + NotifyWords.line(appLang, "notify.joinChoose") else line
    }

    fun isFriday(instant: Instant): Boolean = instant.atZone(zone).dayOfWeek == DayOfWeek.FRIDAY

    /** Singapore's choice of the second Friday session applies only while the place shown is in Singapore. */
    val secondJumuahHere: Boolean
        get() = prefs.jumuahSession == JumuahSession.SECOND &&
            activePlace?.let { MasjidExtras.inSingapore(it.coordinates, it.countryCode) } == true

    /** When Jumaat starts on a Friday, for the "Leave for Jumaat" reminder. */
    data class JumuahStart(val at: Instant, val second: Boolean, val where: String?)

    /**
     * Your masjid's own Jumaat time when it has one, else the start of Zohor. In
     * Singapore you can pick the second session instead, from 2 PM.
     */
    fun jumuahStart(day: PrayerDay): JumuahStart {
        if (secondJumuahHere) {
            val p = JumuahLeave.SECOND_SESSION_FROM.split(":").mapNotNull { it.toIntOrNull() }
            if (p.size == 2) {
                val at = LocalDate.of(day.year, day.month, day.day).atTime(p[0], p[1]).atZone(zone).toInstant()
                val where = myMasjidHere?.takeIf { MasjidExtras.fridayAt(it.coordinates) != null }?.name
                return JumuahStart(at, true, where)
            }
        }
        val jamaah = day.jamaah[Prayer.DHUHR]
        return JumuahStart(jamaah ?: day.time(Prayer.DHUHR), false, if (jamaah != null) day.mosqueName else null)
    }

    /** The coming Friday's reminder (today's while it is still ahead): when it comes, and when Jumaat starts. */
    fun nextJumuahLeave(now: Instant): Pair<Instant, JumuahStart>? {
        val minutes = prefs.jumuahReminderMinutes
        if (minutes <= 0 || activePlace == null) return null
        for (offset in 0 until 8) {
            val day = day(now, offset) ?: continue
            if (!isFriday(day.time(Prayer.DHUHR))) continue
            val j = jumuahStart(day)
            val leave = j.at.minusSeconds(minutes * 60L)
            if (leave.isAfter(now)) return leave to j
        }
        return null
    }

    fun formatted(instant: Instant): String = TimeFormat.formatted(instant, zone, prefs.use24Hour)
    fun timeParts(instant: Instant): Pair<String, String?> = TimeFormat.parts(instant, zone, prefs.use24Hour)

    fun prayerName(prayer: Prayer, time: Instant): String = prayer.name(naming, isFriday(time))

    /** Local calendar key ("yyyy-MM-dd") for an instant at the active place. */
    fun dayKey(instant: Instant): String = instant.atZone(zone).toLocalDate().toString()

    fun isPrayed(prayer: Prayer, on: Instant): Boolean = prefs.prayedLog[dayKey(on)]?.contains(prayer) ?: false
    fun isExcused(on: Instant): Boolean = isExcused(dayKey(on), dayKey(on))

    /** Marked excused on its own, or inside a pause (from the day it began up to [today]). */
    fun isExcused(key: String, today: String): Boolean {
        if (key in prefs.excusedDays) return true
        val since = prefs.trackerPausedSince ?: return false
        return key >= since && key <= today
    }

    /** How a day went: prayers ticked (of the five) and whether it was excused. */
    fun trackerDay(key: String, today: String): Pair<Int, Boolean> =
        (prefs.prayedLog[key].orEmpty().count { it in Prayer.obligatory }) to isExcused(key, today)

    /** Was this prayer made up (qada) rather than prayed on time. */
    fun isMadeUp(prayer: Prayer, on: Instant): Boolean = prefs.madeUpLog[dayKey(on)]?.contains(prayer) ?: false

    /** Every thread woven into prayer rugs so far: one per prayer ticked, five for a rest day, half a thread per sunnah. A day weaves 5 at most from the fair day. */
    fun rugThreads(now: Instant): Int {
        val today = dayKey(now)
        val days = HashSet<String>(prefs.prayedLog.keys)
        days += prefs.excusedDays
        days += prefs.madeUpToday.keys
        prefs.trackerPausedSince?.takeIf { it <= today }?.let { days += trackerDays(it, today) }
        val perDay = HashMap<String, Double>()
        for (k in days) {
            val (n, ex) = trackerDay(k, today)
            perDay[k] = Rugs.dayThreads(n + if (ex) 0 else (prefs.madeUpToday[k] ?: 0), ex).toDouble()
        }
        // Half a thread per sunnah (doubled in Ramadan). Whole threads only show on the rug, as on the web.
        for ((k, ids) in prefs.sunnahLog) perDay[k] = (perDay[k] ?: 0.0) + Sunnah.dayThreads(ids.size, isRamadanKey(k))
        var total = prefs.rugArchived.toDouble() + prefs.sunnahArchived
        for ((k, v) in perDay) total += Rugs.cappedThreads(v, k, prefs.fairFrom)
        return total.toInt()
    }

    // Fair calendar

    /** Today for the tracker: the clock's day, never earlier than a day already seen. */
    fun trackerToday(now: Instant): String = Rugs.effectiveToday(dayKey(now), prefs.trackerLastSeen)

    /** Where a day sits: before the count, open (today and the 2 before), closed, or in the future. */
    fun fairState(key: String, now: Instant): Rugs.DayState {
        val today = trackerToday(now)
        return Rugs.dayState(key, today, prefs.trackerStart?.let { minOf(it, today) })
    }

    // Choosing the next rug

    fun rugOrder(): List<Rugs.Rug> = Rugs.order(prefs.home?.countryCode ?: activePlace?.countryCode)

    fun rugAt(index: Int): Rugs.Rug? = Rugs.atChosen(index, rugOrder(), prefs.rugChosen)

    fun finishedRugs(now: Instant): List<Rugs.Rug> =
        (0 until Rugs.progress(rugThreads(now)).finished.coerceAtMost(500)).mapNotNull { rugAt(it) }

    fun isSunnahDone(id: Sunnah.Id, on: Instant): Boolean = prefs.sunnahLog[dayKey(on)]?.contains(id.key) ?: false

    /**
     * This Ramadan's rug: how many days count, whether the pick can still change, and what is picked or earned.
     * Null outside the stretch from mid Sha'ban to the first week of Syawal.
     */
    fun ramadanRug(now: Instant): Rugs.RamadanState? {
        val s = season(now)
        if (s.phase == Season.Phase.NONE || (s.phase == Season.Phase.SYAWAL && (s.syawalDay ?: 99) > 7)) return null
        val year = s.hijri.year
        val days = monthDays(year, 9).map { it.toString() }
        if (days.isEmpty()) return null
        val today = dayKey(now)
        val lockedNight = if (s.phase != Season.Phase.SYAABAN && s.phase != Season.Phase.RAMADAN) true else (s.nightTonight ?: if (s.phase == Season.Phase.RAMADAN) Int.MAX_VALUE else 0) >= Rugs.RAMADAN_PICK_LOCK_NIGHT
        val counted = days.count { k -> k <= today && trackerDay(k, today).let { (n, ex) -> Rugs.ramadanDayCounts(n, ex) } }
        val key = year.toString()
        return Rugs.RamadanState(key, counted, Rugs.RAMADAN_REQUIRED_DAYS, days.last(), today >= days.last(), !lockedNight,
            prefs.ramadanPicks[key], prefs.ramadanEarned[key])
    }

    /**
     * Consecutive days with all five prayers marked (or excused). Today counts
     * once complete; an unfinished today doesn't break the streak.
     */
    fun streak(now: Instant): Int {
        var count = 0
        var date: LocalDate = now.atZone(zone).toLocalDate()
        val today = date.toString()
        for (i in 0 until 400) {
            val key = date.toString()
            val complete = isExcused(key, today) || (prefs.prayedLog[key]?.size ?: 0) >= Prayer.obligatory.size
            if (complete) count++ else if (i > 0) break
            date = date.minusDays(1)
        }
        return count
    }

    /** Blessed times for a shown day (Show more). */
    fun blessedTimes(shown: PrayerDay): List<Pair<BlessedTime, Instant>> {
        val place = activePlace ?: return emptyList()
        val nextDay = day(shown.time(Prayer.DHUHR).plusSeconds(86_400)) ?: return emptyList()
        return BlessedTime.compute(shown, nextDay, place.coordinates, isRamadanDay(shown.time(Prayer.DHUHR)))
    }

    fun hijri(instant: Instant): String {
        val h = hijriOf(instant)
        val name = naming.hijriMonths[(h.month - 1).coerceIn(0, 11)]
        return "${h.day} ${if (naming.isRightToLeft) "\u2068$name\u2069" else name} ${h.year}"
    }

    // MARK: Ramadan and Syawal (core Season.kt)

    fun civil(instant: Instant): LocalDate = instant.atZone(zone).toLocalDate()

    /**
     * The long summer days note: its key when today's Fajr and Isha come from a high
     * latitude rule (twilight lasts all night) and the note for this place and summer
     * hasn't been closed. Only for calculated times; an official timetable sets its own.
     */
    fun longDaysNote(now: Instant): String? {
        val place = activePlace ?: return null
        if (officialSource != null) return null
        val d = civil(now)
        val c = place.coordinates
        if (!LongDays.twilightLastsAllNight(d.year, d.monthValue, d.dayOfMonth, c.latitude, method)) return null
        val key = LongDays.key(d.year, d.monthValue, c.latitude, c.longitude, place.countryCode)
        return if (key in prefs.longDaysClosed) null else key
    }

    /** The 1 Rajab dua note: its key (one per Hijri year) on 1 Rajab, unless it was closed. */
    fun rajabNote(now: Instant): String? {
        val h = hijriOf(now)
        if (h.month != 7 || h.day != 1) return null
        val key = "rajab-${h.year}"
        return if (key in prefs.longDaysClosed) null else key
    }

    // MARK: Time labels, travel notice and Selangor 2027 (same rules as the web app)

    /** Whether "Match my masjid" applies here: only where the times are worked out on the phone. */
    val nudgeAvailable: Boolean
        get() {
            val place = activePlace ?: return false
            if (officialSource != null) return false
            if (isMethodAutomatic && mosques.profile(place.coordinates)?.method != null) return false
            return Nudge.allowed(TimeKind.of(if (method.id == "ummalqura") SourceGrade.OFFICIAL else SourceGrade.CALCULATED, false, method))
        }

    /** What kind of time a day's times are: published timetable, formula, masjid timetable or calculated. */
    fun timeKind(day: PrayerDay): TimeKind =
        TimeKind.of(day.grade, day.grade == SourceGrade.OFFICIAL && day.officialSource != null, method)

    /**
     * Selangor moves from three zones to nine district timetables on 1 January 2027.
     * Until JAKIM's new zone codes are in the app, say so for Selangor's old zones.
     * Remove this (and docs/selangor-2027.md's step 4) once the new zones are wired.
     */
    fun selangorNotice(now: Instant): Boolean {
        val src = officialSource as? OfficialSource.Jakim ?: return false
        return src.zone in setOf("SGR01", "SGR02", "SGR03") && civil(now).year >= 2027
    }

    /** A method pinned in Settings and used in another country: the country the times still follow. */
    val awayFromSourceCountry: CountryProfile?
        get() = TimeKind.awayFromMethodCountry(!isMethodAutomatic, method, activePlace?.countryCode)

    /** The note for a pinned method used abroad, unless it was closed for this method and country. */
    fun sourceAwayKey(): String? {
        if (awayFromSourceCountry == null) return null
        val here = activePlace?.countryCode?.takeIf { it.isNotEmpty() } ?: return null
        val key = "${method.id}>${here.uppercase()}"
        return if (key in prefs.sourceAwayClosed) null else key
    }

    val isSeasonPreview: Boolean get() = prefs.seasonPreview != SeasonPreview.OFF

    /** Days the tester's "Try Ramadan" moves the calendar by (0 when off). */
    val seasonShift: Int by lazy { Season.previewShift(LocalDate.now(zone), prefs.seasonPreview) }

    /** The Hijri date of a civil day as this community counts it. */
    fun hijriOf(g: LocalDate): Hijri.HijriDate =
        if (isSeasonPreview) Season.baseHijri(g.plusDays(seasonShift.toLong()))
        else Season.communityHijri(g, prefs.hijriAdjustment, announcements, communityAuthority, monthStarts)

    fun hijriOf(instant: Instant): Hijri.HijriDate = hijriOf(civil(instant))

    fun isRamadanDay(instant: Instant): Boolean = hijriOf(instant).month == 9

    /** Ramadan on this day, and the user's authority has announced it (or published its calendar for it). The fun Ramadan lines wait for this. */
    fun isRamadanConfirmed(instant: Instant): Boolean {
        if (!isRamadanDay(instant)) return false
        if (isSeasonPreview) return true
        val g = civil(instant)
        if (Season.publishedHijri(g, monthStarts, communityAuthority)?.month == 9) return true
        return Season.authorityDate(announcements, communityAuthority, HijriEvent.RAMADAN, hijriOf(g).year)?.second == true
    }

    fun season(at: Instant): Season.Info {
        val h = hijriOf(at)
        var next: Season.NextStart? = null
        if (!isSeasonPreview && h.day >= 27 && (h.month == 8 || h.month == 9)) {
            val event = if (h.month == 8) HijriEvent.RAMADAN else HijriEvent.SYAWAL
            Season.authorityDate(announcements, communityAuthority, event, h.year)?.let { (d, announced) ->
                if (!d.isBefore(civil(at))) next = Season.NextStart(event, d, announced)
            }
        }
        return Season.info(h, next)
    }

    fun dayOf(g: LocalDate): PrayerDay? = day(g.atTime(12, 0).atZone(zone).toInstant())

    /** Imsak: 10 minutes before Subuh, as MUIS, JAKIM and Kemenag publish it. */
    fun imsak(day: PrayerDay): Instant = day.fajrAsCalculated.minusSeconds(600)

    enum class FastingKind { IMSAK, BERBUKA }

    /** Where today's fast is: before Imsak (Sahur), until Maghrib (Fasting), then Iftar. Null outside a Ramadan day. */
    enum class FastingStep { SAHUR, FASTING, IFTAR }

    fun fastingStep(now: Instant): FastingStep? {
        val today = day(now) ?: return null
        if (!isRamadanDay(now)) return null
        if (now < imsak(today)) return FastingStep.SAHUR
        return if (now < today.time(Prayer.MAGHRIB)) FastingStep.FASTING else FastingStep.IFTAR
    }

    /** In Ramadan, the moment to count down to: Imsak before dawn, Berbuka after it, then tomorrow's Imsak. */
    fun fastingMoment(now: Instant): Pair<FastingKind, Instant>? {
        val today = day(now) ?: return null
        if (isRamadanDay(now)) {
            if (now < imsak(today)) return FastingKind.IMSAK to imsak(today)
            if (now < today.time(Prayer.MAGHRIB)) return FastingKind.BERBUKA to today.time(Prayer.MAGHRIB)
        }
        val tomorrow = day(now, 1) ?: return null
        return if (isRamadanDay(tomorrow.time(Prayer.DHUHR))) FastingKind.IMSAK to imsak(tomorrow) else null
    }

    fun monthDays(hijriYear: Int, month: Int): List<LocalDate> =
        Season.monthDays(hijriYear, month, if (isSeasonPreview) seasonShift else 0) { hijriOf(it) }

    fun fastSummary(hijriYear: Int, today: LocalDate): Season.FastSummary =
        Season.fastSummary(hijriYear, today, womensDays.effectiveLog(today.toString(), ::isRamadanKey), if (isSeasonPreview) seasonShift else 0) { hijriOf(it) }

    /** The fast record and the tracker pause, kept in step by [WomensDays]. */
    val womensDays: WomensDays get() = WomensDays(prefs.fastLog, prefs.excusedDays, prefs.trackerPausedSince)

    /** Is this "yyyy-MM-dd" a Ramadan day for this community. */
    fun isRamadanKey(key: String): Boolean = runCatching { LocalDate.parse(key) }.getOrNull()?.let { hijriOf(it).month == 9 } ?: false

    /** How a fast day went. An unmarked Ramadan day inside a tracker pause reads as "Period". */
    fun fastMark(key: String, now: Instant = Instant.now()): FastMark? = womensDays.mark(key, dayKey(now), ::isRamadanKey)

    companion object {
        /** Prayers where [other] differs from [day] by more than 2 minutes. */
        fun disagreements(day: PrayerDay, other: PrayerDay): Map<Prayer, Instant> =
            Prayer.obligatory.filter { abs(other.time(it).secondsSince(day.time(it))) > 120 }
                .associateWith { other.time(it) }

        private fun times(table: Map<Prayer, String>, day: PrayerDay, zone: ZoneId, keepAsrFrom: PrayerDay?): Map<Prayer, Instant>? {
            val out = mutableMapOf<Prayer, Instant>()
            for (prayer in Prayer.all) {
                // Official tables are Shafi'i; a Hanafi user keeps the calculated Asr.
                if (prayer == Prayer.ASR && keepAsrFrom != null) { out[prayer] = keepAsrFrom.time(Prayer.ASR); continue }
                val parts = table[prayer]?.split(":")?.mapNotNull { it.toIntOrNull() } ?: return null
                if (parts.size != 2 || parts[0] !in 0..23 || parts[1] !in 0..59) return null
                out[prayer] = LocalDate.of(day.year, day.month, day.day).atTime(parts[0], parts[1]).atZone(zone).toInstant()
            }
            return out
        }
    }
}

/** Every "yyyy-MM-dd" from [from] to [to], both included (at most a year). */
fun trackerDays(from: String, to: String): List<String> {
    val start = runCatching { LocalDate.parse(from) }.getOrNull() ?: return emptyList()
    return (0L until 366L).map { start.plusDays(it).toString() }.takeWhile { it <= to }
}
