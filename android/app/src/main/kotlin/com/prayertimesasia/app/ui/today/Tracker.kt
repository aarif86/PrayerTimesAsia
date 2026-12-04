package com.prayertimesasia.app.ui.today

import com.prayertimesasia.core.HadithId
import com.prayertimesasia.app.ui.components.HadithView
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.TextButton
import androidx.compose.runtime.mutableStateOf
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.sp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.GlassCard
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.theme.cappedSp
import com.prayertimesasia.core.Prayer
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.theme.tint
import androidx.compose.runtime.mutableStateOf
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.layout.width

/**
 * Five arcs, one for each prayer. A ticked prayer is filled, a made up prayer is drawn dashed, and the rest stay a quiet track.
 * Used big for today and small for each day of the month.
 */
@Composable
private fun SegmentRing(ticked: Set<Prayer>, madeUp: Set<Prayer>, color: Color, stroke: androidx.compose.ui.unit.Dp, gapDeg: Float, modifier: Modifier = Modifier) {
    val track = Palette.primary.copy(alpha = 0.16f)
    Canvas(modifier) {
        val w = stroke.toPx()
        val inset = w / 2f
        val topLeft = Offset(inset, inset)
        val arcSize = Size(size.width - w, size.height - w)
        val step = 360f / Prayer.obligatory.size
        Prayer.obligatory.forEachIndexed { i, prayer ->
            val start = -90f + i * step + gapDeg / 2f
            val sweep = step - gapDeg
            val on = prayer in ticked
            val dashed = on && prayer in madeUp
            drawArc(
                if (on) color else track, start, sweep, false, topLeft, arcSize,
                style = Stroke(w, cap = if (dashed) StrokeCap.Butt else StrokeCap.Round,
                    pathEffect = if (dashed) PathEffect.dashPathEffect(floatArrayOf(w * 0.9f, w * 0.7f)) else null),
            )
        }
    }
}

