package com.prayertimesasia.wear

import android.annotation.SuppressLint
import android.content.Context
import android.location.LocationManager
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import com.prayertimesasia.core.AsrSchool
import com.prayertimesasia.core.BundledCalendar
import com.prayertimesasia.core.Cities
import com.prayertimesasia.core.Coordinates
import com.prayertimesasia.core.Geo
import com.prayertimesasia.core.Place
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.Preferences
import com.prayertimesasia.core.Resolver
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.time.Instant
import java.time.ZoneId

/**
 * The watch working on its own, with no phone: it works out the times itself, for the place
 * from the watch's own location or a city picked on the watch, with the same engine as the phone
 * (core). When the phone sends its times they replace these (SnapshotListener), and the
 * phone's copy wins for as long as it lasts.
 */
object LocalTimes {
    private const val FILE = "local"
    private const val KEY_PLACE = "place"
    private val json = Json { ignoreUnknownKeys = true }

    /** Days of times kept on the watch; a day before today too, so the first prayer of the day has a start. */
    private val DAYS = -1..7

    fun place(context: Context): Place? =
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).getString(KEY_PLACE, null)
            ?.let { runCatching { json.decodeFromString<Place>(it) }.getOrNull() }

    /** Sets the watch's own place and shows its times at once. */
    fun use(context: Context, place: Place) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putString(KEY_PLACE, json.encodeToString(place)).apply()
        snapshotJson(place, Instant.now(), is24(context), PhoneSettings.load(context))?.let { SnapshotStore.save(context, it) }
        NextPrayerComplication.refresh(context)
        NextPrayerTile.refresh(context)
        WatchAlerts.reschedule(context)
    }

    /** Forgets the watch's own place and its times, so the setup page shows again. */
    fun forget(context: Context) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().clear().apply()
        PhoneSettings.forgetPlace(context)
        SnapshotStore.clear(context)
        NextPrayerComplication.refresh(context)
        NextPrayerTile.refresh(context)
        WatchAlerts.reschedule(context)
    }

    /**
     * Tops up the times when the watch has its own place and what it holds runs out within a day
     * and a half (the phone away for a week, or no phone at all). Cheap: safe to call on every open.
     */
    fun refresh(context: Context) {
        val settings = PhoneSettings.load(context)
        // The watch's own place, else the phone's last place, so a watch away from the phone keeps going.
        val place = place(context) ?: settings.place ?: return
        val now = Instant.now()
        val last = SnapshotStore.load(context)?.entries?.maxOfOrNull { it.t } ?: 0L
        if (last > now.epochSecond + 36 * 3600) return
        snapshotJson(place, now, is24(context), settings)?.let { SnapshotStore.save(context, it) }
    }

    private fun is24(context: Context) = android.text.format.DateFormat.is24HourFormat(context)

    /** The snapshot the watch shows, worked out on the watch. Pure, so it is testable. */
    fun snapshotJson(place: Place, now: Instant, use24Hour: Boolean, settings: PhoneSettings = PhoneSettings()): String? {
        // The phone's own settings (masjid minutes, method, Asr) carry over to the watch's times.
        val prefs = Preferences(
            useGPS = false, manualPlace = place, use24Hour = use24Hour,
            prayerNudge = settings.nudge,
            methodOverrideId = settings.methodId,
            hijriAdjustment = settings.hijriAdjustment,
            asrOverride = AsrSchool.entries.firstOrNull { it.raw == settings.asr },
        )
        // The calendars published by each authority, inside the app, so Ramadan starts and ends on their dates.
        val calendar = BundledCalendar.dataset
        val r = Resolver(prefs, systemZone = place.zone, announcements = calendar.announcements, monthStarts = calendar.monthStarts)
        val entries = ArrayList<WatchSnapshot.Entry>()
        val fasts = ArrayList<WatchSnapshot.Fast>()
        for (offset in DAYS) {
            val day = r.day(now, offset) ?: continue
            if (r.isRamadanDay(day.time(Prayer.DHUHR))) {
                fasts += WatchSnapshot.Fast(r.imsak(day).epochSecond, day.time(Prayer.MAGHRIB).epochSecond)
            }
            for (p in Prayer.all) {
                val t = day.times[p] ?: continue
                entries += WatchSnapshot.Entry(p = p.raw, name = r.prayerName(p, t), t = t.epochSecond, time = r.formatted(t))
            }
        }
        if (entries.isEmpty()) return null
        val c = place.coordinates
        val bearing = Geo.qiblaBearing(c)
        val km = java.text.NumberFormat.getIntegerInstance(java.util.Locale.US).format(Geo.distanceKm(c, Geo.kaaba).toInt())
        val s = WatchSnapshot(
            place = place.name,
            entries = entries.distinctBy { it.p to it.t },
            fasts = fasts, zone = place.timeZoneId,
            lat = c.latitude, lon = c.longitude,
            qibla = bearing, qiblaPoint = Geo.compassPoint(bearing), qiblaKm = "$km km",
            fromWatch = true,
            // Keep the phone's per-prayer alert choices for "Alerts on this watch".
            alertKeys = settings.alertKeys,
        )
        return json.encodeToString(s)
    }

    /** A place for a point: named after the nearest listed city, in the watch's own time zone. */
    fun placeFor(c: Coordinates, nearWord: String, zone: ZoneId = ZoneId.systemDefault()): Place {
        val near = Cities.all.minByOrNull { Geo.distanceKm(c, Coordinates(it.lat, it.lng)) }
        val km = near?.let { Geo.distanceKm(c, Coordinates(it.lat, it.lng)) } ?: Double.MAX_VALUE
        return Place(
            name = when {
                near == null -> nearWord.replace("{city}", "").trim()
                km < 25 -> near.name
                else -> nearWord.replace("{city}", near.name)
            },
            countryCode = near?.country,
            countryName = near?.place()?.countryName,
            timeZoneId = zone.id,
            coordinates = c,
            district = if (near?.country == "ID" && km < 25) near.name else null,
        )
    }

    /** Cities to pick from: those in the watch's time zone first, then the rest, by name. */
    fun cityChoices(zone: ZoneId = ZoneId.systemDefault()): List<Cities.City> {
        val (here, rest) = Cities.all.distinctBy { it.name to it.country }.partition { it.zone == zone.id }
        return here.sortedBy { it.name } + rest.sortedBy { it.name }
    }

    /**
     * Asks the watch where it is: a recent last fix if there is one, else a fresh one, giving up
     * after 20 seconds. [done] gets null when there is no fix (no permission, no GPS, indoors).
     */
    @SuppressLint("MissingPermission")
    fun locate(context: Context, done: (Coordinates?) -> Unit) {
        val lm = context.getSystemService(LocationManager::class.java) ?: return done(null)
        val providers = runCatching { lm.getProviders(true) }.getOrDefault(emptyList())
        val last = providers.mapNotNull { runCatching { lm.getLastKnownLocation(it) }.getOrNull() }.maxByOrNull { it.time }
        if (last != null && System.currentTimeMillis() - last.time < 6 * 3600 * 1000L) {
            return done(Coordinates(last.latitude, last.longitude))
        }
        val provider = listOf("fused", LocationManager.NETWORK_PROVIDER, LocationManager.GPS_PROVIDER).firstOrNull { it in providers }
        val fallback = last?.let { Coordinates(it.latitude, it.longitude) }
        if (provider == null) return done(fallback)
        var answered = false
        val handler = Handler(Looper.getMainLooper())
        val cancel = CancellationSignal()
        fun answer(c: Coordinates?) {
            if (answered) return
            answered = true
            done(c)
        }
        handler.postDelayed({ cancel.cancel(); answer(fallback) }, 20_000)
        runCatching {
            lm.getCurrentLocation(provider, cancel, context.mainExecutor) { loc ->
                answer(loc?.let { Coordinates(it.latitude, it.longitude) } ?: fallback)
            }
        }.onFailure { answer(fallback) }
    }
}
