package com.prayertimesasia.app.ui.today

import com.prayertimesasia.core.HadithId
import com.prayertimesasia.app.ui.components.HadithView
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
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
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.TextButton
import androidx.compose.runtime.LaunchedEffect
import com.prayertimesasia.core.Rugs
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
import com.prayertimesasia.core.FastOwed
import com.prayertimesasia.core.fastsToMakeUp
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import java.util.UUID
import com.prayertimesasia.app.ui.settings.Section
import com.prayertimesasia.app.ui.settings.SwitchRow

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
    // The fair calendar's today: the clock's day, never earlier than a day already seen.
    val todayKey = r.trackerToday(state.now)
    val today = LocalDate.parse(todayKey)
    LaunchedEffect(todayKey) { state.ensureTrackerStart() }
    var openDay by remember { mutableStateOf<String?>(null) }
    // A page opened over the tracker (rugs, rest days, how it works, settings). Back returns to the tracker.
    var page by remember { mutableStateOf<String?>(null) }
    var monthsBack by remember { mutableIntStateOf(0) }
    val first = today.withDayOfMonth(1).minusMonths(monthsBack.toLong())
    val since = state.prefs.trackerPausedSince
    val streak = r.streak(state.now)
    val todayTicked = state.prefs.prayedLog[todayKey].orEmpty().filter { it in Prayer.obligatory }.toSet()
    val todayMade = state.prefs.madeUpLog[todayKey].orEmpty()
    val allFive = todayTicked.size >= Prayer.obligatory.size
    val ofFive = tr(R.string.tracker_todayOfFive, "n" to todayTicked.size)
    val dayStreak = tr(R.string.tracker_streakLabel)

    BackHandler(enabled = page != null) { page = null }
    if (page == "rugs") {
        TrackerSubPage(tr(R.string.tracker_myRugs), { page = null }) { RugSection(state) }
        return
    }
    if (page == "rest") {
        TrackerSubPage(tr(R.string.tracker_restDays), { page = null }) {
            if (since == null) {
                Section(null) {
                    com.prayertimesasia.app.ui.settings.SwitchRow(tr(R.string.tracker_reasonNifas), state.prefs.restReason == "nifas") { on ->
                        state.update { it.copy(restReason = if (on) "nifas" else "haid") }
                    }
                }
            }
            GlassCard {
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
            Section(null, tr(R.string.tracker_restQuietSub)) {
                SwitchRow(tr(R.string.tracker_restQuiet), state.prefs.restQuiet) { on -> state.update { it.copy(restQuiet = on) } }
            }
            // For anyone who will never use this: it goes away everywhere, and comes back in Tracker settings.
            Text(tr(R.string.tracker_hideRest), style = Txt.subheadlineSemibold,
                color = if (since == null) Palette.accent else Palette.secondary, textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().clickable(enabled = since == null, onClickLabel = tr(R.string.tracker_hideRest)) {
                    state.update { it.copy(restDaysHidden = true) }; page = null
                }.padding(vertical = 14.dp))
            Text(tr(if (since != null) R.string.tracker_hideRestEndFirst else R.string.tracker_hideRestSub), style = Txt.footnote,
                color = Palette.secondary, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        }
        return
    }
    if (page == "fasts") {
        TrackerSubPage(tr(R.string.fasts_title), { page = null }) { FastsPage(state) }
        return
    }
    if (page == "how") {
        TrackerSubPage(tr(R.string.tracker_howItWorks), { page = null }) {
            HadithView(state, HadithId.RIVER)
            Text(tr(R.string.tracker_madeUpHint), style = Txt.subheadline, color = Palette.secondary)
            Text(tr(R.string.phone_tracker_howTo), style = Txt.subheadline, color = Palette.secondary)
            Text(tr(R.string.rug_help), style = Txt.subheadline, color = Palette.secondary)
        }
        return
    }
    if (page == "settings") {
        TrackerSubPage(tr(R.string.tracker_settingsTitle), { page = null }) {
            Section(null, tr(R.string.settings_trackerFootPhone)) {
                SwitchRow(tr(R.string.settings_trackerOn), state.prefs.trackerEnabled) { on -> state.update { it.copy(trackerEnabled = on) } }
            }
            Section(null, tr(if (since != null) R.string.tracker_hideRestEndFirst else R.string.tracker_showRestSub)) {
                // Not while resting, so rest days can always be ended.
                SwitchRow(tr(R.string.tracker_showRest), !state.prefs.restDaysHidden) { on -> if (since == null) state.update { it.copy(restDaysHidden = !on) } }
            }
        }
        return
    }

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Dims.gutter, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(tr(R.string.settings_trackerOn), style = Txt.headline, color = Palette.primary)
        SectionHeader(tr(R.string.tracker_sectionToday))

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
        }

        // Yesterday, when it can still be fixed, is not complete and is not a rest day. Never shown before the count started.
        val yesterdayKey = today.minusDays(1).toString()
        val yesterdayTicked = state.prefs.prayedLog[yesterdayKey].orEmpty().count { it in Prayer.obligatory }
        if (since == null && r.fairState(yesterdayKey, state.now) == Rugs.DayState.OPEN && !r.isExcused(yesterdayKey, todayKey) &&
            yesterdayTicked < Prayer.obligatory.size) {
            GlassCard {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(tr(R.string.tracker_catchupTitle, "n" to yesterdayTicked), style = Txt.subheadlineSemibold, color = Palette.primary)
                        Text(tr(R.string.tracker_catchupHint), style = Txt.caption, color = Palette.secondary)
                    }
                    Box(Modifier.clip(CircleShape).background(Palette.accent).clickable { openDay = yesterdayKey }
                        .padding(horizontal = 16.dp, vertical = 12.dp), contentAlignment = Alignment.Center) {
                        Text(tr(R.string.tracker_catchupButton), style = Txt.subheadlineSemibold, color = Color(0xFF1B1410), maxLines = 1)
                    }
                }
            }
        }

        if (since == null) MadeUpToday(state, todayKey)
        // One row for haid and nifas, with what it means right now. Gone for good when the person hides rest days.
        if (!state.prefs.restDaysHidden) {
            GlassCard {
                TrackerLine(
                    tr(R.string.tracker_restDays),
                    if (since != null) tr(R.string.tracker_restRowNow, "date" to LocalDate.parse(since).format(DateTimeFormatter.ofPattern("d MMM", Locale.ENGLISH)))
                    else tr(R.string.tracker_restRowNot),
                    if (since != null) Palette.gold else Palette.secondary,
                ) { page = "rest" }
            }
        }

        // Fasts still to make up, one number. Open to everyone, since travel and illness owe fasts too.
        val owed = state.prefs.fastsToMakeUp().total
        GlassCard {
            TrackerLine(tr(R.string.fasts_title),
                if (owed == 0) tr(R.string.fasts_rowNone) else tr(if (owed == 1) R.string.fasts_rowSome_one else R.string.fasts_rowSome, "n" to owed),
                Palette.secondary) { page = "fasts" }
        }

        RugsHomeSection(state) { page = "rugs" }

        SectionHeader(tr(R.string.tracker_sectionMonth))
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
        // Days before the count started are not counted at all, so nothing reads as unticked.
        val past = keys.filterNotNull().filter { it <= todayKey && r.fairState(it, state.now) != Rugs.DayState.BEFORE_START }
        val rows = past.map { it to r.trackerDay(it, todayKey) }
        val prayed = rows.filter { !it.second.second }.sumOf { it.second.first }
        val counted = rows.count { !it.second.second } * Prayer.obligatory.size
        val madeCount = past.sumOf { state.prefs.madeUpLog[it].orEmpty().size }
        Text(
            (if (counted > 0) tr(R.string.tracker_tickedOf, "n" to prayed, "total" to counted) else tr(R.string.tracker_nothing)) +
                if (madeCount > 0) " · " + tr(R.string.tracker_madeUpCount, "n" to madeCount) else "",
            style = Txt.footnote, color = Palette.secondary, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth(),
        )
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
                            week.getOrNull(i)?.let { DayCell(state, it, todayKey) { k -> openDay = k } }
                        }
                    }
                }
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(14.dp, Alignment.CenterHorizontally)) {
            Legend(Palette.success, tr(R.string.tracker_allFive))
            Legend(Palette.success.copy(alpha = 0.5f), tr(R.string.tracker_some))
            if (!state.prefs.restDaysHidden) Legend(Palette.gold, tr(R.string.tracker_rest))
            Legend(Palette.accent, tr(R.string.cal_canFix))
        }
        // One note: forgot to tick, and the start of the count, so a late install never reads as days unticked.
        Text(tr(R.string.tracker_forgot) + (state.prefs.trackerStart?.let { " " + tr(R.string.cal_startNote, "date" to LocalDate.parse(it).format(DateTimeFormatter.ofPattern("d MMM", Locale.ENGLISH))) } ?: ""),
            style = Txt.footnote, color = Palette.primary,
            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(Palette.accent.copy(alpha = 0.14f)).padding(12.dp))
        Spacer(Modifier.height(6.dp))
        SectionHeader(tr(R.string.tracker_sectionHelp))
        GlassCard {
            TrackerLine(tr(R.string.tracker_howItWorks), tr(R.string.tracker_howSub), Palette.secondary) { page = "how" }
            Spacer(Modifier.height(10.dp))
            TrackerLine(tr(R.string.tracker_settingsTitle), tr(R.string.tracker_settingsSub), Palette.secondary) { page = "settings" }
        }
        Spacer(Modifier.height(24.dp))
    }
    openDay?.let { k -> DaySheet(state, k) { openDay = null } }
}

