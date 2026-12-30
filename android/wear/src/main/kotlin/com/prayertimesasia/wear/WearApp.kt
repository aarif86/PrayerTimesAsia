package com.prayertimesasia.wear

import android.content.Context
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import androidx.wear.compose.material.PositionIndicator
import androidx.wear.compose.material.PositionIndicatorState
import androidx.wear.compose.material.PositionIndicatorVisibility
import kotlinx.coroutines.delay

/**
 * The colours of the five looks. Wear OS asks for a black background on every screen and tile
 * (Google Play Wear quality rule), so each look keeps its own accent colour on black.
 */
class Look(
    val fg: Color,
    val fg2: Color,
    val accent: Color,
    val rowHighlight: Color,
    val bands: Boolean = false,
)

private fun c(hex: Long, a: Float = 1f) = Color(0xFF000000 or hex).copy(alpha = a)

fun lookOf(style: String): Look = when (style) {
    "sunpath" -> Look(c(0xF4F2EE), c(0xC9CDDC), c(0xF0B37A), c(0xF0B37A, .22f))
    "bands" -> Look(c(0xF4F2EE), c(0xC7C7CC), c(0xF2A65A), c(0xF2A65A, .22f), bands = true)
    "simple" -> Look(Color.White, c(0xD0D2E4), c(0xB3A8FF), c(0xB3A8FF, .24f))
    "gold" -> Look(c(0xEEF0FA), c(0xA9B2D6), c(0xD4B25A), c(0xD4B25A, .22f))
    else -> Look(Color.White, c(0xC9D6E2), c(0xF7BD8F), c(0x6FA8D6, .30f))
}

/** Every watch screen and the tile sit on black. Text on an accent-coloured chip is black too. */
val WatchBlack = Color.Black

/** Colour Bands paints the page in the prayer's own band colour, as on the phone. */
fun bandColour(prayer: String): Color = when (prayer) {
    "fajr" -> Color(0xFF226E5C)
    "sunrise" -> Color(0xFF82994A)
    "dhuhr" -> Color(0xFFB38C1C)
    "asr" -> Color(0xFFDB7824)
    "maghrib" -> Color(0xFFE06E54)
    else -> Color(0xFFDB4F5A)
}

@Composable
fun WearApp(context: Context) {
    var snapshot by remember { mutableStateOf(SnapshotStore.load(context)) }
    DisposableEffect(Unit) { onDispose(SnapshotStore.listen(context) { snapshot = it }) }
    // Minutes only: wake up at the start of each minute. Starts again each time the watch screen
    // comes back, so the count is right at once after the watch has been asleep.
    var nowSec by remember { mutableLongStateOf(System.currentTimeMillis() / 1000) }
    val lifecycleOwner = LocalLifecycleOwner.current
    LaunchedEffect(lifecycleOwner) {
        lifecycleOwner.lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            snapshot = SnapshotStore.load(context)
            while (true) {
                nowSec = System.currentTimeMillis() / 1000
                delay((60 - nowSec % 60) * 1000 + 50)
            }
        }
    }
    val s = snapshot
    val lead = s?.let { Lead.of(it, nowSec) }
    if (s == null || lead == null) {
        SetupPage(context)
        return
    }
    val look = lookOf(s.style)
    // The alerts page changes the phone's alerts, so it shows only with times from the phone.
    val pages = buildList {
        add("ring"); add("list")
        if (s.qibla >= 0) add("qibla")
        if (s.alerts.isNotEmpty() && !s.fromWatch) add("alerts")
        add("watchAlerts")
    }
    val pagerState = rememberPagerState { pages.size }
    Box(Modifier.fillMaxSize().background(WatchBlack)) {
        VerticalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
            when (pages.getOrNull(page)) {
                "ring" -> RingPage(s, lead, look, nowSec)
                "list" -> ListPage(s, lead, look, nowSec) { LocalTimes.forget(context) }
                "qibla" -> QiblaPage(s, look)
                "watchAlerts" -> WatchAlertsPage(look)
                else -> AlertsPage(s, look)
            }
        }
        // The scroll bar for the pages themselves: shows while you swipe from page to page.
        PositionIndicator(
            state = remember(pagerState) { PagerIndicatorState(pagerState) },
            indicatorHeight = 50.dp, indicatorWidth = 4.dp, paddingHorizontal = 5.dp,
        )
    }
}

