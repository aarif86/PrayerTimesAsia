package com.prayertimesasia.app.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.os.SystemClock
import android.text.BidiFormatter
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.AndroidRemoteViews
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.ContentScale
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.prayertimesasia.app.MainActivity
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.word
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.Resolver
import com.prayertimesasia.core.TodayStyle
import com.prayertimesasia.core.secondsSince
import java.time.Instant
import java.time.format.DateTimeFormatter

// The main widgets (Next prayer in three sizes, Day strip, Today's timetable) in the five looks. The same
// drawing and the same rules as the iPhone's WidgetFace.swift: place and dates at the top left, the prayer
// always with its countdown, each fact once, no prayer icons. Laid out on a 338 by 158 drawing (354 high
// for Large) and scaled to the widget.

internal enum class WidgetSize { SMALL, MEDIUM, STRIP, LARGE,
    /** Today's timetable made narrow: the prayer, then the six times. */
    NARROW }

/**
 * What a widget says: the open prayer and the time left, or from Syuruk the coming one. In Ramadan it
 * counts to Berbuka by day and Imsak at night. The list lights the same prayer the countdown is about.
 */
internal class WidgetNow private constructor(
    val prayer: Prayer, val name: String, val until: Instant,
    /** True when the countdown runs to this prayer ("to go"), false when it is open ("left"). */
    val isNext: Boolean,
    private val base: Int,
) {
    /** Dimmed on the list: over, and not the one the countdown is about. */
    fun isPast(p: Prayer, m: WidgetModel) = p != prayer && Prayer.all.indexOf(p) < base && m.day.time(p) <= m.now

    companion object {
        fun of(m: WidgetModel): WidgetNow? {
            val next = m.next ?: return null
            val lead = m.lead ?: return null
            val base = Prayer.all.indexOf(lead.prayer)
            m.fast?.let {
                return WidgetNow(if (it.kind == Resolver.FastingKind.IMSAK) Prayer.FAJR else Prayer.MAGHRIB, it.label, it.at, true, base)
            }
            // Waiting for the second Jumaat: Zohor is open, but the countdown runs to Jumaat, so it is "to go".
            val toCome = lead.isNext || next.first == lead.prayer
            val name = if (toCome) m.nextName ?: m.names.getValue(lead.prayer) else m.names.getValue(lead.prayer)
            return WidgetNow(lead.prayer, name, next.second, toCome, base)
        }
    }
}

// MARK: Calm colours, the same on the iPhone

/** The prayer's colour on the widgets: the same hues, softer, with no bright orange. */
internal val Prayer.calm: Color get() = when (this) {
    Prayer.FAJR -> Color(0xFF809BE0)
    Prayer.SUNRISE -> Color(0xFFECC778)
    Prayer.DHUHR -> Color(0xFFDBA960)
    Prayer.ASR -> Color(0xFFCD8F66)
    Prayer.MAGHRIB -> Color(0xFFCF6B66)
    Prayer.ISHA -> Color(0xFF7568CC)
}

internal val Prayer.calmBand: Color get() = when (this) {
    Prayer.FAJR -> Color(0xFF336B5E)
    Prayer.SUNRISE -> Color(0xFF7F8F47)
    Prayer.DHUHR -> Color(0xFFA18431)
    Prayer.ASR -> Color(0xFFBD7237)
    Prayer.MAGHRIB -> Color(0xFFC9674F)
    Prayer.ISHA -> Color(0xFFC04F59)
}

/** `bar` is the thin gold line of Calm Gold. */
internal fun calmPal(style: TodayStyle, dark: Boolean): WPal {
    fun c(light: Long, night: Long) = Color(if (dark) night else light)
    return when (style) {
        TodayStyle.BANDS -> c(0xFF1D1D20, 0xFFF4F2EE).let { WPal(it, c(0xFF55555C, 0xFFC7C7CC), Color.Transparent, Color.Transparent, it, Color.Transparent, it) }
        TodayStyle.GOLD -> c(0xFF151A45, 0xFFEEF0FA).let { ink ->
            val gold = c(0xFF8A6A14, 0xFFD4B25A)
            WPal(ink, c(0xFF5B6188, 0xFFA9B2D6), Color.Transparent, Color.Transparent, gold, gold.copy(alpha = 0.3f), ink)
        }
        else -> WPal(
            fg = c(0xFF151A45, 0xFFFFFFFF), fg2 = if (dark) Color.White.copy(alpha = 0.86f) else Color(0xFF454B78),
            card = Color.White.copy(alpha = if (dark) 0.12f else 0.62f),
            cur = if (dark) Color.White.copy(alpha = 0.2f) else Color(0xFF151A45).copy(alpha = 0.11f),
            acc = c(0xFF96603A, 0xFFF7CFA8), bar = Color.Transparent, hero = c(0xFF4B3CBF, 0xFFCDC6FF),
        )
    }
}