/** "Made up today": an earlier prayer prayed today. Weaves a thread only while today has room. Never shown as missed. */
@Composable
private fun MadeUpToday(state: AppState, todayKey: String) {
    val n = state.prefs.madeUpToday[todayKey] ?: 0
    GlassCard {
        Text(tr(R.string.cal_madeUpTitle), style = Txt.headline, color = Palette.primary)
        Spacer(Modifier.height(8.dp))
        Pill(tr(R.string.cal_madeUpButton), null, Palette.accent, Color(0xFF1B1410)) { if (n < Prayer.obligatory.size) state.addMadeUpToday() }
        if (n > 0) {
            Spacer(Modifier.height(6.dp))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(tr(R.string.cal_madeUpCount, "n" to n), style = Txt.subheadline, color = Palette.secondary)
                Text(tr(R.string.cal_undo), style = Txt.subheadlineSemibold, color = Palette.accent,
                    modifier = Modifier.clickable(onClickLabel = tr(R.string.cal_undo)) { state.removeMadeUpToday() }.padding(vertical = 12.dp))
            }
        }
        Spacer(Modifier.height(6.dp))
        Text(tr(R.string.cal_madeUpHelp), style = Txt.caption, color = Palette.secondary)
    }
}

/**
 * One day of the month: its five prayers. Days inside the window (today and the 2 before) can be ticked and fixed.
 * Older days are closed: the ticks are kept and nothing new can be added. Never red, never "missed".
 */
