package com.prayertimesasia.app.widget

import android.content.Context
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.prayertimesasia.app.PrayerApp
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.AppWords
import com.prayertimesasia.core.AlertChoice
import com.prayertimesasia.core.Geo
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.alertChoice
import com.prayertimesasia.core.RamadanWordKey
import com.prayertimesasia.core.RamadanWords
import com.prayertimesasia.core.Resolver
import com.prayertimesasia.core.Place
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import java.time.Instant

/**
 * Sends yesterday and the next 7 days of times, already merged with the official tables, to a paired
 * Wear OS watch, as the iPhone does for the Apple Watch. The watch needs no location or
 * network of its own. The words are sent too, so the watch speaks the phone's language.
 * The format is read by wear/.../WatchSnapshot.kt, keep the two in step.
 */
object WatchSender {
    const val PATH = "/prayer-snapshot"

    private var lastSent: String? = null

    /** Builds the snapshot for [r] from [now]; null when no place is set yet. Pure, so it is testable. */
    fun snapshotJson(r: Resolver, now: Instant, words: Words): String? {
        val place = r.activePlace ?: return null
        val entries = ArrayList<JsonObject>()
        val fasts = ArrayList<JsonObject>()
        for (offset in -1..6) {
            val day = r.day(now, offset) ?: continue
            if (r.isRamadanDay(day.time(Prayer.DHUHR))) {
                fasts += JsonObject(
                    mapOf(
                        "imsak" to JsonPrimitive(r.imsak(day).epochSecond),
                        "berbuka" to JsonPrimitive(day.time(Prayer.MAGHRIB).epochSecond),
                    ),
                )
            }
            for (p in Prayer.all) {
                val t = day.times[p] ?: continue
                entries += JsonObject(
                    mapOf(
                        "p" to JsonPrimitive(p.raw),
                        "name" to JsonPrimitive(r.prayerName(p, t)),
                        "t" to JsonPrimitive(t.epochSecond),
                        "time" to JsonPrimitive(r.formatted(t)),
                    ),
                )
            }
        }
        if (entries.isEmpty()) return null
        val c = place.coordinates
        val bearing = Geo.qiblaBearing(c)
        val alerts = Prayer.all.associate { p ->
            val choice = r.prefs.alertChoice(p, words.azanAvailable)
            p.raw to JsonPrimitive(
                when (choice) {
                    AlertChoice.AZAN -> words.azan
                    AlertChoice.NOTIFY -> words.notification
                    AlertChoice.ALARM -> words.alarm
                    AlertChoice.OFF -> words.off
                },
            )
        }
        val fastWords = RamadanWords.In(r.appLang)
        val alertKeys = Prayer.all.associate { p ->
            p.raw to JsonPrimitive(
                when (r.prefs.alertChoice(p, words.azanAvailable)) {
                    AlertChoice.AZAN -> "azan"
                    AlertChoice.NOTIFY -> "notify"
                    AlertChoice.ALARM -> "alarm"
                    AlertChoice.OFF -> "off"
                },
            )
        }
        return JsonObject(
            mapOf(
                "alertKeys" to JsonObject(alertKeys),
                "lat" to JsonPrimitive(c.latitude),
                "lon" to JsonPrimitive(c.longitude),
                "qibla" to JsonPrimitive(bearing),
                "qiblaPoint" to JsonPrimitive(Geo.compassPoint(bearing)),
                "qiblaKm" to JsonPrimitive(words.km(Geo.distanceKm(c, Geo.kaaba).toInt())),
                "wordNameIn" to JsonPrimitive(words.nameIn),
                "wordQibla" to JsonPrimitive(words.qibla),
                "wordTurnLeft" to JsonPrimitive(words.turnLeft),
                "wordTurnRight" to JsonPrimitive(words.turnRight),
                "wordFacing" to JsonPrimitive(words.facing),
                "wordAlerts" to JsonPrimitive(words.alertsTitle),
                "alerts" to JsonObject(alerts),
                "v" to JsonPrimitive(1),
                "place" to JsonPrimitive(place.name),
                "style" to JsonPrimitive(r.prefs.todayStyle.look.name.lowercase()),
                "labelNext" to JsonPrimitive(words.next),
                "labelLeft" to JsonPrimitive(words.left),
                "labelUntil" to JsonPrimitive(words.until),
                "labelTimeLeft" to JsonPrimitive(words.timeLeft),
                "labelTimeToGo" to JsonPrimitive(words.timeToGo),
                "fasts" to JsonArray(fasts),
                "wordImsak" to JsonPrimitive(fastWords(RamadanWordKey.imsak)),
                "wordBerbuka" to JsonPrimitive(fastWords(RamadanWordKey.berbuka)),
                "zone" to JsonPrimitive(place.timeZoneId),
                "hijriAdjustment" to JsonPrimitive(r.prefs.hijriAdjustment),
                "rtl" to JsonPrimitive(words.rtl),
                "unitH" to JsonPrimitive(words.h),
                "unitM" to JsonPrimitive(words.m),
                "entries" to JsonArray(entries),
                // So the watch keeps the same times on its own once these days run out.
                "phonePlace" to Json.encodeToJsonElement(Place.serializer(), place),
                "nudge" to JsonObject(r.prefs.prayerNudge.mapValues { JsonPrimitive(it.value) }),
                "methodId" to (r.prefs.methodOverrideId?.let { JsonPrimitive(it) } ?: JsonNull),
                "asr" to (r.prefs.asrOverride?.let { JsonPrimitive(it.raw) } ?: JsonNull),
            ),
        ).toString()
    }