// MARK: The widget

/** Everything the pieces need, passed as one. */
internal class Face(val context: Context, val m: WidgetModel, val now: WidgetNow, val show: WidgetShow, val k: Float) {
    val look = m.style
    val pal = calmPal(m.style, m.dark)
    val ring = look != TodayStyle.BANDS && look != TodayStyle.SIMPLE && look != TodayStyle.SUN_PATH
    private val density = context.resources.displayMetrics.density
    private val fontScale = context.resources.configuration.fontScale.coerceAtLeast(0.5f)

    /** Arabic and Urdu read from the right, so the times run that way and the sun must too. */
    val rightToLeft = context.resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL

    fun d(x: Number) = (x.toFloat() * k).dp
    fun px(x: Number) = (x.toFloat() * k * density).toInt().coerceIn(1, 1400)
    fun name(p: Prayer) = m.names.getValue(p)
    fun time(p: Prayer) = m.times.getValue(p).first
    fun ink(c: Color, p: Prayer) = if (now.isPast(p, m)) c.copy(alpha = c.alpha * 0.68f) else c
    /** ("", " left") or ("", " to go"). */
    val words: Pair<String, String> by lazy {
        val line = context.word(if (now.isNext) R.string.widget_timeToGo else R.string.widget_timeLeft, "time" to "\u0001")
        line.substringBefore('\u0001') to line.substringAfter('\u0001', "")
    }

    /**
     * Words at a size on the drawing. A widget cannot shrink its own words, so a long name is measured
     * and made smaller to fit [max] (also on the drawing). The size follows the widget, not the phone's
     * text setting, which would push the times out of the widget.
     */
    fun style(text: String, size: Number, weight: FontWeight, color: Color, max: Number? = null): TextStyle {
        val paint = Paint().apply { textSize = 100f; typeface = Typeface.create(if (weight == FontWeight.Normal) "sans-serif" else "sans-serif-medium", if (weight == FontWeight.Bold) Typeface.BOLD else Typeface.NORMAL) }
        val wide = paint.measureText(text) / 100f * size.toFloat()
        val fit = if (max == null || wide <= max.toFloat()) 1f else (max.toFloat() / wide).coerceAtLeast(0.6f)
        return TextStyle(color = ColorProvider(color), fontSize = (size.toFloat() * k * fit / fontScale).sp, fontWeight = weight)
    }
}

@Composable
private fun Face.T(text: String, size: Number, weight: FontWeight, color: Color, max: Number? = null, lines: Int = 1) =
    Text(text, style = style(text, size, weight, color, if (lines > 1) max!!.toFloat() * 1.7f else max), maxLines = lines)

/** The live countdown (the phone ticks it by itself), at a size on the drawing. In a ring it is centred in [wide]. */
@Composable
private fun Face.Count(size: Number, color: Color, wide: Number? = null) {
    val rv = RemoteViews(context.packageName, if (wide != null) R.layout.widget_countdown_ring else R.layout.widget_countdown_face)
    val left = (now.until.toEpochMilli() - (widgetTestState?.fixedNow ?: Instant.now()).toEpochMilli()).coerceAtLeast(0)
    rv.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + left, null, true)
    rv.setChronometerCountDown(R.id.countdown, true)
    rv.setTextColor(R.id.countdown, color.toArgb())
    rv.setTextViewTextSize(R.id.countdown, TypedValue.COMPLEX_UNIT_DIP, size.toFloat() * k)
    // Its own height and width, because it does not push its row or column wider by itself.
    if (wide != null) Box(GlanceModifier.width(d(wide)).height(d(size.toFloat() * 1.2f)), contentAlignment = Alignment.Center) { AndroidRemoteViews(rv) }
    else Box(GlanceModifier.height(d(size.toFloat() * 1.36f)), contentAlignment = Alignment.CenterStart) { AndroidRemoteViews(rv) }
}

