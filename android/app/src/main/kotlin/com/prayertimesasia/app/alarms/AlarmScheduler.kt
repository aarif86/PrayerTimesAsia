package com.prayertimesasia.app.alarms

import com.prayertimesasia.core.restQuietAt
import com.prayertimesasia.core.EndReminder
import com.prayertimesasia.core.azanPlays
import com.prayertimesasia.core.AwayReminder
import com.prayertimesasia.core.RamadanContent
import com.prayertimesasia.core.hasAlarm
import com.prayertimesasia.core.AlertLines
import com.prayertimesasia.core.FunLines
import com.prayertimesasia.core.FunMode
import com.prayertimesasia.core.Musafir
import com.prayertimesasia.core.HadithId
import com.prayertimesasia.core.JumuahLeave
import com.prayertimesasia.core.Hadith
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.prayertimesasia.core.BlessedTime
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.PrayerAlarmTiming
import com.prayertimesasia.core.PrayerDay
import com.prayertimesasia.core.PrayerWindow
import com.prayertimesasia.core.NotifyWords
import com.prayertimesasia.core.Resolver
import com.prayertimesasia.core.SahurDay
import com.prayertimesasia.core.Season
import com.prayertimesasia.core.WakeUpTiming
import java.time.Instant

/**
 * Prayer alerts at the exact minute, worked out on the phone: AlarmManager
 * alarms for the next two days (exact when the user allows it, as close as the
 * system permits otherwise), re-planned whenever one rings, the app opens, the
 * phone restarts or the time zone changes. Nothing comes from a server.
 */
object AlarmScheduler {
    enum class Kind { PRAYER, EARLY, WAKE, REFRESH, NUDGE, JUMUAH }

    const val DEFAULT_REMINDER_MINUTES = 15
    val REMINDER_CHOICES = listOf(5, 10, 15, 20, 30, 45, 60)

    /** Which sound a prayer time alert plays; the azan only when the recordings are in the app (see Azan). */
    enum class Sound { STANDARD, AZAN, AZAN_SUBUH }

    /**
     * [silent]: buzz only (quiet hours or "Buzz only"). [unlessPrayed]: a nudge that
     * is dropped when it rings if that prayer has been ticked (or the day excused) by then.
     */
    data class Alert(val id: String, val title: String, val body: String, val at: Instant, val kind: Kind,
                     val sound: Sound = Sound.STANDARD, val silent: Boolean = false,
                     val unlessPrayed: Pair<Prayer, Instant>? = null)

