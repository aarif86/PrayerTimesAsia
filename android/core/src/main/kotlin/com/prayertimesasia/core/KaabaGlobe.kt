package com.prayertimesasia.core

import kotlin.math.PI
import kotlin.math.acos
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * The globe on the Journey to the Kaaba screens, as maths only: an orthographic view
 * turned so the whole route sits in the middle, the great circle between stops, and
 * where a point lands. The screens and the share card draw from these numbers.
 * Same as web/src/ui/kaabaGlobe.tsx. Land outlines: Natural Earth 110m, public domain.
 */
object KaabaGlobe {
    private const val RAD = PI / 180

    data class View(val lon0: Double, val lat0: Double, val r: Double, val cx: Double, val cy: Double)

    /** A point on the globe; [front] below 0 is the far side, pinned to the edge. */
    data class Pt(val x: Double, val y: Double, val front: Double)

    fun project(v: View, lon: Double, lat: Double): Pt {
        val p = lat * RAD
        val l = (lon - v.lon0) * RAD
        val p0 = v.lat0 * RAD
        val front = sin(p0) * sin(p) + cos(p0) * cos(p) * cos(l)
        var x = cos(p) * sin(l)
        var y = cos(p0) * sin(p) - sin(p0) * cos(p) * cos(l)
        if (front < 0) {
            val n = hypot(x, y).takeIf { it > 0 } ?: 1.0
            x /= n; y /= n
        }
        return Pt(v.cx + v.r * x, v.cy - v.r * y, front)
    }

    fun project(v: View, c: Coordinates): Pt = project(v, c.longitude, c.latitude)

    /** Points (lon, lat) along the great circle from [a] to [b]. */
    fun greatCircle(a: Coordinates, b: Coordinates, steps: Int = 48): List<Pair<Double, Double>> {
        fun vec(c: Coordinates): DoubleArray {
            val p = c.latitude * RAD
            val l = c.longitude * RAD
            return doubleArrayOf(cos(p) * cos(l), cos(p) * sin(l), sin(p))
        }
        val va = vec(a)
        val vb = vec(b)
        val dot = min(1.0, max(-1.0, va[0] * vb[0] + va[1] * vb[1] + va[2] * vb[2]))
        val w = acos(dot)
        return (0..steps).map { i ->
            val t = i.toDouble() / steps
            val s1 = if (w < 1e-9) 1 - t else sin((1 - t) * w) / sin(w)
            val s2 = if (w < 1e-9) t else sin(t * w) / sin(w)
            val x = s1 * va[0] + s2 * vb[0]
            val y = s1 * va[1] + s2 * vb[1]
            val z = s1 * va[2] + s2 * vb[2]
            atan2(y, x) / RAD to atan2(z, hypot(x, y)) / RAD
        }
    }

    /** Turns the globe so the route and the Kaaba sit in the middle of a [size] square. */
    fun viewFor(points: List<Coordinates>, size: Double): View {
        var x = 0.0; var y = 0.0; var z = 0.0
        for (c in points + Geo.kaaba) {
            val p = c.latitude * RAD
            val l = c.longitude * RAD
            x += cos(p) * cos(l); y += cos(p) * sin(l); z += sin(p)
        }
        val lon0 = atan2(y, x) / RAD
        val lat0 = atan2(z, hypot(x, y)) / RAD
        return View(lon0, lat0 + 6, size * 0.47, size / 2, size / 2)
    }

    /** Land rings that show on the near side, as screen points. Each ring in [rings] is lon, lat, lon, lat... */
    fun land(v: View, rings: List<DoubleArray>): List<List<Pt>> = rings.mapNotNull { r ->
        val pts = (0 until r.size / 2).map { project(v, r[it * 2], r[it * 2 + 1]) }
        if (pts.any { it.front > 0 }) pts else null
    }