/** "1:34:12 left", the number bigger than its words when asked. */
@Composable
private fun Face.CountLine(size: Number, color: Color, small: Number = size, weight: FontWeight = FontWeight.Medium) {
    Row(verticalAlignment = if (small == size) Alignment.CenterVertically else Alignment.Bottom) {
        // Both on one line of writing, whatever their sizes.
        val lift = GlanceModifier.padding(bottom = d((size.toFloat() - small.toFloat()) * 0.25f))
        if (words.first.isNotEmpty()) Box(lift) { T(words.first, small, weight, color) }
        Count(size, color)
        if (words.second.isNotEmpty()) Box(lift) { T(words.second, small, weight, color) }
    }
}

/** A main widget at one of its sizes. Tapping it opens the app. */
@Composable
internal fun WidgetFace(context: Context, m: WidgetModel, size: WidgetSize, box: DpSize, show: WidgetShow) {
    val now = WidgetNow.of(m) ?: return Empty()
    val w = box.width.value
    val h = box.height.value
    val f = Face(context, m, now, show, when (size) {
        WidgetSize.SMALL -> minOf(w, h) / 158f
        WidgetSize.MEDIUM, WidgetSize.STRIP -> minOf(w / 338f, h / 158f)
        WidgetSize.LARGE -> minOf(w / 338f, h / 354f)
        WidgetSize.NARROW -> minOf(w / 190f, h / 190f)
    })
    val base = GlanceModifier.fillMaxSize().appWidgetBackground().cornerRadius(24.dp).clickable(actionStartActivity<MainActivity>())
    val bands = m.style == TodayStyle.BANDS
    // Colour Bands' Small is the colour of its prayer.
    val back = if (bands && size == WidgetSize.SMALL) base.background(now.prayer.calmBand)
    else base.background(ImageProvider(skyBitmap(m)), ContentScale.FillBounds)
    when (size) {
        WidgetSize.SMALL -> Box(back) { f.SmallFace(fill = true) }
        WidgetSize.MEDIUM -> Row(back) {
            Box(GlanceModifier.width(f.d(158)).fillMaxHeight()) { f.SmallFace(fill = false) }
            Box(GlanceModifier.defaultWeight().fillMaxHeight().padding(top = f.d(if (bands) 0 else 8), bottom = f.d(if (bands) 0 else 8), end = f.d(if (bands) 0 else 8))) {
                f.Rows(h / f.k - (if (bands) 0 else 16), w / f.k - 158 - (if (bands) 0 else 8), big = false)
            }
        }
        WidgetSize.STRIP -> Column(back) {
            Box(GlanceModifier.fillMaxWidth().height(f.d(f.top(false)))) { f.Top() }
            Box(GlanceModifier.fillMaxWidth().defaultWeight(), contentAlignment = Alignment.BottomCenter) { f.Cells(w / f.k) }
        }
        WidgetSize.NARROW -> Column(back) {
            Row(GlanceModifier.fillMaxWidth().height(f.d(38)).padding(start = f.d(14), end = f.d(14), top = f.d(4)), verticalAlignment = Alignment.CenterVertically) {
                Box(GlanceModifier.defaultWeight()) { f.T(now.name, 17, FontWeight.Bold, if (m.style == TodayStyle.SIMPLE) f.pal.hero else f.pal.fg, 78) }
                f.CountLine(12, f.pal.fg2)
            }
            Box(GlanceModifier.fillMaxWidth().defaultWeight().padding(start = f.d(if (bands) 0 else 8), end = f.d(if (bands) 0 else 8), bottom = f.d(if (bands) 0 else 8))) {
                f.Rows(h / f.k - 38 - (if (bands) 0 else 8), w / f.k - (if (bands) 0 else 16), big = false)
            }
        }
        WidgetSize.LARGE -> Column(back) {
            val side = if (bands) 0 else if (m.style == TodayStyle.GOLD) 16 else 10
            Box(GlanceModifier.fillMaxWidth().height(f.d(f.top(true)))) { f.Top() }
            Box(GlanceModifier.fillMaxWidth().defaultWeight().padding(start = f.d(side), end = f.d(side), bottom = f.d(if (bands) 0 else 10))) {
                f.Rows(h / f.k - f.top(true) - (if (bands) 0 else 10), w / f.k - side * 2, big = true)
            }
        }
    }
}