    /** What should ring in the next two days, soonest first. Pure, so it can be tested. */
    fun plan(r: Resolver, now: Instant): List<Alert> {
        val place = r.activePlace ?: return emptyList()
        val p = r.prefs
        val here = if (place.isInAsia) "${place.name} ${place.profile.flag}" else place.name
        val out = mutableListOf<Alert>()
        val quiet = p.restQuietAt(r.trackerToday(now))
        val nudges = p.trackerEnabled && p.windowNudge && p.trackerPausedSince == null
        for (offset in -1..2) {
            val day = r.day(now, offset) ?: continue
            val key = "${day.year}-${day.month}-${day.day}"
            val endOn = !quiet && p.endMinutes.values.any { it > 0 }
            if (nudges || endOn) {
                r.day(now, offset + 1)?.let { next ->
                    for (w in PrayerWindow.windowsOf(day, next)) {
                        val name = r.prayerName(w.prayer, w.start)
                        val chosen = p.endMinutes[w.prayer.raw] ?: 0
                        if (chosen > 0) {
                            // "Before time ends": the person's own choice. It stands in for the tracker nudge, so there is one alert, not two.
                            val left = EndReminder.left(w, chosen) ?: continue
                            if (p.trackerEnabled && p.trackerPausedSince == null && (r.isPrayed(w.prayer, w.start) || r.isExcused(w.start))) continue
                            val at = w.end.minusSeconds(left * 60L)
                            out += Alert("$key-${w.prayer.raw}-nudge", NotifyWords.line(r.appLang, "notify.nudgeTitle", "name" to name, "n" to left),
                                NotifyWords.line(r.appLang, "notify.endBody", "name" to name, "next" to r.prayerName(EndReminder.next(w.prayer), w.end), "time" to r.formatted(w.end)),
                                at, Kind.NUDGE, silent = r.isSilent(at, w.prayer),
                                unlessPrayed = if (p.trackerEnabled && p.trackerPausedSince == null) w.prayer to w.start else null)
                            continue
                        }
                        if (!nudges) continue
                        // Joined later: the first prayer is prayed with the second, so no "running out" for it.
                        if (r.joinPlanFor(w.prayer, w.start, now) == Musafir.JoinKind.NIAT) continue
                        // Isyak is open until Subuh: a nudge then would only disturb sleep.
                        if (w.prayer == Prayer.ISHA || w.prayer !in p.notifyPrayers) continue
                        if (r.isPrayed(w.prayer, w.start) || r.isExcused(w.start)) continue
                        val at = w.nudgeAt
                        val left = (w.end.epochSecond - at.epochSecond) / 60
                        out += Alert("$key-${w.prayer.raw}-nudge", NotifyWords.line(r.appLang, "notify.nudgeTitle", "name" to name, "n" to left),
                            NotifyWords.line(r.appLang, "notify.nudgeBody", "name" to name, "time" to r.formatted(w.end)), at, Kind.NUDGE,
                            silent = r.isSilent(at, w.prayer), unlessPrayed = w.prayer to w.start)
                    }
                }
            }
            if (offset < 0) continue
            val jumuah = if (quiet) 0 else p.jumuahReminderMinutes
            // Rung as an alarm instead (wakeUps) when Ring as an alarm is on.
            if (jumuah > 0 && !p.jumuahLeaveAlarm && r.isFriday(day.time(Prayer.DHUHR))) {
                val j = r.jumuahStart(day)
                val at = j.at.minusSeconds(jumuah * 60L)
                val (title, body) = JumuahLeave.words(r.appLang, jumuah, Prayer.DHUHR.name(r.naming, true),
                    j.second, r.formatted(j.at), j.where)
                out += Alert("$key-jumuah", title, body, at, Kind.JUMUAH, silent = r.isSilent(at, Prayer.DHUHR))
            }
            // Masjidil Haram, Masjid Nabawi and Masjid Quba: the first call before Subuh (not known at Quba) and "jamaah soon".
            // Estimates, each has its own switch and works with the prayer alerts off, as on iPhone.
            val haram = com.prayertimesasia.core.HaramJamaah.site(place.coordinates)
            val quba = haram == com.prayertimesasia.core.HaramJamaah.Site.QUBA
            if (!quiet && haram != null) {
                for (prayer in listOf(Prayer.FAJR, Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)) {
                    val azan = day.time(prayer)
                    val name = r.prayerName(prayer, azan)
                    val id = "$key-${prayer.raw}"
                    if (prayer == Prayer.FAJR && !quba && p.haramFirstCallAlert) {
                        val at = azan.minusSeconds(50 * 60L)
                        out += Alert("$id-haramfirst", NotifyWords.line(r.appLang, "haram.alertFirstTitle"),
                            NotifyWords.line(r.appLang, "haram.alertFirstBody", "name" to name, "time" to r.formatted(azan)),
                            at, Kind.EARLY, silent = r.isSilent(at, prayer))
                    }
                    val gap = com.prayertimesasia.core.HaramJamaah.gap(prayer, haram, r.isRamadanDay(azan))
                    if (p.haramSoonAlert && gap != null && !(prayer == Prayer.DHUHR && r.isFriday(azan))) {
                        val at = azan.plusSeconds(maxOf(gap.low - 5, 2) * 60L)
                        val from = r.formatted(azan.plusSeconds(gap.low * 60L))
                        val body = if (gap.single) NotifyWords.line(r.appLang, "haram.alertSoonOne", "name" to name, "time" to from)
                            else NotifyWords.line(r.appLang, "haram.alertSoonBody", "name" to name,
                                "from" to from, "to" to r.formatted(azan.plusSeconds(gap.high * 60L)))
                        out += Alert("$id-haramsoon", NotifyWords.line(r.appLang, "haram.alertSoonTitle"), body,
                            at, Kind.EARLY, silent = r.isSilent(at, prayer))
                    }
                }
            }
            val atHome = p.reminderMinutesBefore
            val away = AwayReminder.isAway(p.home, p.homeConfirmed, place)
            val anyEarly = atHome > 0 || (away && p.awayReminder && p.awayMinutes.values.any { it > 0 })
            if (!quiet && (p.notificationsEnabled || anyEarly)) {
                for (prayer in Prayer.all.filter { it in p.notifyPrayers }) {
                    val time = day.time(prayer)
                    val name = r.prayerName(prayer, time)
                    val id = "$key-${prayer.raw}"
                    val join = r.joinPlanFor(prayer, time, now)
                    // One early reminder per prayer: the away choice when away from home, else the at-home choice.
                    val early = AwayReminder.minutes(prayer, away, p.awayReminder, p.awayMinutes, atHome, p.hasAlarm(prayer))
                    if (early > 0 && join != Musafir.JoinKind.DROP) {
                        // The heads-up before the prayer, on its own switch: for when a
                        // meeting or work would otherwise run past the time.
                        val title = if (prayer == Prayer.SUNRISE) NotifyWords.line(r.appLang, "notify.endsIn", "name" to Prayer.FAJR.name(r.naming), "n" to early)
                            else if (early == 60) NotifyWords.line(r.appLang, "notify.nameInHour", "name" to name)
                            else NotifyWords.line(r.appLang, "notify.nameIn", "name" to name, "n" to early)
                        val at = time.minusSeconds(early * 60L)
                        val body = NotifyWords.line(r.appLang, if (away && p.awayReminder && prayer != Prayer.SUNRISE) "notify.nameAtAway" else "notify.nameAt",
                            "name" to name, "time" to r.formatted(time))
                        out += Alert("$id-early", title, body, at, Kind.EARLY, silent = r.isSilent(at, prayer))
                    }
                    if (!p.notificationsEnabled) continue
                    // An alarm at the same minute rings instead, so it doesn't sound twice.
                    if (p.alarmAtStart(prayer)) continue
                    if (prayer == Prayer.SUNRISE) {
                        out += Alert(id, "$name · ${r.formatted(time)}", NotifyWords.line(r.appLang, "notify.ended", "name" to Prayer.FAJR.name(r.naming)), time, Kind.PRAYER,
                            silent = r.isSilent(time, prayer))
                        continue
                    }
                    val sound = when {
                        !p.azanPlays(prayer) -> Sound.STANDARD
                        prayer == Prayer.FAJR -> Sound.AZAN_SUBUH
                        else -> Sound.AZAN
                    }
                    if (prayer == Prayer.MAGHRIB && r.isRamadanDay(time)) {
                        out += Alert(id, NotifyWords.line(r.appLang, "notify.iftarName", "name" to name, "time" to r.formatted(time)),
                            FunLines.reminderLine(p.reminderMix, r.appLang, prayer, false, r.isRamadanConfirmed(time), r.hijriOf(time).day, day.year, day.month, day.day, name, iftar = true,
                                classic = { NotifyWords.line(r.appLang, "notify.breakFast") }), time, Kind.PRAYER, sound,
                            silent = r.isSilent(time, prayer))
                        continue
                    }
                    if (join == Musafir.JoinKind.DROP) continue
                    if (join != null) {
                        // A traveller who chose to join gets a smarter alert, and none for a prayer already ticked.
                        val pair = if (prayer == Prayer.DHUHR || prayer == Prayer.ASR) Prayer.DHUHR to Prayer.ASR else Prayer.MAGHRIB to Prayer.ISHA
                        val trackerOn = p.trackerEnabled && p.trackerPausedSince == null
                        if (trackerOn && r.isPrayed(prayer, time)) continue
                        val firstEnd = if (pair.first == Prayer.DHUHR) day.time(Prayer.ASR) else day.time(Prayer.ISHA)
                        val secondEnd = if (pair.second == Prayer.ASR) day.time(Prayer.MAGHRIB) else r.day(now, offset + 1)?.time(Prayer.FAJR)
                        val names = arrayOf("first" to pair.first.name(r.naming), "second" to pair.second.name(r.naming))
                        val body = when {
                            join == Musafir.JoinKind.NIAT -> NotifyWords.line(r.appLang, "notify.joinNiat", *names, "end" to r.formatted(firstEnd))
                            secondEnd != null -> {
                                val n = maxOf(1L, Math.round((secondEnd.epochSecond - time.epochSecond) / 60.0))
                                NotifyWords.line(r.appLang, if (join == Musafir.JoinKind.EARLY) "notify.joinEarly" else "notify.joinLater", *names, "end" to r.formatted(secondEnd), "n" to n)
                            }
                            else -> null
                        }
                        if (body != null) {
                            out += Alert(id, "$name · ${r.formatted(time)}", body, time, Kind.PRAYER, sound, silent = r.isSilent(time, prayer),
                                unlessPrayed = if (trackerOn) prayer to time else null)
                            continue
                        }
                    }
                    out += Alert(id, "$name · ${r.formatted(time)}", FunLines.reminderLine(p.reminderMix, r.appLang, prayer, r.isFriday(time), r.isRamadanConfirmed(time), r.hijriOf(time).day, day.year, day.month, day.day, name,
                        classic = { AlertLines.line(r.appLang, prayer, r.isFriday(time), day.year, day.month, day.day, name) }) + (r.travellerAlertLine(prayer, time, now)?.let { "\n" + it } ?: ""), time, Kind.PRAYER, sound,
                        silent = r.isSilent(time, prayer))
                }
            }
            if (!quiet) out += ramadanAlerts(r, day, key, here, maghribAlertOn = p.notificationsEnabled && Prayer.MAGHRIB in p.notifyPrayers)
            out += wakeUps(r, day, key, place.name)
        }
        // Widgets move on at each prayer even with alerts off.
        r.next(now)?.let { (_, t) -> out += Alert("refresh", "", "", t, Kind.REFRESH) }
        // In Ramadan the widget also switches at Imsak and Berbuka, which are not prayer times.
        r.fastingMoment(now)?.let { (_, t) -> out += Alert("refresh-fast", "", "", t, Kind.REFRESH) }
        // The new day's times and dates, right at midnight.
        out += Alert("refresh-day", "", "", now.atZone(r.zone).toLocalDate().plusDays(1).atStartOfDay(r.zone).toInstant(), Kind.REFRESH)
        // The "time is running out" nudge for one prayer can land at the very minute of the "Asar in 30 min"
        // heads-up for the next. Keep the nudge, which carries the tick-it message, and drop the duplicate.
        val nudgeTimes = out.filter { it.kind == Kind.NUDGE }.map { it.at }
        val deduped = out.filterNot { a -> a.kind == Kind.EARLY && nudgeTimes.any { kotlin.math.abs(it.epochSecond - a.at.epochSecond) < 90 } }
        return deduped.filter { it.at > now }.sortedBy { it.at }.take(48)
    }