/** The prayer tracker: ring and streak, a pause for haid or nifas, the month, and the prayer rugs. Kept only on this phone. */
@Composable
fun TrackerSheetContent(state: AppState) {
    if (!state.prefs.trackerEnabled) { TrackerOffCard(state); return }
    val r = state.resolver
    val todayKey = r.dayKey(state.now)
    val today = LocalDate.parse(todayKey)
    var monthsBack by remember { mutableIntStateOf(0) }
    var pickKey by remember { mutableStateOf<String?>(null) }
    val first = today.withDayOfMonth(1).minusMonths(monthsBack.toLong())
    val since = state.prefs.trackerPausedSince
    val yesterdayKey = today.minusDays(1).toString()
    val yesterdayTicked = state.prefs.prayedLog[yesterdayKey].orEmpty().count { it in Prayer.obligatory }
    // Yesterday, when it is not complete and not a rest day. Not shown to someone with no history yet.
    val showCatchUp = since == null && !r.isExcused(yesterdayKey, todayKey) && yesterdayTicked < Prayer.obligatory.size &&
        (yesterdayTicked > 0 || state.prefs.prayedLog.keys.any { it < yesterdayKey })
    val streak = r.streak(state.now)
    val todayTicked = state.prefs.prayedLog[todayKey].orEmpty().filter { it in Prayer.obligatory }.toSet()
    val todayMade = state.prefs.madeUpLog[todayKey].orEmpty()
    val allFive = todayTicked.size >= Prayer.obligatory.size
    val ofFive = tr(R.string.tracker_todayOfFive, "n" to todayTicked.size)
    val dayStreak = tr(R.string.tracker_streakLabel)

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Dims.gutter, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(tr(R.string.settings_trackerOn), style = Txt.headline, color = Palette.primary)
        HadithView(state, HadithId.RIVER)

        GlassCard {
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                Box(Modifier.size(150.dp).semantics(mergeDescendants = true) { contentDescription = "$streak $dayStreak. $ofFive" }, contentAlignment = Alignment.Center) {
                    SegmentRing(todayTicked, todayMade, Palette.accent, 9.dp, 14f, Modifier.fillMaxSize())
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        if (since != null) Icon(Icons.Filled.Pause, null, Modifier.size(22.dp), tint = Palette.accent)
                        else if (allFive) Icon(Icons.Filled.Check, null, Modifier.size(22.dp), tint = Palette.accent)
                        Text("$streak", style = Txt.largeTitle.copy(fontSize = cappedSp(44f), fontWeight = FontWeight.ExtraBold, lineHeight = cappedSp(46f)), color = Palette.accent)
                        Text(dayStreak, style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center)
                        Text(ofFive, style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center)
                    }
                }
            }
            if (allFive) Text(tr(R.string.tracker_allFiveToday), style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().padding(top = 8.dp))
            Spacer(Modifier.height(10.dp))
            Text(
                if (since != null) tr(R.string.tracker_pausedRest, "date" to LocalDate.parse(since).format(DateTimeFormatter.ofPattern("d MMM", Locale.ENGLISH)))
                else tr(R.string.tracker_pauseHaidHelp),
                style = Txt.subheadline, color = Palette.secondary,
            )
            if (since != null) HadithView(state, HadithId.ILLNESS, line = true)
            Spacer(Modifier.height(10.dp))
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                if (since != null) {
                    Pill(tr(R.string.tracker_endPause), Icons.Filled.PlayArrow, Palette.accent, Color(0xFF1B1410)) { state.endTrackerPause(state.now) }
                } else {
                    Pill(tr(R.string.tracker_pauseHaid), Icons.Filled.Pause, Palette.accent, Color(0xFF1B1410)) { state.pauseTracker(state.now) }
                    val rest = r.isExcused(state.now)
                    Pill(tr(if (rest) R.string.tracker_restUndo else R.string.tracker_restToday), null,
                        if (rest) Palette.gold.copy(alpha = 0.3f) else Palette.primary.copy(alpha = 0.1f), Palette.primary) { state.toggleExcused(state.now) }
                }
            }
        }

        if (showCatchUp) {
            GlassCard {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(tr(R.string.tracker_catchupTitle, "n" to yesterdayTicked), style = Txt.subheadlineSemibold, color = Palette.primary)
                        Text(tr(R.string.tracker_catchupHint), style = Txt.caption, color = Palette.secondary)
                    }
                    Box(Modifier.clip(CircleShape).background(Palette.accent).clickable { pickKey = yesterdayKey }
                        .padding(horizontal = 16.dp, vertical = 12.dp), contentAlignment = Alignment.Center) {
                        Text(tr(R.string.tracker_catchupButton), style = Txt.subheadlineSemibold, color = Color(0xFF1B1410), maxLines = 1)
                    }
                }
            }
        }

        RugSection(state)

        // The month
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(48.dp).clip(CircleShape).clickable(onClickLabel = tr(R.string.tracker_prevMonth)) { monthsBack++ },
                contentAlignment = Alignment.Center) { Icon(Icons.Filled.ChevronLeft, tr(R.string.tracker_prevMonth), tint = Palette.primary) }
            Text(first.format(DateTimeFormatter.ofPattern("MMMM yyyy", Locale.ENGLISH)), style = Txt.headline, color = Palette.primary,
                textAlign = TextAlign.Center, modifier = Modifier.weight(1f))
            Box(Modifier.size(48.dp).clip(CircleShape).clickable(enabled = monthsBack > 0, onClickLabel = tr(R.string.tracker_nextMonth)) { monthsBack-- },
                contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.ChevronRight, tr(R.string.tracker_nextMonth), tint = Palette.primary.copy(alpha = if (monthsBack > 0) 1f else 0.35f))
            }
        }
        val lead = first.dayOfWeek.value - 1 // Monday first
        val keys: List<String?> = List(lead) { null } + (1..first.lengthOfMonth()).map { first.withDayOfMonth(it).toString() }
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(Modifier.fillMaxWidth()) {
                listOf("M", "T", "W", "T", "F", "S", "S").forEach {
                    Text(it, style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center, modifier = Modifier.weight(1f))
                }
            }
            keys.chunked(7).forEach { week ->
                Row(Modifier.fillMaxWidth()) {
                    (0 until 7).forEach { i ->
                        Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                            week.getOrNull(i)?.let { DayCell(state, it, todayKey) { pickKey = it } }
                        }
                    }
                }
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(14.dp, Alignment.CenterHorizontally)) {
            Legend(Palette.success, tr(R.string.tracker_allFive))
            Legend(Palette.success.copy(alpha = 0.5f), tr(R.string.tracker_some))
            Legend(Palette.gold, tr(R.string.tracker_rest))
        }
        val past = keys.filterNotNull().filter { it <= todayKey }
        val rows = past.map { it to r.trackerDay(it, todayKey) }
        val prayed = rows.filter { !it.second.second }.sumOf { it.second.first }
        val counted = rows.count { !it.second.second } * Prayer.obligatory.size
        val madeCount = past.sumOf { state.prefs.madeUpLog[it].orEmpty().size }
        Text(
            (if (counted > 0) tr(R.string.tracker_tickedOf, "n" to prayed, "total" to counted) else tr(R.string.tracker_nothing)) +
                if (madeCount > 0) " · " + tr(R.string.tracker_madeUpCount, "n" to madeCount) else "",
            style = Txt.subheadline, color = Palette.primary, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth(),
        )
        Text(tr(R.string.tracker_dayTapHelp), style = Txt.footnote, color = Palette.secondary)
        Text(tr(R.string.tracker_madeUpHint), style = Txt.footnote, color = Palette.secondary)
        Text(tr(R.string.phone_tracker_howTo), style = Txt.footnote, color = Palette.secondary)
        Spacer(Modifier.height(24.dp))
    }
    pickKey?.let { key -> DayDialog(state, key) { pickKey = null } }
}

