package com.prayertimesasia.core

import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

object Geo {
    val kaaba = Coordinates(21.422487, 39.826206)
    const val EARTH_RADIUS_KM = 6371.0088

    /** Initial great-circle bearing from [from] to the Kaaba, degrees clockwise from true north. */
    fun qiblaBearing(from: Coordinates): Double = bearing(from, kaaba)

    fun bearing(a: Coordinates, b: Coordinates): Double {
        val p1 = Math.toRadians(a.latitude)
        val p2 = Math.toRadians(b.latitude)
        val dl = Math.toRadians(b.longitude - a.longitude)
        val y = sin(dl) * cos(p2)
        val x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)
        return Astro.fix(Math.toDegrees(atan2(y, x)), 360.0)
    }

    /** Haversine distance in kilometres. */
    fun distanceKm(a: Coordinates, b: Coordinates): Double {
        val p1 = Math.toRadians(a.latitude)
        val p2 = Math.toRadians(b.latitude)
        val dp = p2 - p1
        val dl = Math.toRadians(b.longitude - a.longitude)
        val h = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return 2 * EARTH_RADIUS_KM * asin(min(1.0, sqrt(h)))
    }

    /** Inside this many km of the Kaaba a phone cannot point at it: location and compass errors are as big as the distance. */
    const val HARAM_CLOSE_KM = 0.4
    /** Out to here the arrow still shows, with a note that it is less exact. */
    const val HARAM_NEAR_KM = 2.0

    /** How far off a place may be when it is not a live fix: picked by hand ("Makkah" in the list is the Kaaba itself) or saved earlier. */
    const val NOT_LIVE_METRES = 2000.0

    enum class QiblaZone { HARAM, UNSURE, NEAR, FAR }

    /**
     * How the Qibla screen treats a distance to the Kaaba: no arrow, "not sure where you are", arrow with a note,
     * or the normal compass. When the location may be further off than the Kaaba is away, any direction is possible,
     * so there is no arrow either. The same goes for a fix rougher than the Haram ring.
     */
    fun qiblaZone(km: Double, accuracyMetres: Double = 0.0): QiblaZone = when {
        km < HARAM_CLOSE_KM && accuracyMetres <= HARAM_CLOSE_KM * 1000 -> QiblaZone.HARAM
        accuracyMetres >= km * 1000 -> QiblaZone.UNSURE
        // Further out the note also shows while the fix is rough enough to turn the arrow by about 15 degrees.
        km < HARAM_NEAR_KM || accuracyMetres > km * 250 -> QiblaZone.NEAR
        else -> QiblaZone.FAR
    }

    /**
     * Should a new fix replace the last one? A phone mixes good GPS fixes with rough Wi-Fi or cell ones.
     * A clearly rougher fix that still agrees with a recent good one tells us nothing new.
     */
    fun betterFix(oldAgeSeconds: Double, oldAccuracy: Double, newAccuracy: Double, movedMetres: Double): Boolean =
        oldAgeSeconds > 120 || newAccuracy <= max(50.0, oldAccuracy * 2) || movedMetres > oldAccuracy + newAccuracy

    /** Metres to show for a short distance, in steps of 10 (never 0). */
    fun nearMetres(km: Double): Int = max(10, Math.round(km * 100).toInt() * 10)

    private val points = listOf("N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
        "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW")

    /** "NW", "WNW"... for the compass caption. */
    fun compassPoint(degrees: Double): String = points[((Astro.fix(degrees, 360.0) + 11.25) / 22.5).toInt() % 16]

    /** Signed smallest difference a - b in (-180, 180]. */
    fun angleDelta(a: Double, b: Double): Double {
        var d = Astro.fix(a - b, 360.0)
        if (d > 180) d -= 360
        return d
    }
}
