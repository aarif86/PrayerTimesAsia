package com.prayertimesasia.wear

import java.time.Instant
import java.time.ZoneId
import java.time.temporal.ChronoUnit

/**
 * What leads the watch, by the same rule as the phone's widgets: while a prayer's time is open that
 * prayer leads with the time left; from Syuruk to Zohor the next prayer leads. In Ramadan it counts to
 * Berbuka by day and Imsak at night. Minutes only.
 */
data class Lead(
    /** The prayer the count is about, also the row lit in the list. */
    val prayer: String,
    val name: String,
    /** True when the count runs to this prayer ("to go"), false when it is open ("left"). */
    val isNext: Boolean,
    /** "19m" or "1h 9m", rounded up, never seconds. */
    val count: String,
    /** The phone's words round the count, with a {time} hole: "{time} left". */
    val words: String,
    /** How far through this stretch we are, 0 to 1, for the watch face's ring. */
    val progress: Float,
    /** The moment the count runs to, in seconds. */
    val targetSec: Long = 0,
) {
    /** "1h 9m left". */
    val line: String get() = words.replace("{time}", count)

    /** Only the word, for under the count: "left". */
    val word: String get() = words.replace("{time}", " ").trim()

    companion object {
        fun of(s: WatchSnapshot, nowSec: Long): Lead? {
            val all = s.entries.sortedBy { it.t }
            val next = all.firstOrNull { it.t > nowSec } ?: return null
            // An older phone app starts its copy today, so between midnight and Subuh the open prayer is
            // last night's Isyak: today's, a day earlier.
            val current = all.lastOrNull { it.t <= nowSec }
                ?: all.firstOrNull { it.p == "isha" }?.let { it.copy(t = it.t - DAY) }?.takeIf { it.t <= nowSec }
                ?: return null
            fun lead(prayer: String, name: String, isNext: Boolean, from: Long, to: Long) = Lead(
                prayer = prayer, name = name, isNext = isNext, count = minutes(to - nowSec, s.unitH, s.unitM),
                words = (if (isNext) s.labelTimeToGo else s.labelTimeLeft) ?: if (isNext) "{time} to go" else "{time} left",
                progress = ((nowSec - from).toFloat() / (to - from).coerceAtLeast(1)).coerceIn(0f, 1f), targetSec = to,
            )
            s.fasts.sortedBy { it.berbuka }.firstOrNull { it.berbuka > nowSec }?.let { fast ->
                if (nowSec >= fast.imsak) return lead("maghrib", s.wordBerbuka ?: "Iftar", true, fast.imsak, fast.berbuka)
                // Imsak only when it is today's or tomorrow's, as on the phone.
                val days = ChronoUnit.DAYS.between(date(nowSec, s.zoneId), date(fast.imsak, s.zoneId))
                // Before the first fast the prayers keep their turn until only Subuh is left.
                val begun = s.fasts.any { it.berbuka <= nowSec }
                if (days <= 1 && (begun || fast.imsak < next.t)) {
                    // The night's stretch starts at Maghrib.
                    val from = all.lastOrNull { it.p == "maghrib" && it.t <= nowSec }?.t ?: current.t
                    return lead("fajr", s.wordImsak ?: "Imsak", true, from, fast.imsak)
                }
            }
            return if (current.p == "sunrise") lead(next.p, next.name, true, current.t, next.t)
            else lead(current.p, current.name, false, current.t, next.t)
        }

        /** "1h 9m" or "9m", rounded up to the minute. */
        fun minutes(seconds: Long, h: String, m: String): String {
            val total = ((seconds.coerceAtLeast(0) + 59) / 60).toInt().coerceAtLeast(1)
            val hh = total / 60
            val mm = total % 60
            return if (hh > 0) "$hh$h $mm$m" else "$total$m"
        }

        /** Today's list: the six times of the place's calendar day that [nowSec] falls in, as on the phone. */
        fun today(s: WatchSnapshot, nowSec: Long): List<WatchSnapshot.Entry> {
            val day = date(nowSec, s.zoneId)
            // By each day's Subuh, so an Isyak just past midnight (far north) stays with its own day.
            val all = s.entries.sortedBy { it.t }
            val fajrs = all.filter { it.p == "fajr" }
            val start = fajrs.firstOrNull { date(it.t, s.zoneId) == day } ?: fajrs.lastOrNull { it.t <= nowSec } ?: fajrs.firstOrNull() ?: return emptyList()
            val end = fajrs.firstOrNull { it.t > start.t }?.t ?: Long.MAX_VALUE
            return all.filter { it.t >= start.t && it.t < end }
        }

        private const val DAY = 86_400L
        private fun date(sec: Long, zone: ZoneId) = Instant.ofEpochSecond(sec).atZone(zone).toLocalDate()
    }
}
