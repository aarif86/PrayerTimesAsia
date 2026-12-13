package com.prayertimesasia.app.ui.today

import androidx.compose.foundation.background
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.DisposableEffect
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.DropdownMenu
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.ui.draw.alpha
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.tickClick
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.theme.display
import com.prayertimesasia.app.ui.theme.textTint
import com.prayertimesasia.app.ui.theme.tint
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.PrayerLead
import com.prayertimesasia.core.PrayerDay
import com.prayertimesasia.core.TimeFormat
import com.prayertimesasia.core.secondsSince
import java.time.Instant

/**
 * The one countdown on the Prayer screen. While a prayer is open (and not yet
 * ticked) it says how long is left to pray it: "19m left to pray". Every
 * prayer's time ends when the next one starts (Subuh at Syuruk), so this is
 * the same moment as the next prayer, said the way busy people ask it.
 * Once ticked it counts to the next prayer ("1h 05m until Asar"). Between
 * Syuruk and Zohor the next prayer's name already leads, so it only says
 * "in 53m". Same wording as the web and iPhone.
 */
class Countdown(
    val count: String, val label: String, val urgent: Boolean, val done: Boolean,
    /** Counting to the next prayer (not the time left to pray this one). */
    val toNext: Boolean = true,
    /** The count alone, "3h 52m", without "in". */
    val bare: String = count,
) {
    val text: String get() = if (label.isEmpty()) count else "$count $label"

    companion object {
        fun of(state: AppState, now: Instant, next: Pair<Prayer, Instant>): Countdown {
            val r = state.resolver
            val w = r.window(now)
            val done = w != null && state.prefs.trackerEnabled && r.isPrayed(w.prayer, w.start)
            return if (w != null && !done) {
                Countdown(TimeFormat.short(w.end.secondsSince(now)), "left to pray", w.prayer != Prayer.ISHA && now >= w.nudgeAt, false, toNext = false)
            } else if (w == null && r.current(now)?.first == Prayer.SUNRISE) {
                Countdown("in ${TimeFormat.short(next.second.secondsSince(now))}", "", false, done, bare = TimeFormat.short(next.second.secondsSince(now)))
            } else {
                Countdown(TimeFormat.short(next.second.secondsSince(now)), "until ${r.prayerName(next.first, next.second)}", false, done)
            }
        }
    }
}

/**
 * Big and Simple: for older eyes and anyone who wants only the times. The
 * prayer now, how long is left to pray it, and the five times in big
 * rows. Tap a row to tick it when the tracker is on. Nothing else.
 */
@Composable
fun SimplePage(state: AppState, day: PrayerDay, current: Pair<Prayer, Instant>?, next: Pair<Prayer, Instant>?, openPlaces: () -> Unit) {
    val r = state.resolver
    val now = state.now
    val t = next?.let { Countdown.of(state, now, it) }
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = Dims.gutter, end = Dims.gutter, top = 4.dp, bottom = 32.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            PlaceChip(state, openPlaces)
            Spacer(Modifier.weight(1f))
            HeaderButtons(state)
        }
        if (!state.prefs.notificationsEnabled && !state.prefs.alertsPromptDismissed) AlertsPrompt(state)
        Column(Modifier.fillMaxWidth().padding(vertical = 14.dp), horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(6.dp)) {
            val lead = PrayerLead.of(current, next)
            if (lead != null) {
                if (lead.isNext) Text("NEXT", style = Txt.subheadlineSemibold.copy(fontWeight = FontWeight.ExtraBold, letterSpacing = 1.sp), color = Palette.secondary)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(r.prayerName(lead.prayer, lead.time), style = display(52.sp, FontWeight.ExtraBold), color = lead.prayer.textTint,
                        maxLines = 1)
                    if (t?.done == true) Icon(Icons.Filled.CheckCircle, "Prayed", Modifier.size(34.dp), tint = Palette.accent)
                }
            }
            if (t != null) {
                Text(t.text, style = Txt.largeTitle.copy(fontFeatureSettings = "tnum"), textAlign = TextAlign.Center,
                    color = if (t.urgent) Palette.accent else Palette.primary)
            }
        }
        Prayer.all.forEach { prayer ->
            val time = day.time(prayer)
            val trackable = state.prefs.trackerEnabled && prayer != Prayer.SUNRISE && time <= now
            val prayed = trackable && r.isPrayed(prayer, time)
            val open = PrayerLead.open(current)
            val isNow = open?.first == prayer && open.second == time
            val shape = RoundedCornerShape(20.dp)
            Row(
                Modifier.fillMaxWidth().heightIn(min = 76.dp).leftBar(prayer.tint, 5.dp, 14.dp).clip(shape)
                    .background(if (isNow) prayer.tint.copy(alpha = 0.22f) else Palette.primary.copy(alpha = 0.07f), shape)
                    .then(if (trackable) Modifier.tickClick(tr(R.string.tracker_markMadeUp), { state.toggleMadeUp(prayer, time) }) { state.togglePrayed(prayer, time) } else Modifier)
                    .semantics { contentDescription = "${r.prayerName(prayer, time)} ${r.formatted(time)}${if (prayed) ", prayed" else ""}" },
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(Modifier.weight(1f).padding(horizontal = 18.dp), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(r.prayerName(prayer, time), fontSize = 28.sp, fontWeight = FontWeight.Bold, color = Palette.primary,
                        maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                    Text(r.formatted(time), fontSize = 28.sp, fontWeight = FontWeight.SemiBold, color = Palette.primary, maxLines = 1)
                    if (trackable) {
                        Icon(if (prayed) Icons.Filled.CheckCircle else Icons.Filled.RadioButtonUnchecked, null, Modifier.size(30.dp),
                            tint = if (prayed) Palette.accent else Palette.secondary)
                    }
                }
            }
        }
        val more = state.prefs.showMore
        val moreShape = RoundedCornerShape(20.dp)
        Row(
            Modifier.fillMaxWidth().padding(top = 6.dp).heightIn(min = 56.dp).clip(moreShape)
                .background(Palette.primary.copy(alpha = 0.07f), moreShape)
                .clickable { state.update { it.copy(showMore = !it.showMore) } }
                .semantics { contentDescription = if (more) "Show less" else "Show more times: Dhuha and the blessed times of the night" },
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(if (more) "Show less" else "Show more times", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Palette.accent)
            Icon(if (more) Icons.Filled.KeyboardArrowUp else Icons.Filled.KeyboardArrowDown, null, Modifier.size(26.dp), tint = Palette.accent)
        }
        if (more) {
            r.blessedTimes(day).forEach { (b, t) ->
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 64.dp).alpha(if (t <= now) 0.6f else 1f).clip(moreShape)
                        .background(Palette.primary.copy(alpha = 0.07f), moreShape).padding(horizontal = 18.dp, vertical = 10.dp)
                        .semantics(mergeDescendants = true) {},
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Column(Modifier.weight(1f)) {
                        Text(b.name(r.naming), fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Palette.primary)
                        Text(b.note, fontSize = 16.sp, color = Palette.secondary)
                    }
                    Text(r.formatted(t), fontSize = 24.sp, fontWeight = FontWeight.SemiBold, color = Palette.primary, maxLines = 1)
                }
            }
        }
    }
}