private fun Face.top(large: Boolean) = when (look) {
    TodayStyle.BANDS -> 64
    TodayStyle.SIMPLE -> if (large) 98 else 88
    TodayStyle.SUN_PATH -> if (large) 126 else 112
    else -> if (large) 126 else 111
}

// MARK: Pieces

/** The place, and the two dates under it. */
@Composable
private fun Face.Where(dates: Boolean, max: Int, lines: Int = 1) {
    Column(GlanceModifier.padding(start = d(16), top = d(9)).width(d(max + 16))) {
        if (show.place) T(m.placeName, 14, FontWeight.Medium, pal.fg, max, lines)
        if (dates) {
            val locale = context.resources.configuration.locales[0]
            val day = DateTimeFormatter.ofPattern("d MMM yyyy", locale).format(m.day.date)
            // Clear of the sun's curve.
            val room = if (look == TodayStyle.SUN_PATH) 104 else max
            T(day, 11, FontWeight.Medium, pal.fg2, room)
            // English month names keep their order on an Arabic or Urdu phone.
            T(if (rightToLeft) BidiFormatter.getInstance().unicodeWrap(m.hijri) else m.hijri, 11, FontWeight.Medium, pal.fg2, room)
        }
    }
}

/** The ring with the prayer, the countdown and its word inside. Never empty. */
@Composable
private fun Face.Ring(z: Int) {
    val gold = look == TodayStyle.GOLD
    val sizes = if (z > 120) Triple(18, 23, 12) else if (z > 105) Triple(16, 19, 11) else Triple(15, 17, 11)
    Box(GlanceModifier.size(d(z + 2 * RING_GLOW)), contentAlignment = Alignment.Center) {
        Image(ImageProvider(calmRingBitmap(m, pal, px(z), px(RING_GLOW))), null, GlanceModifier.fillMaxSize())
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            T(now.name, sizes.first, FontWeight.Bold, if (gold) pal.acc else pal.fg, z * 0.72f)
            Count(sizes.second, pal.fg, wide = z * 0.8f)
            T((words.first + words.second).trim(), sizes.third, FontWeight.Medium, pal.fg2, z * 0.66f)
        }
    }
}

/** Sun Path's countdown pill. */
@Composable
private fun Face.Pill() {
    Row(GlanceModifier.cornerRadius(d(12)).background(pal.cur).padding(horizontal = d(10), vertical = d(1))) { CountLine(13, pal.fg) }
}

/** The Small widget, and the left half of Medium. */
@Composable
private fun Face.SmallFace(fill: Boolean) {
    val ink = if (look == TodayStyle.BANDS && fill) Color.White else pal.fg
    when (look) {
        TodayStyle.SUN_PATH -> {
            Box(GlanceModifier.fillMaxSize().padding(bottom = d(4)), contentAlignment = Alignment.BottomCenter) {
                Image(ImageProvider(sunStripBitmap(m, pal, px(158), px(52), small = true, unit = px(100) / 100f, mirror = rightToLeft)), null, GlanceModifier.fillMaxWidth().height(d(52 + SunCurve.HEAD)), ContentScale.FillBounds)
            }
            Column(GlanceModifier.padding(start = d(16), top = d(29))) {
                T(now.name, 27, FontWeight.Bold, ink, 134)
                Pill()
            }
        }
        TodayStyle.SIMPLE -> Column(GlanceModifier.padding(start = d(16), top = d(34))) {
            T(now.name, 33, FontWeight.Bold, pal.hero, 134)
            CountLine(25, ink, small = 14)
        }
        TodayStyle.BANDS -> {
            Column(GlanceModifier.fillMaxSize()) {
                Spacer(GlanceModifier.defaultWeight())
                Column(GlanceModifier.padding(start = d(16), bottom = d(11))) {
                    T(now.name, 27, FontWeight.Bold, ink, 134)
                    CountLine(15, ink)
                }
                // Medium shows the six bands beside this, so only Small has the strip.
                Row(GlanceModifier.fillMaxWidth().height(d(8))) {
                    if (fill) Prayer.all.forEach { Box(GlanceModifier.defaultWeight().fillMaxHeight().background(it.calmBand)) {} }
                }
            }
        }
        else -> Box(GlanceModifier.fillMaxSize().padding(bottom = d(10 - RING_GLOW)), contentAlignment = Alignment.BottomCenter) {
            // The place switched off gives the ring the whole widget.
            Ring(if (show.place) 114 else 138)
        }
    }
    if (show.place) Box(GlanceModifier.fillMaxSize()) {
        Column(GlanceModifier.padding(start = d(16), top = d(9))) { T(m.placeName, 14, FontWeight.Medium, ink, 128) }
    }
}

