package com.prayertimesasia.core

import java.time.Duration
import java.time.Instant

/**
 * The wait between the azan and the start of jamaah (iqamah) at Masjidil Haram (Makkah) and Masjid Nabawi
 * (Madinah). Shown only when the phone is in one of the two Harams. ESTIMATES from reports, never an official
 * table, so every prayer is a range. Same rules as ios Core/HaramJamaah.swift and web core/haramJamaah.ts.
 * See docs/iqamah-haram.md.
 */
object HaramJamaah {
    enum class Site { MAKKAH, MADINAH }

    private val madinahCentre = Coordinates(24.46727, 39.61098)
    /** How far from the middle of each Haram still counts as "in the Haram area". */
    private const val RADIUS_KM = 4.0

    fun site(c: Coordinates): Site? = when {
        Geo.distanceKm(Geo.kaaba, c) <= RADIUS_KM -> Site.MAKKAH
        Geo.distanceKm(madinahCentre, c) <= RADIUS_KM -> Site.MADINAH
        else -> null
    }

    data class Gap(val low: Int, val high: Int)

    /** Minutes after the azan. */
    fun gap(prayer: Prayer): Gap? = when (prayer) {
        Prayer.FAJR -> Gap(14, 20)
        Prayer.DHUHR -> Gap(8, 13)
        Prayer.ASR -> Gap(8, 13)
        Prayer.MAGHRIB -> Gap(5, 8)
        Prayer.ISHA -> Gap(8, 13)
        else -> null
    }

    /** How early the card appears before the azan. Subuh starts earlier, so the first call before dawn is covered. */
    fun lead(prayer: Prayer): Duration = Duration.ofMinutes(if (prayer == Prayer.FAJR) 75 else 20)
    val afterGrace: Duration = Duration.ofMinutes(15)
    /** Ramadan Isyak: the card stays this long after the usual latest time (Janazah, then the start of Taraweeh). */
    val taraweehStay: Duration = Duration.ofMinutes(45)
    /** Imsak is 10 minutes before Subuh. */
    val imsakBefore: Duration = Duration.ofMinutes(10)
    /** Friday: no iqamah wait, the khutbah starts at the azan. */
    val fridayStay: Duration = Duration.ofMinutes(45)

    sealed class Phase {
        data class BeforeAzan(val prayer: Prayer, val azan: Instant, val firstCall: Boolean) : Phase()
        data class Waiting(val prayer: Prayer, val azan: Instant, val earliest: Instant, val latest: Instant, val nearly: Boolean) : Phase()
        data class Passed(val prayer: Prayer, val azan: Instant, val latest: Instant) : Phase()
        data class Friday(val azan: Instant, val started: Boolean) : Phase()
    }

    private val prayers = listOf(Prayer.FAJR, Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)

    /** What to show right now, or null when it is not a time to catch jamaah. */
    fun phase(now: Instant, times: Map<Prayer, Instant>, isFriday: Boolean, ramadan: Boolean = false): Phase? {
        for (p in prayers) {
            val azan = times[p] ?: continue
            val g = gap(p) ?: continue
            val earliest = azan.plus(Duration.ofMinutes(g.low.toLong()))
            val latest = azan.plus(Duration.ofMinutes(g.high.toLong()))
            if (isFriday && p == Prayer.DHUHR) {
                if (now >= azan.minus(lead(p)) && now < azan) return Phase.Friday(azan, false)
                if (now >= azan && now < azan.plus(fridayStay)) return Phase.Friday(azan, true)
                continue
            }
            if (now >= azan.minus(lead(p)) && now < azan) return Phase.BeforeAzan(p, azan, p == Prayer.FAJR)
            if (now >= azan && now <= latest) {
                return Phase.Waiting(p, azan, earliest, latest, now >= latest.minus(Duration.ofMinutes(3)))
            }
            val stay = if (ramadan && p == Prayer.ISHA) taraweehStay else afterGrace
            if (now > latest && now <= latest.plus(stay)) return Phase.Passed(p, azan, latest)
        }
        return null
    }

    /** Whole minutes left until [date], rounded up, never below 0. */
    fun minutesLeft(date: Instant, from: Instant): Int =
        maxOf(0, Math.ceil(Duration.between(from, date).toMillis() / 60000.0).toInt())
}