/** Where you are among the pages, for the Wear OS scroll bar. */
internal class PagerIndicatorState(private val pager: PagerState) : PositionIndicatorState {
    override val positionFraction: Float
        get() = fraction(pager.currentPage, pager.currentPageOffsetFraction, pager.pageCount)

    override fun sizeFraction(scrollableContainerSizePx: Float): Float = 1f / pager.pageCount.coerceAtLeast(1)

    override fun visibility(scrollableContainerSizePx: Float): PositionIndicatorVisibility = when {
        pager.pageCount <= 1 -> PositionIndicatorVisibility.Hide
        pager.isScrollInProgress -> PositionIndicatorVisibility.Show
        // At rest a page shows only its own scroll bar, never two side by side.
        else -> PositionIndicatorVisibility.Hide
    }

    companion object {
        /** 0 on the first page, 1 on the last. Pure, so it is testable. */
        fun fraction(page: Int, offset: Float, count: Int): Float =
            if (count <= 1) 0f else ((page + offset) / (count - 1)).coerceIn(0f, 1f)
    }
}

@Composable
internal fun Text(
    text: String, color: Color, fontSize: androidx.compose.ui.unit.TextUnit, modifier: Modifier = Modifier,
    weight: FontWeight = FontWeight.Normal, textAlign: TextAlign? = null, maxLines: Int = 2,
) = androidx.compose.foundation.text.BasicText(
    text = text, modifier = modifier, maxLines = maxLines, overflow = TextOverflow.Ellipsis,
    style = androidx.compose.ui.text.TextStyle(color = color, fontSize = fontSize, fontWeight = weight, textAlign = textAlign ?: TextAlign.Unspecified),
)

