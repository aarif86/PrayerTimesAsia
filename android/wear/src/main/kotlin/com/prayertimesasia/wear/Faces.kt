package com.prayertimesasia.wear

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import java.time.Instant

// The drawings behind the watch's main page and its Tile, the same in both, and the same as the phone's
// widgets (app/.../widget/WidgetFace.kt) and the Apple Watch: the day ring, the thin gold ring, the sun's
// curve and the six bands. Always on black (Google Play Wear rule), no prayer icons. Sizes are for a
// 227dp watch and scale with the screen.

/** The prayer's calm colour, the same values as `Prayer.calm` on the phone's widgets. */
fun calm(prayer: String): Color = when (prayer) {
    "fajr" -> Color(0xFF809BE0)
    "sunrise" -> Color(0xFFECC778)
    "dhuhr" -> Color(0xFFDBA960)
    "asr" -> Color(0xFFCD8F66)
    "maghrib" -> Color(0xFFCF6B66)
    else -> Color(0xFF7568CC)
}

/** Colour Bands' colours, the same values as `Prayer.calmBand` on the phone's widgets. */
fun calmBand(prayer: String): Color = when (prayer) {
    "fajr" -> Color(0xFF336B5E)
    "sunrise" -> Color(0xFF7F8F47)
    "dhuhr" -> Color(0xFFA18431)
    "asr" -> Color(0xFFBD7237)
    "maghrib" -> Color(0xFFC9674F)
    else -> Color(0xFFC04F59)
}

object Faces {
    /** The drawing's own size; everything below is in these units. */
    const val BASE = 227f

    /** One line of words on a face: where its middle is, how big, how wide it may be, and its colour. */
    class Line(val text: String, val y: Float, val size: Float, val width: Float, val bold: Boolean, val color: Color)

    /** The words of the main page and the Tile: the prayer with its count, each fact once. */
    fun lines(style: String, lead: Lead, look: Look): List<Line> = when (style) {
        "sunpath" -> listOf(
            Line(lead.name, 55f, 31f, 148f, true, look.fg),
            Line(lead.line, 84f, 17f, 172f, true, look.accent),
        )
        "bands" -> listOf(
            Line(lead.name, 77f, 29f, 164f, true, look.fg),
            Line(lead.count, 116f, 42f, 184f, true, look.fg),
            Line(lead.word, 149f, 15f, 160f, false, look.fg2),
        )
        "simple" -> listOf(
            Line(lead.name, 68f, 35f, 160f, true, look.fg),
            Line(lead.count, 116f, 48f, 192f, true, look.accent),
            Line(lead.word, 158f, 19f, 160f, true, look.fg2),
        )
        "gold" -> listOf(
            Line(lead.name, 78f, 23f, 136f, true, look.accent),
            Line(lead.count, 114f, 36f, 156f, false, look.fg),
            Line(lead.word, 145f, 15f, 130f, false, look.fg2),
        )
        else -> listOf(
            Line(lead.name, 79f, 22f, 120f, true, look.fg),
            Line(lead.count, 114f, 35f, 144f, true, look.fg),
            Line(lead.word, 145f, 15f, 120f, false, look.fg2),
        )
    }.filter { it.text.isNotEmpty() }

    /** [line]'s size, made smaller when its words would not fit. [textScale] is the watch's own text size setting. */
    fun fit(line: Line, textScale: Float = 1f): Float {
        val paint = Paint().apply { typeface = if (line.bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT; textSize = 100f }
        val wide = paint.measureText(line.text) / 100f
        // Large text grows the small words most; the count is already big and has no room to grow.
        val asked = line.size * (if (line.size < 20f) textScale.coerceIn(1f, 1.2f) else 1f)
        return if (wide <= 0f) asked else minOf(asked, line.width / wide)
    }

    fun bitmap(px: Int, s: WatchSnapshot, lead: Lead, look: Look, nowSec: Long, mirror: Boolean): Bitmap =
        Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888).also { draw(Canvas(it), px.toFloat(), s, lead, look, nowSec, mirror) }

    /** Draws the look's own signature. Each needs all six times; without them the words stand alone. */
    fun draw(c: Canvas, px: Float, s: WatchSnapshot, lead: Lead, look: Look, nowSec: Long, mirror: Boolean) {
        val day = Lead.today(s, nowSec)
        c.save()
        c.scale(px / BASE, px / BASE)
        when (s.style) {
            "sunpath" -> if (day.size == 6) sun(c, day, s, look, nowSec, mirror)
            "bands" -> bands(c, lead, mirror)
            "simple" -> Unit
            else -> if (day.size == 6) ring(c, day, s, look, nowSec, gold = s.style == "gold")
        }
        c.restore()
    }

    private fun midnight(day: List<WatchSnapshot.Entry>, s: WatchSnapshot): Long =
        Instant.ofEpochSecond(day.first().t).atZone(s.zoneId).toLocalDate().atStartOfDay(s.zoneId).toEpochSecond()