    /** Ramadan's own alerts: Imsak (10 minutes before), Berbuka at Maghrib, qiyam in the last ten nights. */
    private fun ramadanAlerts(r: Resolver, day: PrayerDay, key: String, here: String, maghribAlertOn: Boolean): List<Alert> {
        val p = r.prefs
        val out = mutableListOf<Alert>()
        val s = r.season(day.time(Prayer.DHUHR))
        if (s.phase == Season.Phase.RAMADAN) {
            val imsak = r.imsak(day)
            if (p.imsakAlert) {
                out += Alert("$key-imsak", NotifyWords.line(r.appLang, "notify.imsakIn", "time" to r.formatted(imsak)),
                    NotifyWords.line(r.appLang, "notify.finishSahur", "name" to Prayer.FAJR.name(r.naming), "time" to r.formatted(day.time(Prayer.FAJR)), "place" to here), imsak.minusSeconds(600), Kind.PRAYER, silent = r.isSilent(imsak, Prayer.FAJR))
            }
            if (p.berbukaAlert && !maghribAlertOn) {
                out += Alert("$key-berbuka", NotifyWords.line(r.appLang, "notify.iftar", "time" to r.formatted(day.time(Prayer.MAGHRIB))),
                    NotifyWords.line(r.appLang, "phone.notify.breakFast", "n" to (s.ramadanDay ?: 0), "name" to here), day.time(Prayer.MAGHRIB), Kind.PRAYER, silent = r.isSilent(day.time(Prayer.MAGHRIB), Prayer.MAGHRIB))
            }
        }
        val night = s.nightTonight
        if (p.qiyamAlert && s.lastTen && night != null) {
            r.blessedTimes(day).firstOrNull { it.first == BlessedTime.LAST_THIRD }?.let { (_, t) ->
                out += Alert("$key-qiyam", NotifyWords.line(r.appLang, "notify.qiyamTitle", "night" to night),
                    NotifyWords.line(r.appLang, if (s.oddNight) "notify.qiyamOdd" else "notify.qiyamEven"), t, Kind.PRAYER, silent = r.isSilent(t, Prayer.ISHA))
            }
        }
        return out
    }


