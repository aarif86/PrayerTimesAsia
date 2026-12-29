package com.prayertimesasia.core

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/**
 * Journey to the Kaaba: a tracker for Umrah, Hajj or a visit. The person taps
 * "I'm here" at each stop (home, a transit city, Jeddah, Masjid al-Haram) and the
 * app keeps how far each stop was from the Kaaba. Nothing tracks in the background
 * and nothing leaves the phone. Same rules as the web app (web/src/core/kaabaJourney.ts).
 * Pure maths here; AppState keeps the list and the screens draw it.
 */
object Kaaba {
    @Serializable
    enum class Kind { @SerialName("umrah") UMRAH, @SerialName("hajj") HAJJ, @SerialName("visit") VISIT }

    @Serializable
    enum class StopKind { @SerialName("start") START, @SerialName("stop") STOP, @SerialName("haram") HARAM, @SerialName("kaaba") KAABA }

    @Serializable
    data class Stop(
        val kind: StopKind,
        /** The place's name as the app showed it when the stop was marked. */
        val name: String,
        val countryCode: String? = null,
        val coordinates: Coordinates,
        /** When the stop was marked, epoch milliseconds. */
        val at: Long,
        /** Kilometres to the Kaaba from this stop, kept at full precision. */
        val km: Double,
    )

    @Serializable
    data class Journey(
        val id: String,
        val kind: Kind,
        val startedAt: Long,
        val stops: List<Stop>,
        /** Set when the person marks the Kaaba, or ends the journey. */
        val doneAt: Long? = null,
        /** Countries the app already asked about, so it asks once per country. */
        val asked: List<String> = emptyList(),
    ) {
        val last: Stop get() = stops.last()
        val isActive: Boolean get() = doneAt == null
        /** The last stop is the Kaaba itself. */
        val arrived: Boolean get() = last.kind == StopKind.KAABA
    }

    /** Where the person is now: the app's place, its name as shown. */
    data class Here(val name: String, val countryCode: String?, val coordinates: Coordinates) {
        companion object {
            fun of(p: Place) = Here(p.name, p.countryCode, p.coordinates)
        }
    }

    /** Inside this distance of the Kaaba the stop is Masjid al-Haram and the next tap is the Kaaba. */
    const val HARAM_KM = 1.5
    /** A tap closer than this to the last stop changes nothing (same city twice). */
    private const val SAME_PLACE_KM = 25.0
    /** In Makkah, arriving in the city is a stop of its own before the Haram. */
    private const val MAKKAH_KM = 30.0

    fun start(kind: Kind, from: Here, now: Long, id: String = "j" + now.toString(36)): Journey =
        Journey(id, kind, now, listOf(stopAt(from, StopKind.START, now)), null, listOfNotNull(from.countryCode))

    private fun stopAt(p: Here, kind: StopKind, now: Long) =
        Stop(kind, p.name, p.countryCode, p.coordinates, now, Geo.distanceKm(p.coordinates, Geo.kaaba))

    /** What "I'm here" would do now: a new stop, the Haram, nothing (same place), or the Kaaba itself. */
    enum class Action { STOP, HARAM, SAME, KAABA }

    fun hereAction(j: Journey, here: Here): Action {
        val last = j.last
        if (last.kind == StopKind.HARAM) return Action.KAABA
        val km = Geo.distanceKm(here.coordinates, Geo.kaaba)
        if (km <= HARAM_KM) return Action.HARAM
        val moved = Geo.distanceKm(here.coordinates, last.coordinates)
        if (moved < SAME_PLACE_KM && !(km <= MAKKAH_KM && last.km > MAKKAH_KM)) return Action.SAME
        return Action.STOP
    }

    /** Marks where the person is. Returns a new journey; the old one is left as it was. */
    fun markHere(j: Journey, here: Here, now: Long): Journey {
        if (!j.isActive) return j
        val act = hereAction(j, here)
        if (act == Action.SAME) return j
        val code = here.countryCode
        val asked = if (code != null && code !in j.asked) j.asked + code else j.asked
        if (act == Action.KAABA) {
            return j.copy(asked = asked, doneAt = now, stops = j.stops + Stop(StopKind.KAABA, "", "SA", Geo.kaaba, now, 0.0))
        }
        return j.copy(asked = asked, stops = j.stops + stopAt(here, if (act == Action.HARAM) StopKind.HARAM else StopKind.STOP, now))
    }

    /** Takes back the last stop, if it is not the start. */
    fun undoLast(j: Journey): Journey = if (j.stops.size <= 1) j else j.copy(doneAt = null, stops = j.stops.dropLast(1))