    /** The day as a ring with noon at the top: each prayer's period in its calm colour with a soft glow, or one thin gold line, and a dot for now. */
    private fun ring(c: Canvas, day: List<WatchSnapshot.Entry>, s: WatchSnapshot, look: Look, nowSec: Long, gold: Boolean) {
        val mid = BASE / 2
        val zero = midnight(day, s)
        fun angle(t: Long) = (t - zero) / 86_400f * 360f + 90f
        val stroke = if (gold) 2.4f else 16.5f
        val r = if (gold) 98f else 93f
        val oval = RectF(mid - r, mid - r, mid + r, mid + r)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = stroke }
        if (gold) {
            p.color = look.accent.copy(alpha = .55f).toArgb()
            c.drawCircle(mid, mid, r, p)
        } else {
            // The glow first, then the colours over it, so no arc is dulled by its neighbour's glow.
            for (pass in 0..1) {
                if (pass == 0) p.setShadowLayer(7f, 0f, 0f, 0x8CFFBE78.toInt()) else p.clearShadowLayer()
                day.forEachIndexed { i, e ->
                    val from = angle(e.t) + 1
                    val to = (if (i + 1 < day.size) angle(day[i + 1].t) else angle(day[0].t) + 360f) - 1
                    p.color = calm(e.p).toArgb()
                    if (to > from) c.drawArc(oval, from, to - from, false, p)
                }
            }
        }
        val a = Math.toRadians(angle(nowSec).toDouble())
        val x = mid + (Math.cos(a) * r).toFloat()
        val y = mid + (Math.sin(a) * r).toFloat()
        val dot = Paint(Paint.ANTI_ALIAS_FLAG)
        dot.color = (if (gold) look.accent else Color.White).toArgb()
        val k = if (gold) 7f else 9.5f
        c.drawCircle(x, y, k, dot)
        if (!gold) {
            dot.style = Paint.Style.STROKE; dot.strokeWidth = 2f; dot.color = 0xFF3B4470.toInt()
            c.drawCircle(x, y, k, dot)
        }
    }

    /** Colour Bands: the open prayer's band over the words, and the six bands below with that one wider. */
    private fun bands(c: Canvas, lead: Lead, mirror: Boolean) {
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = calmBand(lead.prayer).toArgb()
        c.drawRoundRect(RectF(63.5f, 38f, 163.5f, 50f), 6f, 6f, p)
        val order = if (mirror) ORDER.reversed() else ORDER
        val small = 16f; val big = 40f; val gap = 4f
        var x = (BASE - (small * 5 + big + gap * 5)) / 2
        for (b in order) {
            val on = b == lead.prayer
            val w = if (on) big else small
            val h = if (on) 12f else 8f
            p.color = calmBand(b).toArgb()
            c.drawRoundRect(RectF(x, 180f - h / 2, x + w, 180f + h / 2), h / 2, h / 2, p)
            x += w + gap
        }
    }

    /**
     * Sun Path: the sun's height through the whole day, midnight to midnight, as one smooth curve that
     * crosses the horizon at Syuruk and Maghrib, with a dot at each time and the sun where it is now.
     * The Apple Watch draws the same curve.
     */
    private fun sun(c: Canvas, day: List<WatchSnapshot.Entry>, s: WatchSnapshot, look: Look, nowSec: Long, mirror: Boolean) {
        val left = 34f; val wide = BASE - left * 2
        val top = 111f; val amp = 38f
        val zero = midnight(day, s).toDouble()
        val rise = day[1].t.toDouble(); val set = day[4].t.toDouble()
        val noon = (rise + set) / 2
        fun height(t: Double) = Math.cos((t - noon) / 86_400 * 2 * Math.PI)
        val level = height(rise)
        fun x(t: Double) = (left + ((t - zero) / 86_400).coerceIn(0.0, 1.0).toFloat() * wide).let { if (mirror) BASE - it else it }
        // The curve keeps its box, noon at the top. The horizon moves instead: lower on a long summer day.
        fun y(t: Double) = top + ((1 - height(t)) * amp).toFloat()
        val horizon = top + ((1 - level) * amp).toFloat()
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeWidth = 1.2f }
        p.color = look.fg2.copy(alpha = .4f).toArgb()
        c.drawLine(left, horizon, BASE - left, horizon, p)
        val path = Path()
        for (i in 0..96) (zero + i * 900.0).let { if (i == 0) path.moveTo(x(it), y(it)) else path.lineTo(x(it), y(it)) }
        p.strokeWidth = 3f; p.color = look.accent.toArgb()
        c.drawPath(path, p)
        val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        p.strokeWidth = 1.3f; p.color = look.fg.toArgb()
        for (e in day) {
            val t = e.t.toDouble()
            fill.color = calm(e.p).toArgb()
            c.drawCircle(x(t), y(t), 4.2f, fill)
            c.drawCircle(x(t), y(t), 4.2f, p)
        }
        // The two crossings' times, clear of the curve: just inside and under the horizon, or on a short
        // winter day, with no room for both there, just outside and above it.
        fill.color = look.fg2.toArgb(); fill.textSize = 13f; fill.typeface = Typeface.DEFAULT; fill.textAlign = Paint.Align.CENTER
        val short = Math.abs(x(set) - x(rise)) < 78f
        val inside = (if (mirror) -18f else 18f) * (if (short) -1.1f else 1f)
        val base = horizon + if (short) -7f else 17f
        val now = nowSec.toDouble()
        for ((e, at) in listOf(day[1] to x(rise) + inside, day[4] to x(set) - inside)) {
            // Not under the sun itself, just after Maghrib and just before Syuruk.
            if (Math.hypot((x(now) - at).toDouble(), (y(now) - (base - 5f)).toDouble()) > 28) c.drawText(clock(e.time), at, base, fill)
        }
        fill.color = look.accent.copy(alpha = .28f).toArgb()
        c.drawCircle(x(now), y(now), 12f, fill)
        fill.color = look.accent.toArgb()
        c.drawCircle(x(now), y(now), 7f, fill)
    }

    /** "7:06" from "7:06 AM". */
    fun clock(time: String): String = Regex("\\d{1,2}[:.]\\d{2}").find(time)?.value ?: time

    private val ORDER = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")
}