@Composable
private fun RingPage(s: WatchSnapshot, lead: Lead, look: Look, nowSec: Long) {
    val spoken = "${lead.kicker}, ${lead.count}, ${lead.label}"
    Box(
        Modifier.fillMaxSize().background(WatchBlack).semantics(mergeDescendants = true) { contentDescription = spoken },
        contentAlignment = Alignment.Center,
    ) {
        when (s.style) {
            "sunpath" -> Column(
                Modifier.fillMaxWidth().padding(horizontal = 30.dp),
                verticalArrangement = Arrangement.spacedBy(3.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(9.dp).clip(CircleShape).background(prayerDot(lead.prayer)))
                    Text(lead.name, look.fg, 30.sp, Modifier.padding(start = 6.dp), FontWeight.Bold, maxLines = 1)
                }
                Text(lead.count + " " + lead.label, look.accent, 14.sp, weight = FontWeight.SemiBold, textAlign = TextAlign.Center, maxLines = 1)
                SunPath(Lead.today(s, nowSec), nowSec, look, Modifier.fillMaxWidth().height(70.dp))
            }
            "bands" -> {
                // The prayer's own band colour is a ring round the edge that fills as the time runs.
                val band = bandColour(lead.prayer)
                Canvas(Modifier.fillMaxSize().padding(8.dp)) {
                    val stroke = 10.dp.toPx()
                    val inset = stroke / 2
                    val size = Size(this.size.width - stroke, this.size.height - stroke)
                    drawArc(band.copy(alpha = .38f), 0f, 360f, false, Offset(inset, inset), size, style = Stroke(stroke))
                    drawArc(band, -90f, 360f * lead.progress, false, Offset(inset, inset), size, style = Stroke(stroke, cap = StrokeCap.Round))
                }
                LeftColumn(look) {
                    Text(lead.name, look.fg, 28.sp, weight = FontWeight.Bold, textAlign = TextAlign.Center)
                    Text(lead.count, look.fg, 34.sp, weight = FontWeight.Bold, textAlign = TextAlign.Center)
                    Text(lead.label, look.fg2, 13.sp, weight = FontWeight.Medium, textAlign = TextAlign.Center)
                }
            }
            "simple" -> LeftColumn(look) {
                Text(if (lead.inWindow) lead.name else s.labelNext, look.fg2, 16.sp, weight = FontWeight.SemiBold, textAlign = TextAlign.Center, maxLines = 1)
                Text(if (lead.inWindow) lead.count else lead.nextName, look.accent, if (LocalConfiguration.current.screenWidthDp < 210) 32.sp else 40.sp, weight = FontWeight.Black, textAlign = TextAlign.Center, maxLines = 1)
                Text(if (lead.inWindow) lead.label else lead.count, look.fg, if (lead.inWindow) 24.sp else 34.sp, weight = FontWeight.ExtraBold, textAlign = TextAlign.Center, maxLines = 2)
            }
            else -> {
                val gold = s.style == "gold"
                Canvas(Modifier.fillMaxSize().padding(10.dp)) {
                    val stroke = if (gold) 6.dp.toPx() else 14.dp.toPx()
                    val inset = stroke / 2
                    val size = Size(this.size.width - stroke, this.size.height - stroke)
                    if (gold) {
                        drawArc(look.fg.copy(alpha = .15f), 0f, 360f, false, Offset(inset, inset), size, style = Stroke(5.dp.toPx()))
                        drawArc(look.accent, -90f, 360f * lead.progress, false, Offset(inset, inset), size, style = Stroke(stroke, cap = StrokeCap.Round))
                    } else {
                        drawArc(
                            Brush.sweepGradient(listOf(Color(0xFFF7BD8F), Color(0xFFE0663F), Color(0xFF5B4BB0), Color(0xFFF7BD8F))),
                            0f, 360f, false, Offset(inset, inset), size, style = Stroke(stroke),
                        )
                        // The marker: how far through this stretch of the day.
                        val ang = Math.toRadians((-90 + 360.0 * lead.progress))
                        val r = size.width / 2
                        drawCircle(Color.White, 8.dp.toPx(), Offset((center.x + r * Math.cos(ang)).toFloat(), (center.y + r * Math.sin(ang)).toFloat()))
                    }
                }
                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(horizontal = 36.dp)) {
                    Text(lead.kicker, look.fg2, 13.sp, weight = FontWeight.Medium, textAlign = TextAlign.Center)
                    Text(lead.count, look.fg, 34.sp, weight = FontWeight.Bold, textAlign = TextAlign.Center)
                    Text(lead.label, look.fg2, 13.sp, weight = FontWeight.Medium, textAlign = TextAlign.Center)
                }
            }
        }
    }
}

private fun prayerDot(prayer: String): Color = when (prayer) {
    "fajr" -> Color(0xFF7F8FE0)
    "dhuhr" -> Color(0xFFE8903A)
    "asr" -> Color(0xFFE8903A)
    "maghrib" -> Color(0xFFD9503A)
    "isha" -> Color(0xFF6A5BC0)
    else -> Color(0xFFE8B84A)
}

@Composable
private fun LeftColumn(look: Look, content: @Composable () -> Unit) {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = 34.dp),
        verticalArrangement = Arrangement.spacedBy(2.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) { content() }
}

