package com.prayertimesasia.wear

import android.content.Context
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay

/** The colours of the five looks, from the Apple Watch (WatchLook.swift) and the phone. */
class Look(
    val top: Color,
    val bottom: Color,
    val fg: Color,
    val fg2: Color,
    val accent: Color,
    val rowHighlight: Color,
    val bands: Boolean = false,
)

private fun c(hex: Long, a: Float = 1f) = Color(0xFF000000 or hex).copy(alpha = a)

fun lookOf(style: String): Look = when (style) {
    "sunpath" -> Look(c(0xAFCEE9), c(0xE5EFEE), c(0x151A45), c(0x4A5080), c(0xB2541F), c(0x151A45, .12f))
    "bands" -> Look(c(0x232326), c(0x1B1B1D), c(0xF4F2EE), c(0xC7C7CC), c(0xF2A65A), Color.White.copy(alpha = .14f), bands = true)
    "simple" -> Look(Color.White, c(0xF1F0FA), c(0x0E1236), c(0x2E345E), c(0x4B3CBF), c(0x4B3CBF, .12f))
    "gold" -> Look(c(0x0B0F2A), c(0x151A45), c(0xEEF0FA), c(0xA9B2D6), c(0xD4B25A), c(0xD4B25A, .18f))
    else -> Look(c(0x184D7B), c(0x3F6479), Color.White, Color.White.copy(alpha = .75f), c(0xF7BD8F), Color.White.copy(alpha = .18f))
}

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
    // Minutes only: wake up at the start of each minute.
    var nowSec by remember { mutableLongStateOf(System.currentTimeMillis() / 1000) }
    LaunchedEffect(Unit) {
        while (true) {
            nowSec = System.currentTimeMillis() / 1000
            delay((60 - nowSec % 60) * 1000 + 50)
        }
    }
    val s = snapshot
    val lead = s?.let { Lead.of(it, nowSec) }
    if (s == null || lead == null) {
        val look = lookOf("centre")
        Box(
            Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(look.top, look.bottom))).padding(28.dp),
            contentAlignment = Alignment.Center,
        ) {
            Text(stringResource(R.string.open_phone), color = look.fg, fontSize = 14.sp, textAlign = TextAlign.Center)
        }
        return
    }
    val look = lookOf(s.style)
    val pagerState = rememberPagerState { 2 }
    VerticalPager(state = pagerState, modifier = Modifier.fillMaxSize()) { page ->
        if (page == 0) RingPage(s, lead, look) else ListPage(s, lead, look, nowSec)
    }
}

@Composable
private fun Text(
    text: String, color: Color, fontSize: androidx.compose.ui.unit.TextUnit, modifier: Modifier = Modifier,
    weight: FontWeight = FontWeight.Normal, textAlign: TextAlign? = null,
) = androidx.compose.foundation.text.BasicText(
    text = text, modifier = modifier, maxLines = 2, overflow = TextOverflow.Ellipsis,
    style = androidx.compose.ui.text.TextStyle(color = color, fontSize = fontSize, fontWeight = weight, textAlign = textAlign ?: TextAlign.Unspecified),
)

@Composable
private fun RingPage(s: WatchSnapshot, lead: Lead, look: Look) {
    val bg = if (look.bands) Brush.verticalGradient(listOf(bandColour(lead.prayer), bandColour(lead.prayer)))
    else Brush.verticalGradient(listOf(look.top, look.bottom))
    val spoken = "${lead.kicker}, ${lead.count}, ${lead.label}"
    Box(
        Modifier.fillMaxSize().background(bg).semantics(mergeDescendants = true) { contentDescription = spoken },
        contentAlignment = Alignment.Center,
    ) {
        when (s.style) {
            "sunpath" -> LeftColumn(look) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(9.dp).clip(CircleShape).background(prayerDot(lead.prayer)))
                    Text(lead.name, look.fg, 30.sp, Modifier.padding(start = 6.dp), FontWeight.Bold)
                }
                Text(lead.count + " " + lead.label, look.accent, 14.sp, weight = FontWeight.SemiBold)
            }
            "bands" -> LeftColumn(look) {
                Text(lead.name, Color.White, 30.sp, weight = FontWeight.Bold)
                Text(lead.count, Color.White, 36.sp, weight = FontWeight.Bold)
                Text(lead.label, Color.White.copy(alpha = .9f), 13.sp, weight = FontWeight.Medium)
            }
            "simple" -> LeftColumn(look) {
                Text(if (lead.inWindow) lead.name else s.labelNext, look.fg2, 14.sp, weight = FontWeight.SemiBold)
                Text(if (lead.inWindow) lead.count else lead.nextName, look.accent, 36.sp, weight = FontWeight.Bold)
                Text(if (lead.inWindow) lead.label else lead.count, look.fg, 28.sp, weight = FontWeight.Bold)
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
    Column(Modifier.fillMaxWidth().padding(start = 38.dp, end = 24.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) { content() }
}

@Composable
private fun ListPage(s: WatchSnapshot, lead: Lead, look: Look, nowSec: Long) {
    val rows = Lead.today(s, nowSec)
    Box(
        Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(look.top, look.bottom))),
        contentAlignment = Alignment.Center,
    ) {
        Column(Modifier.padding(horizontal = 34.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            rows.forEach { e ->
                val isLead = e.p == lead.prayer
                Row(
                    Modifier.fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (isLead) look.rowHighlight else Color.Transparent)
                        .padding(horizontal = 10.dp, vertical = 4.dp)
                        .semantics(mergeDescendants = true) { contentDescription = "${e.name} ${e.time}" },
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    val col = if (isLead) look.accent else look.fg
                    val w = if (isLead) FontWeight.Bold else FontWeight.Normal
                    Text(e.name, col, 15.sp, weight = w)
                    Text(e.time, col, 15.sp, weight = w)
                }
            }
            Text(s.place, look.fg2, 11.sp, Modifier.fillMaxWidth().padding(top = 4.dp), textAlign = TextAlign.Center)
        }
    }
}