/** The top of Day strip and Large: place and dates on the left, the prayer on the right. With the dates off, a ring moves to the middle. */
@Composable
private fun Face.Top() {
    val middle = ring && !show.dates
    if (look == TodayStyle.SUN_PATH) Box(GlanceModifier.fillMaxSize().padding(top = d(52 - SunCurve.HEAD))) {
        Image(ImageProvider(sunStripBitmap(m, pal, px(338), px(60), small = false, unit = px(100) / 100f, mirror = rightToLeft)), null, GlanceModifier.fillMaxWidth().height(d(60 + SunCurve.HEAD)), ContentScale.FillBounds)
    }
    Box(GlanceModifier.fillMaxSize(), contentAlignment = if (middle) Alignment.TopCenter else Alignment.TopEnd) {
        when (look) {
            TodayStyle.SUN_PATH -> Column(GlanceModifier.padding(top = d(6), end = d(16)), horizontalAlignment = Alignment.End) {
                T(now.name, 25, FontWeight.Bold, pal.fg, 160)
                Pill()
            }
            TodayStyle.SIMPLE -> Column(GlanceModifier.padding(end = d(16)), horizontalAlignment = Alignment.End) {
                T(now.name, 38, FontWeight.Bold, pal.hero, 166)
                CountLine(25, pal.fg, small = 15)
            }
            TodayStyle.BANDS -> Column(GlanceModifier.padding(top = d(6), end = d(16)), horizontalAlignment = Alignment.End) {
                T(now.name, 23, FontWeight.Bold, pal.fg, 160)
                CountLine(14, pal.fg2)
            }
            else -> Box(GlanceModifier.padding(end = d(if (middle) 0 else 14 - RING_GLOW))) { Ring(if (look == TodayStyle.GOLD) 98 else 102) }
        }
    }
    if (show.place || show.dates) Box(GlanceModifier.fillMaxSize()) {
        Where(show.dates, if (middle) 90 else if (ring) 180 else 126, if (show.dates) 1 else 2)
    }
}

/** Day strip's six times in a straight row. [w] is the widget's width on the drawing. */
@Composable
private fun Face.Cells(w: Float) {
    if (look == TodayStyle.BANDS) {
        // The prayer that counts is wider.
        val unit = w / (Prayer.all.size + 0.45f)
        Row(GlanceModifier.fillMaxSize()) {
            Prayer.all.forEach { p ->
                val on = p == now.prayer
                val wide = if (on) unit * 1.45f else unit
                Column(
                    (if (on) GlanceModifier.width(d(wide)) else GlanceModifier.defaultWeight()).fillMaxHeight().background(p.calmBand)
                        .padding(start = d(if (on) 9 else 5), bottom = d(8)),
                    verticalAlignment = Alignment.Bottom,
                ) {
                    T(name(p), if (on) 15 else 11.5, FontWeight.Bold, Color.White, wide - (if (on) 11 else 6))
                    T(time(p), if (on) 27 else 18, FontWeight.Medium, Color.White, wide - (if (on) 11 else 6))
                }
            }
        }
        return
    }
    val gold = look == TodayStyle.GOLD
    val simple = look == TodayStyle.SIMPLE
    val side = if (simple) 8 else if (gold) 12 else 7
    val card = if (simple) GlanceModifier.fillMaxWidth().cornerRadius(d(17)).background(pal.card).padding(d(4)) else GlanceModifier.fillMaxWidth()
    val cell = (w - side * 2 - (if (simple) 8 else 0)) / Prayer.all.size - 3
    Box(GlanceModifier.fillMaxWidth().padding(start = d(side), end = d(side), bottom = d(if (simple) 8 else 6))) {
        Row(card) {
            Prayer.all.forEach { p ->
                val on = p == now.prayer
                val accent = on && (gold || look == TodayStyle.SUN_PATH)
                val lit = GlanceModifier.defaultWeight().let { if (on && !accent) it.cornerRadius(d(if (simple) 13 else 9)).background(pal.cur) else it }
                Column(lit.padding(vertical = d(if (simple) 3 else if (gold) 0 else 2)), horizontalAlignment = Alignment.CenterHorizontally) {
                    if (gold) Box(GlanceModifier.fillMaxWidth().height(d(7)), contentAlignment = Alignment.Center) {
                        Box(GlanceModifier.fillMaxWidth().height(1.dp).background(pal.bar)) {}
                        if (on) Dot(6)
                    } else if (ring) Box(GlanceModifier.width(d(22)).height(d(3)).cornerRadius(d(1.5)).background(ink(p.calm, p))) {}
                    T(time(p), if (simple) 17 else if (ring && !gold) 13 else 14, FontWeight.Medium, if (accent) pal.acc else ink(pal.fg, p), cell)
                    T(name(p), if (simple) 12 else if (ring && !gold) 10.5 else 11, FontWeight.Medium, if (accent) pal.acc else if (on) pal.fg else ink(pal.fg2, p), cell)
                }
            }
        }
    }
}

