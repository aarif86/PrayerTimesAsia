package com.prayertimesasia.core

import java.time.Duration
import java.time.Instant
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/**
 * Which prayers fall before, during and after a flight, so a traveller can plan them.
 * Maths on the typed flight times and the two places only. Guidance, not a fatwa.
 * Same rules as ios/Core/FlightPlan.swift and web/src/core/flightPlan.ts.
 */
object FlightPlan {
    enum class Advice { BEFORE_OR_AIR, IN_THE_AIR, AIR_OR_LANDING, AFTER_LANDING }

    data class Row(val prayer: Prayer, val place: Place, val start: Instant, val end: Instant, val advice: Advice)

    private val five = listOf(Prayer.FAJR, Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)

    private data class Window(val prayer: Prayer, val start: Instant, val end: Instant)

    private fun windows(place: Place, around: Instant): List<Window> {
        val method = place.profile.method
        val asr = place.profile.asr
        val out = mutableListOf<Window>()
        for (offset in -1..1) {
            val day = around.plus(Duration.ofDays(offset.toLong()))
            val d = PrayerEngine.compute(day, place.zone, place.coordinates, method, asr)
            val next = PrayerEngine.compute(day.plus(Duration.ofDays(1)), place.zone, place.coordinates, method, asr)
            val t = d.times
            out += Window(Prayer.FAJR, t.getValue(Prayer.FAJR), t.getValue(Prayer.SUNRISE))
            out += Window(Prayer.DHUHR, t.getValue(Prayer.DHUHR), t.getValue(Prayer.ASR))
            out += Window(Prayer.ASR, t.getValue(Prayer.ASR), t.getValue(Prayer.MAGHRIB))
            out += Window(Prayer.MAGHRIB, t.getValue(Prayer.MAGHRIB), t.getValue(Prayer.ISHA))
            out += Window(Prayer.ISHA, t.getValue(Prayer.ISHA), next.times.getValue(Prayer.FAJR))
        }
        return out
    }

    fun rows(from: Place, to: Place, departs: Instant, arrives: Instant): List<Row> {
        if (!arrives.isAfter(departs)) return emptyList()
        val rows = mutableListOf<Row>()
        val seen = mutableSetOf<String>()
        fun add(r: Row) { if (seen.add("${r.place.id}-${r.prayer.raw}-${r.start.epochSecond}")) rows += r }
        for (w in windows(from, departs)) {
            if (w.prayer !in five) continue
            if (!(w.end.isAfter(departs) && w.start.isBefore(arrives))) continue
            add(Row(w.prayer, from, w.start, w.end, if (w.start.isBefore(departs)) Advice.BEFORE_OR_AIR else Advice.IN_THE_AIR))
        }
        for (w in windows(to, arrives)) {
            if (w.prayer !in five) continue
            if (!(w.end.isAfter(arrives) && w.start.isBefore(arrives.plus(Duration.ofHours(10))) && w.end.isAfter(departs))) continue
            if (!(!w.start.isBefore(departs.minusSeconds(1)) || w.end.isAfter(arrives))) continue
            add(Row(w.prayer, to, w.start, w.end, if (w.start.isBefore(arrives)) Advice.AIR_OR_LANDING else Advice.AFTER_LANDING))
        }
        return rows.sortedBy { it.start }
    }

    /** A point [f] of the way along the great circle from [a] to [b]. */
    fun intermediate(a: Coordinates, b: Coordinates, f: Double): Coordinates {
        val p1 = Math.toRadians(a.latitude); val l1 = Math.toRadians(a.longitude)
        val p2 = Math.toRadians(b.latitude); val l2 = Math.toRadians(b.longitude)
        val d = Geo.distanceKm(a, b) / Geo.EARTH_RADIUS_KM
        if (d < 1e-9) return a
        val ca = sin((1 - f) * d) / sin(d)
        val cb = sin(f * d) / sin(d)
        val x = ca * cos(p1) * cos(l1) + cb * cos(p2) * cos(l2)
        val y = ca * cos(p1) * sin(l1) + cb * cos(p2) * sin(l2)
        val z = ca * sin(p1) + cb * sin(p2)
        return Coordinates(Math.toDegrees(atan2(z, hypot(x, y))), Math.toDegrees(atan2(y, x)))
    }

    data class Estimate(val position: Coordinates, val course: Double)

    /** Where the plane probably is and its heading, from the typed times. Null when not flying. */
    fun estimate(from: Coordinates, to: Coordinates, departs: Instant, arrives: Instant, now: Instant): Estimate? {
        if (!arrives.isAfter(departs) || now.isBefore(departs) || now.isAfter(arrives)) return null
        val total = Duration.between(departs, arrives).toMillis().toDouble()
        val f = (Duration.between(departs, now).toMillis() / total).coerceIn(0.0, 0.999)
        val here = intermediate(from, to, f)
        val ahead = intermediate(from, to, minOf(1.0, f + 0.01))
        return Estimate(here, Geo.bearing(here, ahead))
    }

    /** The Qibla's angle from the front of the plane, degrees clockwise. */
    fun relativeAngle(position: Coordinates, course: Double): Double =
        Astro.fix(Geo.qiblaBearing(position) - course, 360.0)

    /** The Qibla as an hour on a clock face, 12 being the front of the plane. */
    fun clockHour(position: Coordinates, course: Double): Int {
        val h = Math.round(relativeAngle(position, course) / 30).toInt() % 12
        return if (h == 0) 12 else h
    }
}