/** One past day with its five prayers: tap to tick, press and hold for made up. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun DayDialog(state: AppState, key: String, onClose: () -> Unit) {
    val r = state.resolver
    val at = LocalDate.parse(key).atTime(12, 0).atZone(r.zone).toInstant()
    val ticked = state.prefs.prayedLog[key].orEmpty()
    val made = state.prefs.madeUpLog[key].orEmpty()
    AlertDialog(
        onDismissRequest = onClose,
        title = { Text(LocalDate.parse(key).format(DateTimeFormatter.ofPattern("EEEE d MMMM", Locale.ENGLISH))) },
        text = {
            Column {
                Prayer.obligatory.forEach { prayer ->
                    val on = prayer in ticked
                    val label = r.prayerName(prayer, at)
                    val action = tr(if (on) R.string.phone_tracker_markNot else R.string.phone_tracker_mark)
                    val madeLabel = tr(R.string.phone_tracker_madeUp)
                    val doneLabel = tr(R.string.tracker_allFive)
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = 52.dp)
                            .combinedClickable(onClickLabel = action, onLongClickLabel = madeLabel,
                                onLongClick = { state.toggleMadeUp(prayer, at) }, onClick = { state.togglePrayed(prayer, at) })
                            .padding(vertical = 8.dp)
                            .semantics(mergeDescendants = true) { contentDescription = label + if (on) (if (prayer in made) ", " + madeLabel else ", " + doneLabel) else "" },
                        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text(label, style = Txt.title3, color = Palette.primary)
                        Icon(if (on) Icons.Filled.CheckCircle else Icons.Filled.RadioButtonUnchecked, null, Modifier.size(28.dp),
                            tint = if (on) Palette.success else Palette.secondary)
                    }
                }
                Spacer(Modifier.height(8.dp))
                Text(tr(R.string.phone_tracker_holdHelp), style = Txt.footnote, color = Palette.secondary)
            }
        },
        confirmButton = { TextButton(onClose) { Text(tr(R.string.common_done)) } },
    )
}

@Composable
private fun DayCell(state: AppState, key: String, todayKey: String, onPick: () -> Unit) {
    val (prayed, excused) = state.resolver.trackerDay(key, todayKey)
    val n = key.takeLast(2).toInt()
    val future = key > todayKey
    val full = prayed >= Prayer.obligatory.size
    val ticked = state.prefs.prayedLog[key].orEmpty().filter { it in Prayer.obligatory }.toSet()
    val made = state.prefs.madeUpLog[key].orEmpty()
    val success = Palette.success
    val ring = if (key == todayKey) Modifier.border(2.dp, Palette.accent, CircleShape).padding(3.dp) else Modifier
    val description = "$n: " + when {
        future -> tr(R.string.tracker_notYet)
        excused -> tr(R.string.tracker_rest)
        else -> tr(R.string.tracker_ofFive, "n" to prayed) + if (made.isNotEmpty()) ", " + tr(R.string.tracker_madeUpCount, "n" to made.size) else ""
    }
    Box(
        Modifier.size(42.dp).then(ring).clip(CircleShape).background(
            when {
                future -> Color.Transparent
                excused -> Palette.gold.copy(alpha = 0.55f)
                full -> success
                else -> Color.Transparent
            },
        ).then(if (!future && key < todayKey) Modifier.clickable(onClickLabel = tr(R.string.tracker_catchupButton), onClick = onPick) else Modifier)
            .clearAndSetSemantics { contentDescription = description },
        contentAlignment = Alignment.Center,
    ) {
        if (!future && !excused) {
            SegmentRing(ticked, made, if (full) Color.White else success, 3.dp, 16f, Modifier.fillMaxSize().padding(2.dp))
        }
        Text("$n", style = Txt.footnote.copy(fontWeight = if (full && !excused) FontWeight.SemiBold else FontWeight.Normal),
            color = when { future -> Palette.primary.copy(alpha = 0.35f); full && !excused -> Color.White; else -> Palette.primary })
    }
}

@Composable
private fun Pill(label: String, icon: ImageVector?, background: Color, content: Color, onClick: () -> Unit) {
    Row(
        Modifier.clip(CircleShape).background(background).clickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        if (icon != null) Icon(icon, null, Modifier.size(16.dp), tint = content)
        Text(label, style = Txt.subheadlineSemibold, color = content)
    }
}

@Composable
private fun Legend(color: Color, label: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        Box(Modifier.size(10.dp).clip(CircleShape).background(color))
        Text(label, style = Txt.caption, color = Palette.secondary)
    }
}


/**
 * Shown instead of the tracker while it is switched off: tick the five prayers, and a rug is the reward for
 * staying consistent. A real-looking Fajr row ticks, then the sample rug weaves itself. Nothing here is saved.
 */