@Composable
private fun Face.Dot(size: Int) = Image(ImageProvider(dotBitmap(pal.acc, px(size))), null, GlanceModifier.size(d(size)))

/** The six times going down: the right of Medium, and the lower part of Large. [h] and [w] are on the drawing. */
@Composable
private fun Face.Rows(h: Float, w: Float, big: Boolean) {
    val bands = look == TodayStyle.BANDS
    val gold = look == TodayStyle.GOLD
    val simple = look == TodayStyle.SIMPLE
    val unit = h / (Prayer.all.size + 0.5f)
    val list: @Composable () -> Unit = {
        Column(GlanceModifier.fillMaxSize().let { if (bands || gold) it else it.cornerRadius(d(16)).background(pal.card) }) {
            Prayer.all.forEach { p ->
                val on = p == now.prayer
                val n: Number = if (bands) (if (big) (if (on) 25 else 20) else if (on) 16 else 13) else if (simple) (if (big) 20 else 14) else if (big) 17 else 13
                val t: Number = if (bands) (if (big) (if (on) 33 else 23) else if (on) 20 else 15) else if (simple) (if (big) 22 else 15.5) else if (big) 18 else 14
                val ink = if (bands) Color.White else if (gold && on) pal.acc else ink(pal.fg, p)
                val start = if (gold && !big) 0 else if (bands && big) 16 else 10
                val end = if (big) 16 else 12
                // In Colour Bands the prayer that counts is taller.
                val tall = if (bands && on) GlanceModifier.height(d(unit * 1.5f)) else GlanceModifier.defaultWeight()
                Row(
                    tall.fillMaxWidth().background(if (bands) p.calmBand else if (on && !gold) pal.cur else Color.Transparent).padding(start = d(start), end = d(end)),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (gold) {
                        // On Medium the dot sits on the thin line itself.
                        Box(GlanceModifier.width(d(if (big) 14 else 17))) { if (on) Dot(6) }
                    } else if (!bands && !simple) {
                        Box(GlanceModifier.width(d(3)).height(d(if (big) 19 else 14)).cornerRadius(d(1.5)).background(ink(p.calm, p))) {}
                        Spacer(GlanceModifier.width(d(8)))
                    }
                    Box(GlanceModifier.defaultWeight()) {
                        T(name(p), n, if (bands || on) FontWeight.Bold else FontWeight.Medium, ink, w - start - end - (if (bands || simple) 0 else 16) - t.toFloat() * 2.9f)
                    }
                    T(time(p), t, FontWeight.Medium, ink)
                }
            }
        }
    }
    when {
        !gold -> list()
        big -> Column(GlanceModifier.fillMaxSize()) {
            Box(GlanceModifier.fillMaxWidth().height(1.dp).background(pal.bar)) {}
            list()
        }
        else -> Box(GlanceModifier.fillMaxSize()) {
            Box(GlanceModifier.fillMaxHeight().padding(start = d(2.5))) { Box(GlanceModifier.width(1.dp).fillMaxHeight().background(pal.bar)) {} }
            list()
        }
    }
}