    /** Settings, Hadith: one line under a wake-up alert, or nothing when it is off. */
    private fun hadithLine(r: Resolver, id: HadithId): String =
        if (r.prefs.hadithInAlerts) "\n" + Hadith.of(id).alertLine(r.appLang) else ""

    /** Every alarm on one day (Subuh, sahur and the other prayers), as they ring. */
    private fun wakeUps(r: Resolver, day: com.prayertimesasia.core.PrayerDay, key: String, placeName: String): List<Alert> {
        val p = r.prefs
        val fajr = Prayer.FAJR.name(r.naming)
        val out = mutableListOf<Alert>()
        p.sahurAlarm?.let { s ->
            if (SahurDay.rings(day, p.sahurDays, r.zone, p.hijriAdjustment)) {
                out += Alert("$key-sahur", NotifyWords.line(r.appLang, "notify.wakeSahur"),
                    NotifyWords.line(r.appLang, "notify.atPlace", "name" to fajr, "time" to r.formatted(day.time(Prayer.FAJR)), "place" to placeName), s.date(day), Kind.WAKE)
            }
        }
        p.wakeUp?.let { w ->
            out += if (w == WakeUpTiming.FAJR_MINUS_30) {
                Alert("$key-wake", NotifyWords.line(r.appLang, "notify.wakeTahajjud"),
                    NotifyWords.line(r.appLang, "notify.atPlace", "name" to fajr, "time" to r.formatted(day.time(Prayer.FAJR)), "place" to placeName) + hadithLine(r, HadithId.NIGHT_PRAYER), w.date(day), Kind.WAKE)
            } else {
                Alert("$key-wake", NotifyWords.line(r.appLang, "notify.wakeFor", "name" to fajr),
                    NotifyWords.line(r.appLang, "notify.endsAtPlace", "name" to fajr, "time" to r.formatted(day.time(Prayer.SUNRISE)), "place" to placeName) + hadithLine(r, HadithId.FAJR_RAKAAT), w.date(day), Kind.WAKE)
            }
        }
        for (prayer in PrayerAlarmTiming.prayers) {
            val t = p.alarm(prayer) ?: continue
            val start = day.time(prayer)
            val end = PrayerAlarmTiming.end(prayer, day)
            val name = r.prayerName(prayer, start)
            val title = if (t == PrayerAlarmTiming.END_MINUS_30) NotifyWords.line(r.appLang, "notify.endsIn", "name" to name, "n" to 30)
                else NotifyWords.line(r.appLang, "notify.timeFor", "name" to name)
            val body = if (prayer == Prayer.ISHA) NotifyWords.line(r.appLang, "notify.beganAt", "name" to name, "time" to r.formatted(start), "place" to placeName)
                else NotifyWords.line(r.appLang, "notify.openUntil", "name" to name, "time" to r.formatted(end), "place" to placeName)
            out += Alert("$key-${prayer.raw}-alarm", title, body, t.date(start, end), Kind.WAKE)
        }
        // Leave for Jumaat, when it rings as an alarm.
        val leave = p.jumuahReminderMinutes
        if (p.jumuahLeaveAlarm && leave > 0 && r.isFriday(day.time(Prayer.DHUHR))) {
            val j = r.jumuahStart(day)
            val (title, body) = JumuahLeave.words(r.appLang, leave, Prayer.DHUHR.name(r.naming, true),
                j.second, r.formatted(j.at), j.where)
            out += Alert("$key-jumuah-alarm", title, body, j.at.minusSeconds(leave * 60L), Kind.WAKE)
        }
        return out
    }

