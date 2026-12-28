package com.prayertimesasia.core

import java.time.Duration
import java.time.Instant

/**
 * The wait between the azan and the start of jamaah (iqamah) at Masjidil Haram (Makkah) and Masjid Nabawi
 * (Madinah). Shown only when the phone is in one of the two Harams. ESTIMATES from reports, never an official
 * table, so every prayer is a range. Masjid Quba has its own card and its own iqamah times. Same rules as ios Core/HaramJamaah.swift and web core/haramJamaah.ts.
 * See docs/iqamah-haram.md.
 */
object HaramJamaah {
    enum class Site { MAKKAH, MADINAH, QUBA }

    private val madinahCentre = Coordinates(24.46727, 39.61098)
    /** How far from the middle of each Haram still counts as "in the Haram area". */
    private const val RADIUS_KM = 4.0
    /** Masjid Quba is about 3 km from Masjid Nabawi, inside its circle, so it is checked first and its own circle is small. */
    private val qubaCentre = Coordinates(24.43917, 39.61722)
    private const val QUBA_RADIUS_KM = 1.0

    fun site(c: Coordinates): Site? = when {
        Geo.distanceKm(Geo.kaaba, c) <= RADIUS_KM -> Site.MAKKAH
        Geo.distanceKm(qubaCentre, c) <= QUBA_RADIUS_KM -> Site.QUBA
        Geo.distanceKm(madinahCentre, c) <= RADIUS_KM -> Site.MADINAH
        else -> null
    }

    data class Gap(val low: Int, val high: Int) {
        /** One usual time (Masjid Quba), not a range. */
        val single: Boolean get() = low == high
    }

    /**
     * Minutes after the azan. Masjid Quba uses the Saudi ministry times for all mosques (Subuh 25, Maghrib 10,
     * others 20; Subuh and Isyak 10 in Ramadan).
     */
    fun gap(prayer: Prayer, site: Site, ramadan: Boolean = false): Gap? = if (site == Site.QUBA) when (prayer) {
        Prayer.FAJR -> if (ramadan) Gap(10, 10) else Gap(25, 25)
        Prayer.DHUHR, Prayer.ASR -> Gap(20, 20)
        Prayer.MAGHRIB -> Gap(10, 10)
        Prayer.ISHA -> if (ramadan) Gap(10, 10) else Gap(20, 20)
        else -> null
    } else when (prayer) {
        Prayer.FAJR -> Gap(14, 20)
        Prayer.DHUHR -> Gap(8, 13)
        Prayer.ASR -> Gap(8, 15)
        Prayer.MAGHRIB -> Gap(5, 8)
        Prayer.ISHA -> Gap(8, 13)
        else -> null
    }

    /** How early the card appears before the azan. Subuh starts earlier, so the first call before dawn is covered. No first call is known for Masjid Quba. */
    fun lead(prayer: Prayer, site: Site): Duration = Duration.ofMinutes(if (prayer == Prayer.FAJR && site != Site.QUBA) 75 else 20)
    val afterGrace: Duration = Duration.ofMinutes(15)
    /** Ramadan Isyak: the card stays this long after the usual latest time (Janazah, then the start of Taraweeh). */
    val taraweehStay: Duration = Duration.ofMinutes(45)
    /** Imsak is 10 minutes before Subuh. */
    val imsakBefore: Duration = Duration.ofMinutes(10)
    /** Friday: no iqamah wait, the khutbah starts at the azan. */
    val fridayStay: Duration = Duration.ofMinutes(45)
    /** Friday: about how long the azan lasts. After this the card says the khutbah is on. */
    val fridayAzan: Duration = Duration.ofMinutes(5)

    enum class FridayPart { BEFORE, AZAN, KHUTBAH }

    sealed class Phase {
        data class BeforeAzan(val prayer: Prayer, val azan: Instant, val firstCall: Boolean) : Phase()
        data class Waiting(val prayer: Prayer, val azan: Instant, val earliest: Instant, val latest: Instant, val nearly: Boolean) : Phase()
        data class Passed(val prayer: Prayer, val azan: Instant, val latest: Instant) : Phase()
        data class Friday(val azan: Instant, val part: FridayPart) : Phase()
    }

    private val prayers = listOf(Prayer.FAJR, Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)