@Composable
private fun ListPage(s: WatchSnapshot, lead: Lead, look: Look, nowSec: Long, onChangePlace: () -> Unit) {
    val rows = Lead.today(s, nowSec)
    val scroll = rememberScrollState()
    // A small watch (192dp) has less room at the sides, so the name and the time stay on one line.
    // It scrolls there, with room above and below so the first and last rows can reach the wide middle.
    val small = LocalConfiguration.current.screenWidthDp < 210
    val side = if (small) 14.dp else 34.dp
    Box(Modifier.fillMaxSize().background(WatchBlack), contentAlignment = Alignment.Center) {
        // Fits one screen at the usual text size; on a small watch or with larger text it scrolls.
        // It takes the finger only when there is something to scroll, so a quick flick still turns the page.
        Column(
            Modifier.verticalScroll(scroll, enabled = scroll.maxValue in 1 until Int.MAX_VALUE)
                .padding(horizontal = side, vertical = if (small) 30.dp else 14.dp),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            rows.forEach { e ->
                val isLead = e.p == lead.prayer
                Row(
                    Modifier.fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (isLead) look.rowHighlight else Color.Transparent)
                        .padding(horizontal = 8.dp, vertical = 4.dp)
                        .semantics(mergeDescendants = true) { contentDescription = "${e.name} ${e.time}" },
                ) {
                    val col = if (isLead) look.accent else look.fg
                    val w = if (isLead) FontWeight.Bold else FontWeight.Normal
                    Text(e.name, col, 15.sp, Modifier.weight(1f), weight = w, maxLines = 1)
                    Text(e.time, col, 15.sp, Modifier.padding(start = 6.dp), weight = w, maxLines = 1)
                }
            }
            if (s.fromWatch) {
                // Times worked out on the watch: tap the place to pick another.
                val change = stringResource(R.string.change_place)
                Box(
                    Modifier.fillMaxWidth().heightIn(min = 48.dp)
                        .clip(RoundedCornerShape(24.dp))
                        .clickable(role = androidx.compose.ui.semantics.Role.Button, onClickLabel = change, onClick = onChangePlace),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(s.place + " · " + change, look.fg2, 12.sp, textAlign = TextAlign.Center)
                }
            } else {
                Text(s.place, look.fg2, 12.sp, Modifier.fillMaxWidth().padding(top = 4.dp), textAlign = TextAlign.Center)
            }
        }
        PositionIndicator(scrollState = scroll)
    }
}

/** The sun's arc over the day with a dot at each time, a horizon line and the sun at now, as on the phone and Apple Watch. */
@Composable
private fun SunPath(rows: List<WatchSnapshot.Entry>, nowSec: Long, look: Look, modifier: Modifier) {
    val sunrise = rows.firstOrNull { it.p == "sunrise" }?.t
    val sunset = rows.firstOrNull { it.p == "maghrib" }?.t
    if (rows.size < 2 || sunrise == null || sunset == null) return
    val first = rows.first().t
    val last = rows.last().t
    val pad = (last - first) * 0.08
    val t0 = first - pad
    val t1 = last + pad
    val line = Color(0xFFD9803A)
    Canvas(modifier) {
        fun x(t: Double) = ((t - t0) / (t1 - t0)).toFloat() * size.width
        // 1 at midday, 0 on the horizon, below 0 at night.
        fun h(t: Double) = Math.sin(Math.PI * (t - sunrise) / (sunset - sunrise))
        val horizon = size.height * 0.62f
        val amp = size.height * 0.55f
        fun y(t: Double) = horizon - (h(t).coerceAtLeast(-0.55) * amp).toFloat()
        drawLine(look.fg2.copy(alpha = .4f), Offset(0f, horizon), Offset(size.width, horizon), 1.dp.toPx())
        val path = androidx.compose.ui.graphics.Path()
        val steps = 60
        for (i in 0..steps) {
            val t = t0 + (t1 - t0) * i / steps
            if (i == 0) path.moveTo(x(t), y(t)) else path.lineTo(x(t), y(t))
        }
        drawPath(path, line, style = Stroke(3.dp.toPx(), cap = StrokeCap.Round))
        rows.forEach { drawCircle(prayerDot(it.p), 3.5.dp.toPx(), Offset(x(it.t.toDouble()), y(it.t.toDouble()))) }
        val n = nowSec.toDouble().coerceIn(t0, t1)
        drawCircle(Color(0xFFFFE9A8).copy(alpha = .55f), 11.dp.toPx(), Offset(x(n), y(n)))
        drawCircle(Color(0xFFFFD66B), 6.dp.toPx(), Offset(x(n), y(n)))
    }
}