@Composable
private fun DaySheet(state: AppState, key: String, onClose: () -> Unit) {
    val r = state.resolver
    val dayState = r.fairState(key, state.now)
    val open = dayState == Rugs.DayState.OPEN
    val excused = r.trackerDay(key, r.trackerToday(state.now)).second
    val ticked = state.prefs.prayedLog[key].orEmpty()
    val made = state.prefs.madeUpLog[key].orEmpty()
    AlertDialog(
        onDismissRequest = onClose,
        confirmButton = { TextButton(onClick = onClose) { Text(tr(R.string.common_done)) } },
        title = { Text(LocalDate.parse(key).format(DateTimeFormatter.ofPattern("EEEE d MMMM", Locale.ENGLISH)), style = Txt.headline) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Prayer.obligatory.forEach { prayer ->
                    val on = prayer in ticked
                    val isMade = prayer in made
                    val started = state.hasStarted(prayer, key)
                    val status = if (on) tr(if (isMade) R.string.tracker_madeUp else R.string.cal_onTime)
                        else if (open) (if (started) tr(R.string.cal_tapHint) else tr(R.string.tracker_notYet).replaceFirstChar { it.uppercase() }) else ""
                    Row(
                        Modifier.fillMaxWidth().clickable(enabled = open && !excused && (on || started), onClickLabel = prayer.name(r.naming)) {
                            // Not ticked, then on time, then made up, then off again. A tick made before the time can only come off.
                            when {
                                on && !started -> state.setPrayerOnDay(prayer, key, prayed = false, madeUp = false)
                                !on -> state.setPrayerOnDay(prayer, key, prayed = true, madeUp = false)
                                !isMade -> state.setPrayerOnDay(prayer, key, prayed = true, madeUp = true)
                                else -> state.setPrayerOnDay(prayer, key, prayed = false, madeUp = false)
                            }
                        }.padding(vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column(Modifier.weight(1f)) {
                            Text(prayer.name(r.naming), style = Txt.headline, color = Palette.primary)
                            if (status.isNotEmpty()) Text(status, style = Txt.caption, color = Palette.secondary)
                        }
                        Box(Modifier.size(22.dp).clip(CircleShape).background(if (on) Palette.accent else Color.Transparent)
                            .border(2.dp, if (on) Palette.accent else Palette.secondary, CircleShape), contentAlignment = Alignment.Center) {
                            if (on) Icon(Icons.Filled.Check, null, Modifier.size(14.dp), tint = Color(0xFF1B1410))
                        }
                    }
                }
                if (dayState == Rugs.DayState.CLOSED) Text(tr(R.string.cal_closedNote), style = Txt.footnote, color = Palette.secondary)
                if (open && state.prefs.trackerPausedSince == null && !state.prefs.restDaysHidden) {
                    Pill(tr(if (excused) R.string.tracker_restUndo else R.string.tracker_restToday), null,
                        if (excused) Palette.gold.copy(alpha = 0.3f) else Palette.primary.copy(alpha = 0.1f), Palette.primary) { state.setRestOnDay(key, !excused) }
                }
            }
        },
    )
}