@Composable
private fun TrackerOffCard(state: AppState) {
    val r = state.resolver
    val country = state.prefs.home?.countryCode ?: r.activePlace?.countryCode
    val rug = com.prayertimesasia.core.Rugs.order(country).firstOrNull()
    var ticked by remember { mutableStateOf(false) }
    var woven by remember { mutableStateOf(0.06f) }
    androidx.compose.runtime.LaunchedEffect(Unit) {
        kotlinx.coroutines.delay(900)
        ticked = true
        kotlinx.coroutines.delay(400)
        woven = 0.62f
    }
    val fajrTime = state.day()?.time(Prayer.FAJR)
    val tint = Prayer.FAJR.tint
    val rugFraction by androidx.compose.animation.core.animateFloatAsState(woven, androidx.compose.animation.core.tween(2400), label = "rug")
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Dims.gutter, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(tr(R.string.settings_trackerOn), style = Txt.headline, color = Palette.primary)
        GlassCard {
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
                if (rug != null) com.prayertimesasia.app.ui.today.RugPicture(rug, Modifier.width(104.dp), rugFraction)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(tr(R.string.rug_pitchTick), style = Txt.title3, color = Palette.primary)
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(tint.copy(alpha = 0.16f))
                            .border(1.dp, tint.copy(alpha = 0.45f), RoundedCornerShape(12.dp)).padding(horizontal = 10.dp, vertical = 8.dp)
                            .clearAndSetSemantics {},
                        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Box(Modifier.width(3.dp).height(26.dp).clip(CircleShape).background(tint))
                        Text(Prayer.FAJR.name(r.naming), style = Txt.headline, color = Palette.primary)
                        Box(Modifier.size(18.dp).clip(CircleShape).background(if (ticked) Palette.accent else Color.Transparent)
                            .border(2.dp, if (ticked) Palette.accent else Palette.secondary, CircleShape), contentAlignment = Alignment.Center) {
                            if (ticked) Icon(Icons.Filled.Check, null, Modifier.size(12.dp), tint = Color(0xFF1B1410))
                        }
                        Spacer(Modifier.weight(1f))
                        if (fajrTime != null) Text(r.formatted(fajrTime), style = Txt.title3, color = Palette.primary)
                    }
                    Text(tr(R.string.rug_pitchEarn), style = Txt.title3.copy(fontWeight = FontWeight.SemiBold), color = Palette.primary)
                }
            }
            Spacer(Modifier.height(10.dp))
            Text(tr(R.string.rug_pitchPrivate), style = Txt.caption, color = Palette.secondary)
        }
        Pill(tr(R.string.common_turnOn), null, Palette.accent, Color(0xFF1B1410)) { state.update { it.copy(trackerEnabled = true) } }
        Pill(tr(R.string.common_notNow), null, Palette.primary.copy(alpha = 0.1f), Palette.primary) { state.showTracker = false }
    }
}