// MARK: Drawings

/** Room around the ring for its soft glow. */
private const val RING_GLOW = 7

internal fun dotBitmap(color: Color, px: Int): Bitmap = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888).also {
    Canvas(it).drawCircle(px / 2f, px / 2f, px / 2f, Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color.toArgb() })
}

/** The day as a ring with noon at the top: each prayer's period in its calm colour with a soft glow (Centre Dial), or one thin gold line (Calm Gold), and a dot for now. */
internal fun calmRingBitmap(m: WidgetModel, pal: WPal, z: Int, glow: Int): Bitmap {
    val side = z + glow * 2
    val bmp = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val gold = m.style == TodayStyle.GOLD
    val one = z / 102f
    val midnight = m.day.date.atStartOfDay(m.zone).toInstant()
    fun angle(t: Instant) = (t.secondsSince(midnight) / 86_400 * 360 + 90).toFloat()
    val stroke = if (gold) 1.6f * one else z * 0.088f
    val r = z / 2f - (if (gold) 5f * one else stroke / 2 + one)
    val mid = side / 2f
    val oval = RectF(mid - r, mid - r, mid + r, mid + r)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = stroke }
    if (gold) {
        paint.color = pal.acc.copy(alpha = 0.5f).toArgb()
        c.drawCircle(mid, mid, r, paint)
    } else {
        // The glow first, then the colours over it, so no arc is dulled by its neighbour's glow.
        for (pass in 0..1) {
            if (pass == 0) paint.setShadowLayer(5f * one, 0f, 0f, (if (m.dark) Color(0x8CFFBE78) else Color(0x61BE783C)).toArgb()) else paint.clearShadowLayer()
            Prayer.all.forEachIndexed { i, p ->
                val from = angle(m.day.time(p)) + 1
                val to = (if (i + 1 < Prayer.all.size) angle(m.day.time(Prayer.all[i + 1])) else angle(m.day.time(Prayer.FAJR)) + 360) - 1
                paint.color = p.calm.toArgb()
                c.drawArc(oval, from, to - from, false, paint)
            }
        }
    }
    val a = Math.toRadians(angle(m.now).toDouble())
    val x = mid + (Math.cos(a) * r).toFloat()
    val y = mid + (Math.sin(a) * r).toFloat()
    val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = (if (gold) pal.acc else Color.White).toArgb() }
    val k = if (gold) 4.5f * one else stroke * 0.56f
    c.drawCircle(x, y, k, dot)
    if (!gold) {
        dot.style = Paint.Style.STROKE; dot.strokeWidth = 1.3f * one; dot.color = 0xFF3B4470.toInt()
        c.drawCircle(x, y, k, dot)
    }
    return bmp
}

/** The shape of the Sun Path curve, on a 338 by 60 drawing. The same numbers as the iPhone's SunCurve. */
internal object SunCurve {
    const val WIDTH = 338f
    const val HEIGHT = 60f
    const val HORIZON = 33f
    /** Free room above the drawing: at noon the sun stands at the very top and must not be cut. */
    const val HEAD = 12
    val heights = listOf(44f, 33f, 3f, 17f, 33f, 44f)
    fun column(i: Int) = 7 + 54 * (i + 0.5f)

    /** A smooth line through the edge, the six dots and the other edge. */
    val points: List<Pair<Float, Float>> = run {
        val knots = listOf(0f to 47f) + heights.mapIndexed { i, y -> column(i) to y } + listOf(WIDTH to 47f)
        val out = mutableListOf(knots[0])
        for (i in 0 until knots.size - 1) {
            val a = knots[maxOf(0, i - 1)]; val b = knots[i]; val c = knots[i + 1]; val d = knots[minOf(knots.size - 1, i + 2)]
            val h1 = b.first + (c.first - a.first) / 6 to b.second + (c.second - a.second) / 6
            val h2 = c.first - (d.first - b.first) / 6 to c.second - (d.second - b.second) / 6
            for (step in 1..16) {
                val t = step / 16f; val u = 1 - t
                fun mix(p: Float, q: Float, r: Float, s: Float) = u * u * u * p + 3 * u * u * t * q + 3 * u * t * t * r + t * t * t * s
                out += mix(b.first, h1.first, h2.first, c.first) to mix(b.second, h1.second, h2.second, c.second)
            }
        }
        out
    }