@Composable
private fun DayCell(state: AppState, key: String, todayKey: String, onOpen: (String) -> Unit) {
    val fair = state.resolver.fairState(key, state.now)
    val before = fair == Rugs.DayState.BEFORE_START
    val (prayed, excused) = state.resolver.trackerDay(key, todayKey)
    val n = key.takeLast(2).toInt()
    val future = key > todayKey || before
    val full = prayed >= Prayer.obligatory.size
    val ticked = state.prefs.prayedLog[key].orEmpty().filter { it in Prayer.obligatory }.toSet()
    val made = state.prefs.madeUpLog[key].orEmpty()
    val success = Palette.success
    // A gold ring marks the days that can still be fixed. Today has a stronger one.
    val ring = when {
        key == todayKey -> Modifier.border(3.dp, Palette.accent, CircleShape).padding(3.dp)
        fair == Rugs.DayState.OPEN -> Modifier.border(1.5.dp, Palette.accent, CircleShape).padding(3.dp)
        else -> Modifier
    }
    val tappable = !future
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
        ).then(if (tappable) Modifier.clickable(onClickLabel = description) { onOpen(key) } else Modifier)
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
private fun fastReasonName(r: String): String = tr(when (r) {
    "haid" -> R.string.fasts_reasonHaid
    "pregnant" -> R.string.fasts_reasonPregnant
    "nursing" -> R.string.fasts_reasonNursing
    "ill" -> R.string.fasts_reasonIll
    "travel" -> R.string.fasts_reasonTravel
    else -> R.string.fasts_reasonOther
})

