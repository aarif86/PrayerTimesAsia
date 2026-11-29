package com.prayertimesasia.core

/**
 * "Match my masjid": a few minutes earlier or later for one prayer, only where
 * the times are worked out on the phone (formula or calculated). Where the app
 * copies an authority's published timetable, or a masjid's own timetable, the
 * times are never edited. Imsak and sunrise are never moved.
 *
 * Same rules as web/src/core/nudge.ts and iPhone Core/Nudge.swift. Stored as
 * minutes by prayer name, so the saved settings read the same everywhere.
 */
object Nudge {
    const val MAX_MINUTES = 10
    val prayers: List<Prayer> = Prayer.obligatory

    fun allowed(kind: TimeKind): Boolean = kind == TimeKind.FORMULA || kind == TimeKind.CALCULATED

    fun clamp(n: Int): Int = n.coerceIn(-MAX_MINUTES, MAX_MINUTES)

    /** Only the prayers with a non-zero nudge, clamped; anything else is dropped. */
    fun clean(n: Map<String, Int>): Map<String, Int> =
        prayers.mapNotNull { p -> clamp(n[p.raw] ?: 0).takeIf { it != 0 }?.let { p.raw to it } }.toMap()

    /** "+2" or "−3" for the screen. */
    fun label(m: Int): String = (if (m > 0) "+" else "−") + kotlin.math.abs(m)

    /** The day with each nudged prayer moved; the same day when there is nothing to move. */
    fun apply(day: PrayerDay, nudges: Map<String, Int>): PrayerDay {
        val moved = clean(nudges)
        if (moved.isEmpty()) return day
        val times = day.times.toMutableMap()
        val minutes = mutableMapOf<Prayer, Int>()
        for (p in prayers) {
            val m = moved[p.raw] ?: continue
            val t = times[p] ?: continue
            times[p] = t.plusSeconds(m * 60L)
            minutes[p] = m
        }
        return day.copy(times = times, nudged = minutes)
    }
}