    class Words(
        val next: String, val left: String, val until: String, val h: String, val m: String,
        val qibla: String = "Qibla", val turnLeft: String = "Turn left {deg}°", val turnRight: String = "Turn right {deg}°",
        val facing: String = "You're facing the qibla", val alertsTitle: String = "Alerts and alarms",
        val azan: String = "Azan", val notification: String = "Notification", val alarm: String = "Alarm", val off: String = "Off",
        val nameIn: String = "{name} in {time}",
        val azanAvailable: Boolean = true,
        val timeLeft: String = "{time} left", val timeToGo: String = "{time} to go",
        /** The app's language runs right to left. */
        val rtl: Boolean = false,
        /** "7,282 km" for a whole number of kilometres. */
        val km: (Int) -> String = { "$it km" },
    )

    /** Sends the snapshot when it changed. Safe to call often, and with no watch paired. */
    fun send(context: Context) {
        val app = context.applicationContext as? PrayerApp ?: return
        val r = app.state.widgetResolver()
        val words = Words(
            next = context.getString(R.string.today_nextPrayer),
            left = context.getString(R.string.today_leftLabel),
            until = context.getString(R.string.today_untilName),
            h = context.getString(R.string.phone_unit_h),
            m = context.getString(R.string.phone_unit_m),
            qibla = context.getString(R.string.qibla_title),
            turnLeft = context.getString(R.string.qibla_turnLeft),
            turnRight = context.getString(R.string.qibla_turnRight),
            facing = context.getString(R.string.qibla_youAreFacing),
            alertsTitle = context.getString(R.string.alerts_title),
            azan = context.getString(R.string.alerts_modeAzan),
            notification = context.getString(R.string.alerts_modeNotify),
            alarm = context.getString(R.string.alerts_modeAlarm),
            off = context.getString(R.string.alerts_modeOff),
            nameIn = context.getString(R.string.today_nextIn),
            timeLeft = context.getString(R.string.widget_timeLeft),
            timeToGo = context.getString(R.string.widget_timeToGo),
            azanAvailable = com.prayertimesasia.app.alarms.Azan.isAvailable(context),
            rtl = context.resources.configuration.layoutDirection == android.view.View.LAYOUT_DIRECTION_RTL,
            km = { n -> AppWords.fill(context.getString(R.string.common_km), arrayOf("n" to java.text.NumberFormat.getIntegerInstance(java.util.Locale.US).format(n))) },
        )
        val json = snapshotJson(r, Instant.now(), words) ?: return
        // The snapshot starts "now"; compare only what the watch would show differently.
        if (json == lastSent) return
        lastSent = json
        val request = PutDataMapRequest.create(PATH).apply { dataMap.putString("json", json) }
            .asPutDataRequest().setUrgent()
        // Phones without Google Play services (Huawei) have no watch link; do nothing there.
        runCatching { Wearable.getDataClient(context).putDataItem(request) }
    }
}