    /**
     * Should the app ask "Mark this stop?" when it opens here? Once per new country,
     * and once on arriving in Makkah, never for the place already marked.
     */
    /** A journey with no new stop for this long is treated as over (people forget to end it). */
    private const val STALE_DAYS = 7L

    /**
     * Has this journey quietly finished? True when the last stop is more than a week old,
     * or when the person is back in the country they started in after being somewhere else.
     */
    fun shouldEnd(j: Journey?, here: Here, now: Long): Boolean {
        if (j == null || !j.isActive) return false
        if (now - j.last.at > STALE_DAYS * 86_400_000L) return true
        val home = j.stops.first().countryCode ?: return false
        return here.countryCode == home && j.stops.any { it.countryCode != null && it.countryCode != home }
    }

    fun shouldAsk(j: Journey?, here: Here): Boolean {
        if (j == null || !j.isActive) return false
        val last = j.last
        if (last.kind == StopKind.HARAM) return false
        val km = Geo.distanceKm(here.coordinates, Geo.kaaba)
        if (km <= MAKKAH_KM && last.km > MAKKAH_KM) return hereAction(j, here) != Action.SAME
        val code = here.countryCode ?: return false
        if (code in j.asked) return false
        return hereAction(j, here) == Action.STOP
    }

    /** Remembers that the app asked about this country (the answer was Not now). */
    fun markAsked(j: Journey, code: String?): Journey = if (code == null || code in j.asked) j else j.copy(asked = j.asked + code)

    data class Summary(
        /** Kilometres between the stops, added up along great circles. */
        val travelledKm: Double,
        /** How far the qibla direction swung from home to the last stop before the Haram. */
        val qiblaTurned: Int,
        val stops: Int,
        val countries: Int,
        val days: Int,
    )

    fun summary(j: Journey, now: Long): Summary {
        var travelled = 0.0
        for (i in 1 until j.stops.size) travelled += Geo.distanceKm(j.stops[i - 1].coordinates, j.stops[i].coordinates)
        val away = j.stops.filter { it.kind != StopKind.KAABA && it.km > 5 }
        val first = away.firstOrNull()
        val last = away.lastOrNull()
        val turned = if (first != null && last != null && first !== last)
            abs(Geo.angleDelta(Geo.qiblaBearing(last.coordinates), Geo.qiblaBearing(first.coordinates))) else 0.0
        val end = j.doneAt ?: now
        return Summary(
            travelledKm = travelled,
            qiblaTurned = turned.roundToInt(),
            stops = max(0, j.stops.size - 1),
            countries = j.stops.mapNotNull { it.countryCode }.toSet().size,
            days = max(1, ceil((end - j.startedAt) / 86_400_000.0).toInt()),
        )
    }

    /**
     * Honest rounding for the distance to the Kaaba: whole tens far away, whole km nearer,
     * and "about" in metres at the end, because a phone's location is only good to tens of metres.
     * Exactly one of km and m is set.
     */
    data class Rounded(val km: Double? = null, val m: Long? = null)

    fun rounded(km: Double): Rounded = when {
        km >= 1000 -> Rounded(km = (km / 10).roundToLong() * 10.0)
        km >= 10 -> Rounded(km = km.roundToLong().toDouble())
        km >= 1 -> Rounded(km = (km * 10).roundToLong() / 10.0)
        else -> Rounded(m = max(50L, (km * 1000 / 50).roundToLong() * 50))
    }

    /** Share of the way done, 0 to 1, from the first stop's distance. */
    fun progress(j: Journey, nowKm: Double? = null): Double {
        if (j.doneAt != null) return 1.0
        val start = j.stops.first().km
        val km = nowKm ?: j.last.km
        return if (start <= 0) 1.0 else min(1.0, max(0.0, 1 - km / start))
    }

    /** Screenshots only: a made-up Umrah from Singapore, up to [step] (start, doha, jeddah, haram, done). */
    fun demo(step: String?, now: Long): List<Journey> {
        val order = listOf("start", "doha", "jeddah", "haram", "done")
        val upto = order.indexOf(step ?: "")
        if (upto < 0) return emptyList()
        val t0 = now - 2 * 86_400_000L
        val places = listOf(
            Here("Singapore", "SG", Coordinates(1.3521, 103.8198)),
            Here("Doha", "QA", Coordinates(25.2731, 51.6081)),
            Here("Jeddah", "SA", Coordinates(21.6796, 39.1565)),
            Here("Makkah", "SA", Coordinates(21.4229, 39.8262)),
        )
        var j = start(Kind.UMRAH, places[0], t0, "demo")
        for (i in 1..min(upto, 3)) j = markHere(j, places[i], t0 + i * 12 * 3_600_000L)
        if (upto == 4) j = markHere(j, places[3], t0 + 40 * 3_600_000L)
        return listOf(j)
    }
}