    /** The next alarm, looking a week ahead (the sahur alarm may be days away). */
    fun nextWakeUp(r: Resolver, now: Instant): Alert? {
        if (!r.prefs.anyAlarm) return null
        val place = r.activePlace ?: return null
        for (offset in 0..7) {
            val day = r.day(now, offset) ?: continue
            wakeUps(r, day, "${day.year}-${day.month}-${day.day}", place.name).filter { it.at > now }.minByOrNull { it.at }?.let { return it }
        }
        return null
    }

    private const val PREFS = "alarms"
    private const val KEY = "scheduled"

    fun reschedule(context: Context, r: Resolver, now: Instant = Instant.now()) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager? ?: return
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val alerts = plan(r, now)
        val codes = alerts.map { it.id.hashCode() }.toSet()
        // Cancel what is no longer wanted.
        sp.getStringSet(KEY, emptySet())!!.mapNotNull { it.toIntOrNull() }.filter { it !in codes }.forEach { code ->
            pending(context, code, null)?.let { am.cancel(it) }
        }
        val exact = Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()
        for (a in alerts) {
            val pi = pending(context, a.id.hashCode(), a) ?: continue
            val t = a.at.toEpochMilli()
            try {
                when {
                    // Right on time, or the widgets' countdown runs past zero: set() may come an hour late.
                    // It never wakes a sleeping phone, and Android runs it as soon as the screen is on.
                    a.kind == Kind.REFRESH && exact -> am.setExact(AlarmManager.RTC, t, pi)
                    a.kind == Kind.REFRESH -> am.setWindow(AlarmManager.RTC, t, 600_000, pi)
                    // A wake-up is a real alarm: the clock icon shows in the status bar and
                    // battery saving never holds it back. setAlarmClock needs no exact-alarm
                    // permission, so it is used even when that permission is off.
                    a.kind == Kind.WAKE -> am.setAlarmClock(AlarmManager.AlarmClockInfo(t, openApp(context)), pi)
                    exact -> am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
                    else -> am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
                }
            } catch (_: SecurityException) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
            }
        }
        sp.edit().putStringSet(KEY, codes.map { it.toString() }.toSet()).apply()
        // Every alarm Off: nothing may ring again, not even a snooze.
        if (!r.prefs.anyAlarm) stopRinging(context)
    }

    private const val SNOOZE_KEY = "snoozes"

    /**
     * Stops every alarm that is ringing now and every snooze waiting to ring
     * again. Used when an alarm is turned Off and by "Turn off all alarms".
     */
    fun stopRinging(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager?
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        sp.getStringSet(SNOOZE_KEY, emptySet())!!.forEach { raw ->
            val parts = raw.split('|', limit = 2)
            val code = parts[0].toIntOrNull() ?: return@forEach
            pending(context, code, null)?.let { am?.cancel(it); it.cancel() }
        }
        sp.edit().remove(SNOOZE_KEY).apply()
        val nm = context.getSystemService(android.app.NotificationManager::class.java) ?: return
        nm.activeNotifications.filter { it.notification.category == android.app.Notification.CATEGORY_ALARM }
            .forEach { nm.cancel(it.id) }
    }

    /** Is an alarm snoozed (waiting to ring again)? */
    fun hasSnooze(context: Context, now: Instant = Instant.now()): Boolean =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getStringSet(SNOOZE_KEY, emptySet())!!
            .any { (it.split('|').getOrNull(1)?.toLongOrNull() ?: 0L) > now.toEpochMilli() }

    /** Is this snooze still meant to ring (not stopped since it was set)? */
    fun isSnoozeWaiting(context: Context, id: String): Boolean {
        val code = id.hashCode().toString()
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getStringSet(SNOOZE_KEY, emptySet())!!
            .any { it.substringBefore('|') == code }
    }

    /** A snooze has rung (or been stopped with I'm up): it no longer waits. */
    fun forgetSnooze(context: Context, id: String) {
        val code = id.hashCode().toString()
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val left = sp.getStringSet(SNOOZE_KEY, emptySet())!!.filterNot { it.substringBefore('|') == code }.toSet()
        sp.edit().putStringSet(SNOOZE_KEY, left).apply()
    }

    const val SNOOZE_SUFFIX = "-snooze"
    const val SNOOZE_MINUTES = 5L

    /**
     * Rings this alarm again in [SNOOZE_MINUTES]. It is kept apart from the
     * planned alarms, so re-planning never cancels it, but it is remembered so
     * that turning the alarm Off (or every alarm Off) stops it.
     */
    fun snooze(context: Context, id: String, title: String, body: String, now: Instant = Instant.now()) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager? ?: return
        val alert = Alert(id + SNOOZE_SUFFIX, title, body, now.plusSeconds(SNOOZE_MINUTES * 60), Kind.WAKE)
        val pi = pending(context, alert.id.hashCode(), alert) ?: return
        val t = alert.at.toEpochMilli()
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val code = alert.id.hashCode().toString()
        val snoozes = sp.getStringSet(SNOOZE_KEY, emptySet())!!.filterNot { it.substringBefore('|') == code }.toSet() + "$code|$t"
        sp.edit().putStringSet(SNOOZE_KEY, snoozes).apply()
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(t, openApp(context)), pi)
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
        }
    }

    private fun openApp(context: Context): PendingIntent =
        PendingIntent.getActivity(context, 1, Intent(context, com.prayertimesasia.app.MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    private fun pending(context: Context, code: Int, alert: Alert?): PendingIntent? {
        val intent = Intent(context, AlarmReceiver::class.java).setAction("com.prayertimesasia.app.ALERT")
        if (alert != null) {
            intent.putExtra("id", alert.id).putExtra("title", alert.title).putExtra("body", alert.body).putExtra("kind", alert.kind.name)
                .putExtra("sound", alert.sound.name).putExtra("silent", alert.silent)
            alert.unlessPrayed?.let { (prayer, start) -> intent.putExtra("unlessPrayed", prayer.raw).putExtra("unlessPrayedAt", start.toEpochMilli()) }
        }
        val flags = PendingIntent.FLAG_IMMUTABLE or (if (alert == null) PendingIntent.FLAG_NO_CREATE else PendingIntent.FLAG_UPDATE_CURRENT)
        return PendingIntent.getBroadcast(context, code, intent, flags)
    }
}
