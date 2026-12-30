package com.prayertimesasia.wear

import android.content.Context
import android.view.View
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.ZoneId

/**
 * What the phone sends (app/.../widget/WatchSender.kt): yesterday and the next 7 days of times, the look,
 * and the phone's own words, so the watch needs no location, network or word list.
 */
@Serializable
data class WatchSnapshot(
    val v: Int = 1,
    val place: String = "",
    /** centre, sunpath, bands, simple or gold. */
    val style: String = "centre",
    val labelNext: String = "Next prayer",
    val labelLeft: String = "left to pray",
    /** Has a {name} hole, like "until {name}". */
    val labelUntil: String = "until {name}",
    /** "{time} left" and "{time} to go" in the phone's language; null from an older phone app or the watch itself (SnapshotStore fills them in). */
    val labelTimeLeft: String? = null,
    val labelTimeToGo: String? = null,
    /** Ramadan fasts among these days, and the phone's words for the two moments ("Imsak", "Iftar" or "Berbuka"). */
    val fasts: List<Fast> = emptyList(),
    val wordImsak: String? = null,
    val wordBerbuka: String? = null,
    /** The place's time zone. */
    val zone: String? = null,
    /** The person's own Hijri days added or taken away, for Ramadan once the phone's days run out. */
    val hijriAdjustment: Int = 0,
    /** True when the phone app's language runs right to left; null from an older phone app or the watch itself. */
    val rtl: Boolean? = null,
    val unitH: String = "h",
    val unitM: String = "m",
    val entries: List<Entry> = emptyList(),
    val lat: Double = 0.0,
    val lon: Double = 0.0,
    /** Degrees clockwise from true north to the Ka'bah, and its words. */
    val qibla: Double = -1.0,
    val qiblaPoint: String = "",
    val qiblaKm: String = "",
    val wordQibla: String = "Qibla",
    /** Have a {deg} hole. */
    val wordTurnLeft: String = "Turn left {deg}°",
    val wordTurnRight: String = "Turn right {deg}°",
    val wordFacing: String = "You're facing the qibla",
    val wordAlerts: String = "Alerts and alarms",
    /** Prayer raw name to its choice word: Azan, Notification, Alarm or Off. */
    val alerts: Map<String, String> = emptyMap(),
    /** Prayer raw name to azan, notify, alarm or off, for the icon. */
    /** "{name} in {time}" in the phone's language. */
    val wordNameIn: String = "{name} in {time}",
    val alertKeys: Map<String, String> = emptyMap(),
    /** True when the watch worked these out itself (LocalTimes), with no phone. The phone never sends it. */
    val fromWatch: Boolean = false,
    /** The phone's place and its own time settings, so the watch keeps them once the phone's days run out. */
    val phonePlace: com.prayertimesasia.core.Place? = null,
    /** Match my masjid: prayer raw name to minutes moved. */
    val nudge: Map<String, Int> = emptyMap(),
    val methodId: String? = null,
    /** "standard" or "hanafi", or null for the place's own. */
    val asr: String? = null,
) {
    @Serializable
    data class Entry(val p: String, val name: String, val t: Long, val time: String)

    @Serializable
    data class Fast(val imsak: Long, val berbuka: Long)

    /** The place's zone, else (an older phone app) the watch's own. */
    val zoneId: ZoneId get() = zone?.let { runCatching { ZoneId.of(it) }.getOrNull() } ?: phonePlace?.zone ?: ZoneId.systemDefault()

    /** The phone app's direction, since the words are the phone's, else the watch's own. */
    fun runsRightToLeft(context: Context): Boolean =
        rtl ?: (context.resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL)

    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun parse(text: String?): WatchSnapshot? =
            runCatching { json.decodeFromString<WatchSnapshot>(text ?: return null) }.getOrNull()?.takeIf { it.entries.isNotEmpty() }
    }
}