/** One number for the fasts still to make up, carried across years. Only on this phone. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun FastsPage(state: AppState) {
    val p = state.prefs
    val s = p.fastsToMakeUp()
    var reason by remember { mutableStateOf("other") }
    var days by remember { mutableIntStateOf(1) }
    val reasons = FastOwed.REASONS.filter { !(p.restDaysHidden && it == "haid") }
    GlassCard {
        Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally) {
            Text("${s.total}", style = Txt.largeTitle.copy(fontSize = cappedSp(48f), fontWeight = FontWeight.ExtraBold), color = Palette.accent)
            Text(tr(R.string.fasts_toMakeUp), style = Txt.subheadline, color = Palette.secondary)
        }
        Spacer(Modifier.height(10.dp))
        Pill(tr(R.string.fasts_madeUpToday), null, if (s.total > 0) Palette.accent else Palette.primary.copy(alpha = 0.1f),
            if (s.total > 0) Color(0xFF1B1410) else Palette.secondary) { if (s.total > 0) state.update { it.copy(fastMadeUp = it.fastMadeUp + 1) } }
        if (p.fastMadeUp > 0) {
            Text(tr(R.string.fasts_takeOff), style = Txt.subheadlineSemibold, color = Palette.accent,
                modifier = Modifier.clickable(onClickLabel = tr(R.string.fasts_takeOff)) { state.update { it.copy(fastMadeUp = maxOf(0, it.fastMadeUp - 1)) } }.padding(vertical = 12.dp))
        }
    }
    SectionHeader(tr(R.string.fasts_addTitle))
    GlassCard {
        Text(tr(R.string.fasts_reason), style = Txt.caption, color = Palette.secondary)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            reasons.forEach { r ->
                Pill(fastReasonName(r), null, if (reason == r) Palette.accent else Palette.primary.copy(alpha = 0.1f),
                    if (reason == r) Color(0xFF1B1410) else Palette.primary) { reason = r }
            }
        }
        Spacer(Modifier.height(10.dp))
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Pill("-", null, Palette.primary.copy(alpha = 0.1f), Palette.primary) { days = maxOf(1, days - 1) }
            Text("${tr(R.string.fasts_days)} $days", style = Txt.headline, color = Palette.primary)
            Pill("+", null, Palette.primary.copy(alpha = 0.1f), Palette.primary) { days = minOf(1000, days + 1) }
        }
        Spacer(Modifier.height(10.dp))
        Pill(tr(R.string.fasts_add), null, Palette.accent, Color(0xFF1B1410)) {
            state.update { it.copy(fastOwed = it.fastOwed + FastOwed(UUID.randomUUID().toString(), reason, days)) }
            days = 1
        }
    }
    SectionHeader(tr(R.string.fasts_inside))
    GlassCard {
        if (s.record > 0) FastLine(tr(R.string.fasts_fromRecord), "${s.record}", null)
        p.fastOwed.forEach { e ->
            FastLine(fastReasonName(e.reason), "${e.days}", tr(R.string.fasts_remove)) { state.update { it.copy(fastOwed = it.fastOwed.filter { x -> x.id != e.id }) } }
        }
        FastLine(tr(R.string.fasts_madeUpSoFar), "${s.madeUp}", null)
    }
    Text(tr(R.string.fasts_private), style = Txt.footnote, color = Palette.secondary)
    Text(tr(R.string.fasts_authority), style = Txt.footnote, color = Palette.secondary)
}

@Composable
private fun FastLine(label: String, value: String, removeLabel: String?, onRemove: () -> Unit = {}) {
    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(label, style = Txt.subheadline, color = Palette.primary, modifier = Modifier.weight(1f))
        Text(value, style = Txt.subheadline, color = Palette.secondary)
        if (removeLabel != null) {
            Text(removeLabel, style = Txt.caption, color = Palette.accent, modifier = Modifier.clickable(onClickLabel = removeLabel) { onRemove() }.padding(8.dp))
        }
    }
}

/** A page opened over the tracker, with a Back arrow. */
@Composable
private fun TrackerSubPage(title: String, onBack: () -> Unit, content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Dims.gutter, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(48.dp).clip(CircleShape).clickable(onClickLabel = tr(R.string.settings_trackerOn)) { onBack() }, contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.ChevronLeft, tr(R.string.settings_trackerOn), tint = Palette.primary)
            }
            Text(title, style = Txt.headline, color = Palette.primary)
        }
        content()
    }
}

/** A row that opens a page: a title, one plain line under it, and an arrow. */
@Composable
private fun TrackerLine(title: String, sub: String, subColor: Color, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClickLabel = title) { onClick() }.padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = Txt.subheadlineSemibold, color = Palette.primary)
            Text(sub, style = Txt.caption, color = subColor)
        }
        Icon(Icons.Filled.ChevronRight, null, tint = Palette.secondary)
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