    /** What to show right now, or null when it is not a time to catch jamaah. */
    fun phase(now: Instant, times: Map<Prayer, Instant>, site: Site, isFriday: Boolean, ramadan: Boolean = false): Phase? {
        for (p in prayers) {
            val azan = times[p] ?: continue
            val g = gap(p, site, ramadan) ?: continue
            val earliest = azan.plus(Duration.ofMinutes(g.low.toLong()))
            val latest = azan.plus(Duration.ofMinutes(g.high.toLong()))
            if (isFriday && p == Prayer.DHUHR) {
                if (now >= azan.minus(lead(p, site)) && now < azan) return Phase.Friday(azan, FridayPart.BEFORE)
                if (now >= azan && now < azan.plus(fridayStay)) {
                    return Phase.Friday(azan, if (now < azan.plus(fridayAzan)) FridayPart.AZAN else FridayPart.KHUTBAH)
                }
                continue
            }
            if (now >= azan.minus(lead(p, site)) && now < azan) return Phase.BeforeAzan(p, azan, p == Prayer.FAJR && site != Site.QUBA)
            if (now >= azan && now <= latest) {
                return Phase.Waiting(p, azan, earliest, latest, now >= latest.minus(Duration.ofMinutes(3)))
            }
            val stay = if (ramadan && p == Prayer.ISHA) taraweehStay else afterGrace
            if (now > latest && now <= latest.plus(stay)) return Phase.Passed(p, azan, latest)
        }
        return null
    }

    enum class Step { LEAD, AZAN, IQAMAH, JANAZAH, TARAWEEH, KHUTBAH, JUMAAT }

    /** The parts of the line in order, with one more mark than steps: where each part starts, then the end. */
    data class Line(val steps: List<Step>, val marks: List<Instant>) {
        /** Which part [now] is in, and how far along the whole line (0 to 1). All parts are drawn the same width. */
        fun position(now: Instant): Pair<Int, Double> {
            val seg = steps.indices.firstOrNull { now < marks[it + 1] } ?: (steps.size - 1)
            val length = maxOf(Duration.between(marks[seg], marks[seg + 1]).toMillis(), 1L)
            val frac = (Duration.between(marks[seg], now).toMillis().toDouble() / length).coerceIn(0.0, 1.0)
            return seg to (seg + frac) / steps.size
        }
    }

    /** Lead up, azan, iqamah, Janazah. Ramadan Isyak ends with Taraweeh. No Janazah prayer at Masjid Quba, it is taken to Masjid Nabawi. */
    fun line(prayer: Prayer, azan: Instant, site: Site, ramadan: Boolean = false): Line {
        val g = gap(prayer, site, ramadan) ?: Gap(14, 20)
        val earliest = azan.plus(Duration.ofMinutes(g.low.toLong()))
        val latest = azan.plus(Duration.ofMinutes(g.high.toLong()))
        val after = latest.plus(afterGrace)
        val quba = site == Site.QUBA
        if (ramadan && prayer == Prayer.ISHA) {
            val end = latest.plus(taraweehStay)
            return if (quba) Line(listOf(Step.AZAN, Step.IQAMAH, Step.TARAWEEH), listOf(azan, earliest, after, end))
            else Line(listOf(Step.AZAN, Step.IQAMAH, Step.JANAZAH, Step.TARAWEEH), listOf(azan, earliest, latest, after, end))
        }
        val start = azan.minus(lead(prayer, site))
        return if (quba) Line(listOf(Step.LEAD, Step.AZAN, Step.IQAMAH), listOf(start, azan, earliest, after))
        else Line(listOf(Step.LEAD, Step.AZAN, Step.IQAMAH, Step.JANAZAH), listOf(start, azan, earliest, latest, after))
    }

    /** Friday: azan, khutbah, the prayer, Janazah. No time is known for the end of the khutbah, so the line never moves past it. */
    fun fridayLine(azan: Instant, site: Site): Line {
        val steps = listOf(Step.AZAN, Step.KHUTBAH, Step.JUMAAT) + if (site == Site.QUBA) emptyList() else listOf(Step.JANAZAH)
        return Line(steps, listOf(azan, azan.plus(fridayAzan)) + List(steps.size - 1) { azan.plus(fridayStay) })
    }

    /** Whole minutes left until [date], rounded up, never below 0. */
    fun minutesLeft(date: Instant, from: Instant): Int =
        maxOf(0, Math.ceil(Duration.between(from, date).toMillis() / 60000.0).toInt())
}