    /** Where the sun is: between the last prayer's column and the next one's, by the time gone. */
    fun sun(m: WidgetModel): Pair<Float, Float> {
        val midnight = m.day.date.atStartOfDay(m.zone).toInstant()
        val stops = listOf(midnight) + Prayer.all.map { m.day.time(it) } + listOf(midnight.plusSeconds(86_400))
        val xs = listOf(0f) + Prayer.all.indices.map { column(it) } + listOf(WIDTH)
        val i = stops.indexOfLast { it <= m.now }.coerceIn(0, stops.size - 2)
        val part = (m.now.secondsSince(stops[i]) / maxOf(1.0, stops[i + 1].secondsSince(stops[i]))).coerceIn(0.0, 1.0).toFloat()
        val x = xs[i] + (xs[i + 1] - xs[i]) * part
        val j = points.indexOfFirst { it.first >= x }.let { if (it < 0) points.size - 1 else maxOf(1, it) }
        val a = points[j - 1]; val b = points[j]
        val f = if (b.first > a.first) (x - a.first) / (b.first - a.first) else 0f
        return x to a.second + (b.second - a.second) * f
    }
}

/** Sun Path's curve: each prayer's dot sits above its own column in the row of times, and the sun moves from one to the next. [unit] is one point of the drawing, in pixels. The picture is [h] plus the room above it. */
internal fun sunStripBitmap(m: WidgetModel, pal: WPal, w: Int, h: Int, small: Boolean, unit: Float, mirror: Boolean = false): Bitmap {
    val head = (SunCurve.HEAD * unit).toInt()
    val bmp = Bitmap.createBitmap(w, h + head, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    c.translate(0f, head.toFloat())
    if (mirror) c.scale(-1f, 1f, w / 2f, 0f)
    val sx = w / SunCurve.WIDTH; val sy = h / SunCurve.HEIGHT
    val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = unit; color = pal.fg2.copy(alpha = pal.fg2.alpha * 0.35f).toArgb() }
    c.drawLine(0f, SunCurve.HORIZON * sy, w.toFloat(), SunCurve.HORIZON * sy, line)
    val path = android.graphics.Path()
    SunCurve.points.forEachIndexed { i, (x, y) -> if (i == 0) path.moveTo(x * sx, y * sy) else path.lineTo(x * sx, y * sy) }
    line.strokeWidth = 2.2f * unit; line.color = pal.acc.toArgb()
    c.drawPath(path, line)
    val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    line.strokeWidth = (if (small) 1f else 1.2f) * unit; line.color = pal.fg.toArgb()
    Prayer.all.forEachIndexed { i, p ->
        val x = SunCurve.column(i) * sx; val y = SunCurve.heights[i] * sy
        val r = (if (small) 3f else 4f) * unit
        fill.color = p.calm.toArgb()
        c.drawCircle(x, y, r, fill)
        c.drawCircle(x, y, r, line)
    }
    val (ux, uy) = SunCurve.sun(m)
    val r = (if (small) 5.5f else 7f) * unit
    val x = ux * sx; val y = uy * sy
    fill.color = pal.acc.copy(alpha = 0.28f).toArgb()
    c.drawCircle(x, y, r * 1.85f, fill)
    fill.color = pal.acc.toArgb()
    // Little surprise: at night (before sunrise, from Maghrib) the marker is a crescent, not the sun.
    if (m.surprises && (m.now < m.day.time(Prayer.SUNRISE) || m.now >= m.day.time(Prayer.MAGHRIB))) {
        val moon = android.graphics.Path().apply { addCircle(x, y, r, android.graphics.Path.Direction.CW) }
        moon.op(android.graphics.Path().apply { addCircle(x + r * 0.45f, y - r * 0.2f, r * 0.85f, android.graphics.Path.Direction.CW) }, android.graphics.Path.Op.DIFFERENCE)
        c.drawPath(moon, fill)
    } else c.drawCircle(x, y, r, fill)
    return bmp
}
