package com.prayertimesasia.wear

import android.content.Context
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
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
    "sunpath" -> Look(Color.White, c(0xDBDBDB), c(0xF7CFA8), c(0xFFFFFF, .2f))
    "bands" -> Look(c(0xF4F2EE), c(0xC7C7CC), c(0xF4F2EE), c(0xFFFFFF, .2f), bands = true)
    "simple" -> Look(Color.White, c(0xDBDBDB), c(0xCDC6FF), c(0xCDC6FF, .24f))
    "gold" -> Look(c(0xEEF0FA), c(0xA9B2D6), c(0xD4B25A), c(0xD4B25A, .22f))
    else -> Look(Color.White, c(0xDBDBDB), c(0xF7CFA8), c(0xFFFFFF, .2f))
}

/** Every watch screen and the tile sit on black. Text on an accent-coloured chip is black too. */
val WatchBlack = Color.Black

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
    // The words are in the phone app's language, so the drawing runs its way too.
    CompositionLocalProvider(LocalLayoutDirection provides if (s.runsRightToLeft(context)) LayoutDirection.Rtl else LayoutDirection.Ltr) {
        WearPages(context, s, lead, nowSec)
    }
}

@Composable
private fun WearPages(context: Context, s: WatchSnapshot, lead: Lead, nowSec: Long) {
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

/** The main page: the look's own drawing with the prayer and its count, as on the phone's widgets. */
@Composable
internal fun RingPage(s: WatchSnapshot, lead: Lead, look: Look, nowSec: Long) {
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    BoxWithConstraints(
        Modifier.fillMaxSize().background(WatchBlack).semantics(mergeDescendants = true) { contentDescription = "${lead.name}, ${lead.line}" },
        contentAlignment = Alignment.Center,
    ) {
        val side = minOf(maxWidth, maxHeight)
        val unit = side.value / Faces.BASE
        val density = LocalDensity.current
        Box(Modifier.size(side)) {
            val px = with(density) { side.roundToPx() }.coerceAtLeast(1)
            // A picture and not live drawing: the soft glow then looks the same on every watch.
            val face = remember(px, s, lead, look, nowSec, rtl) { Faces.bitmap(px, s, lead, look, nowSec, rtl).asImageBitmap() }
            Image(face, null, Modifier.fillMaxSize())
            for (line in Faces.lines(s.style, lead, look)) {
                val size = Faces.fit(line, density.fontScale)
                // The size is worked out to fit already, so the watch's text size is not added twice.
                val sp = with(density) { (size * unit).dp.toSp() }
                Box(Modifier.fillMaxWidth().offset(y = ((line.y - 30f) * unit).dp).height((60f * unit).dp), contentAlignment = Alignment.Center) {
                    Text(line.text, line.color, sp, weight = if (line.bold) FontWeight.Bold else FontWeight.Normal, textAlign = TextAlign.Center, maxLines = 1)
                }
            }
        }
    }
}

@Composable
internal fun ListPage(s: WatchSnapshot, lead: Lead, look: Look, nowSec: Long, onChangePlace: () -> Unit) {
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
                        .background(if (!isLead) Color.Transparent else if (look.bands) calmBand(e.p) else look.rowHighlight)
                        .padding(horizontal = 8.dp, vertical = 4.dp)
                        .semantics(mergeDescendants = true) { contentDescription = "${e.name} ${e.time}" },
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    // The prayer's colour, as on the phone's Large widget; Calm Gold and Big and Simple go without.
                    if (s.style != "gold" && s.style != "simple") {
                        val bar = if (look.bands) (if (isLead) Color.White else calmBand(e.p)) else calm(e.p)
                        Box(Modifier.padding(end = 7.dp).size(3.dp, 14.dp).clip(RoundedCornerShape(2.dp)).background(bar))
                    }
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