    /** The light grid: runs of near-side points along every 30 degrees. */
    fun grid(v: View): List<List<Pt>> {
        val out = mutableListOf<List<Pt>>()
        fun line(pts: List<Pair<Double, Double>>) {
            var run = mutableListOf<Pt>()
            for ((lo, la) in pts) {
                val p = project(v, lo, la)
                if (p.front > 0.02) run.add(p) else { if (run.size > 1) out.add(run); run = mutableListOf() }
            }
            if (run.size > 1) out.add(run)
        }
        for (la in -60..60 step 30) line((0..72).map { (it * 5 - 180).toDouble() to la.toDouble() })
        for (lo in -180 until 180 step 30) line((0..36).map { lo.toDouble() to (it * 5 - 90).toDouble() })
        return out
    }

    /** The route: solid where the person has been ([been]), dashed where they are going ([toGo]). */
    data class Route(val been: List<List<Pt>>, val toGo: List<List<Pt>>)

    fun route(v: View, stops: List<Coordinates>, arrived: Boolean): Route {
        val been = mutableListOf<List<Pt>>()
        val toGo = mutableListOf<List<Pt>>()
        val all = stops + Geo.kaaba
        for (i in 1 until all.size) {
            val done = if (i < stops.size) true else arrived
            val pts = greatCircle(all[i - 1], all[i]).map { (lo, la) -> project(v, lo, la) }
            (if (done) been else toGo).add(pts)
        }
        return Route(been, toGo)
    }

    /** Where to put a few country names, so the globe reads as a real map. */
    val countryLabels: List<Triple<String, Double, Double>> = listOf(
        Triple("SA", 24.5, 44.5), Triple("IR", 32.5, 54.0), Triple("IQ", 33.0, 43.5), Triple("EG", 26.5, 30.0), Triple("TR", 39.0, 35.0),
        Triple("PK", 29.5, 69.0), Triple("IN", 22.0, 79.0), Triple("CN", 35.0, 103.0), Triple("TH", 15.5, 101.0), Triple("ID", -2.0, 117.0),
        Triple("MY", 4.5, 114.0), Triple("OM", 20.5, 56.5), Triple("YE", 15.5, 47.5), Triple("AF", 33.5, 66.0), Triple("SD", 15.0, 30.0),
        Triple("ET", 8.5, 39.5), Triple("KZ", 48.0, 67.0), Triple("MN", 46.5, 103.0), Triple("MM", 21.0, 96.0), Triple("VN", 14.0, 108.0),
        Triple("BD", 24.0, 90.0), Triple("PH", 12.5, 122.0), Triple("JP", 36.5, 138.0), Triple("AU", -25.0, 134.0), Triple("RU", 60.0, 95.0),
        Triple("UZ", 41.5, 64.0), Triple("LY", 27.0, 17.0), Triple("DZ", 28.0, 3.0), Triple("FR", 46.5, 2.5), Triple("GB", 53.0, -1.5),
        Triple("DE", 51.0, 10.0), Triple("SO", 6.0, 46.0), Triple("KE", 0.5, 38.0), Triple("LK", 7.8, 80.7), Triple("NG", 9.0, 8.0),
    )

    /**
     * Keeps names from overlapping each other, the Kaaba mark or the globe's edge.
     * Boxes are (left, baseline, width, height) in the same units as the view.
     */
    class Labels(private val v: View, private val size: Double) {
        private val taken = mutableListOf<DoubleArray>()

        fun reserve(x: Double, y: Double, w: Double, h: Double) { taken.add(doubleArrayOf(x, y, w, h)) }

        fun fits(x: Double, y: Double, w: Double, h: Double): Boolean {
            if (x < 4 || x + w > size - 4 || y - h < 4 || y > size - 4) return false
            for ((px, py) in listOf(x to y, x + w to y, x to y - h, x + w to y - h)) {
                if (hypot(px - v.cx, py - v.cy) > v.r - 6) return false
            }
            val pad = 4.0
            for (t in taken) {
                if (x - pad < t[0] + t[2] && x + w + pad > t[0] && y - h - pad < t[1] && y + pad > t[1] - t[3]) return false
            }
            taken.add(doubleArrayOf(x, y, w, h))
            return true
        }
    }
}