/** The words on the next-prayer line, shared by the line itself and its preview in Settings. */
fun nowLineText(state: AppState): String? {
    val now = state.now
    val r = state.resolver
    val next = r.next(now) ?: return null
    val lead = PrayerLead.of(r.current(now), next) ?: return null
    val count = Countdown.of(state, now, next)
    // The text already names the prayer after "until"; otherwise the name leads.
    val name = if (count.toNext && count.label.isNotEmpty()) "" else r.prayerName(lead.prayer, lead.time)
    return if (name.isEmpty()) count.text else "$name ${count.text}"
}

/** The calm chip: a small gold dot and one line on a soft capsule with a hairline edge. */
@Composable
fun NowLineChip(line: String, modifier: Modifier = Modifier) {
    Row(
        modifier.clip(RoundedCornerShape(50)).background(Palette.gold.copy(alpha = 0.12f))
            .border(1.dp, Palette.primary.copy(alpha = 0.08f), RoundedCornerShape(50))
            .padding(horizontal = 13.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp),
    ) {
        Spacer(Modifier.size(8.dp).clip(androidx.compose.foundation.shape.CircleShape).background(Palette.gold))
        Text(line, style = Txt.footnoteSemibold, color = Palette.primary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/**
 * The next prayer on every tab but Prayer: one quiet line in its own row above the page.
 * Tap to go back to Prayer; press and hold for Go to Prayer or Hide this line. The first time it
 * shows, a small tip says both. "Zohor 19m left to pray", "1h 05m until Asar", "Zohor in 53m".
 */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
fun NowPill(state: AppState) {
    val line = nowLineText(state) ?: return
    var menu by remember { mutableStateOf(false) }
    val tip = tr(R.string.nowLine_tip)
    val hideLabel = tr(R.string.nowLine_hide)
    fun goToPrayer() { state.update { it.copy(nowLineTipSeen = true) }; state.selectedTab = com.prayertimesasia.app.Tab.PRAYER }
    fun hide() { state.update { it.copy(nowLineTipSeen = true, showNowPill = false) } }
    Column(Modifier.fillMaxWidth().padding(top = 2.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Box {
            // The chip stays small; the touch area around it is a full 48dp tall.
            Box(
                Modifier.heightIn(min = 48.dp).clip(RoundedCornerShape(50))
                    .combinedClickable(onLongClickLabel = hideLabel, onLongClick = { menu = true }, onClick = { goToPrayer() })
                    .semantics { contentDescription = line },
                contentAlignment = Alignment.Center,
            ) { NowLineChip(line) }
            DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                DropdownMenuItem(text = { Text(tr(R.string.nowLine_goPrayer)) }, onClick = { menu = false; goToPrayer() })
                DropdownMenuItem(text = { Text(hideLabel) }, onClick = { menu = false; hide() })
                Text(
                    tr(R.string.nowLine_backIn), style = Txt.caption, color = Palette.secondary,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 6.dp).widthIn(max = 240.dp),
                )
            }
        }
        if (!state.prefs.nowLineTipSeen) {
            Text(
                tip, style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center,
                modifier = Modifier.padding(horizontal = 24.dp, vertical = 2.dp),
            )
            // One time only: once the tip has been on screen and the person moves on, it never comes back.
            DisposableEffect(Unit) { onDispose { state.update { it.copy(nowLineTipSeen = true) } } }
        }
    }
}
