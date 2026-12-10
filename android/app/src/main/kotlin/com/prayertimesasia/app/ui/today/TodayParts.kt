@file:OptIn(ExperimentalFoundationApi::class)

package com.prayertimesasia.app.ui.today

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.filled.Check
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Event
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.BrightnessMedium
import androidx.compose.material.icons.filled.DarkMode
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.LightMode
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.Whatshot
import androidx.compose.material.icons.filled.NearMe
import androidx.compose.material.icons.filled.NotificationsActive
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Place
import androidx.compose.material.icons.filled.Public
import androidx.compose.material.icons.filled.Undo
import androidx.compose.material.icons.filled.Opacity
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.ui.components.CapsuleButton
import com.prayertimesasia.app.ui.components.CircleIconButton
import com.prayertimesasia.app.ui.components.GlassCard
import com.prayertimesasia.app.ui.components.minTouch
import com.prayertimesasia.app.ui.components.outlinedCapsule
import com.prayertimesasia.app.ui.components.quietClick
import com.prayertimesasia.app.ui.theme.AppIcons
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.theme.display
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.AsrSchool
import com.prayertimesasia.core.PrayerDay
import com.prayertimesasia.core.LongDays
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.RajabDua
import com.prayertimesasia.core.RamadanContent
import java.time.Instant
import com.prayertimesasia.core.TodayStyle
import java.time.format.DateTimeFormatter
import java.util.Locale
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.R

internal fun dayLabel(offset: Int): String = when (offset) {
    0 -> "TODAY"
    1 -> "TOMORROW"
    -1 -> "YESTERDAY"
    else -> if (offset > 0) "IN $offset DAYS" else "${-offset} DAYS AGO"
}

internal fun dateText(state: AppState, day: PrayerDay, pattern: String): String =
    DateTimeFormatter.ofPattern(pattern, Locale.ENGLISH).format(day.date)

/**
 * Automatic (follows the sky) → Light → Dark, one tap each. Hidden on Colour Bands,
 * which keeps its own fixed colours, so the button would do nothing there.
 */
@Composable
fun AppearanceButton(state: AppState, background: Color = Palette.primary.copy(alpha = 0.1f)) {
    if (state.prefs.todayStyle == TodayStyle.BANDS) return
    val haptics = LocalHapticFeedback.current
    val icon = when (state.prefs.appearance) {
        Appearance.SYSTEM -> Icons.Filled.BrightnessMedium
        Appearance.LIGHT -> Icons.Filled.LightMode
        Appearance.DARK -> Icons.Filled.DarkMode
    }
    CircleIconButton(icon, "Appearance: ${state.prefs.appearance.label}", background = background) {
        val all = Appearance.entries
        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        state.update { it.copy(appearance = all[(all.indexOf(it.appearance) + 1) % all.size]) }
    }
}

/** Tap to try the next Prayer screen style; touch and hold to pick one. The choice is kept. */
@Composable
fun StyleButton(state: AppState, background: Color = Palette.primary.copy(alpha = 0.1f)) {
    val haptics = LocalHapticFeedback.current
    var menu by remember { mutableStateOf(false) }
    Box {
        Box(
            Modifier.minTouch().clip(CircleShape)
                .combinedClickable(
                    onClickLabel = "Next style",
                    onLongClickLabel = "Choose a style",
                    onLongClick = { menu = true },
                    onClick = {
                        val all = TodayStyle.looks
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        state.update { it.copy(todayStyle = all[(all.indexOf(it.todayStyle.look) + 1) % all.size]) }
                    },
                )
                .semantics { contentDescription = "Prayer screen style: ${state.prefs.todayStyle.label}" },
            contentAlignment = Alignment.Center,
        ) {
            Box(Modifier.size(34.dp).background(background, CircleShape), contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Palette, null, Modifier.size(17.dp), tint = Palette.primary)
            }
        }
        DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
            TodayStyle.looks.forEach { style ->
                DropdownMenuItem(
                    text = { Text(style.label) },
                    trailingIcon = { if (style == state.prefs.todayStyle.look) Icon(Icons.Filled.Check, null) },
                    onClick = { menu = false; state.update { it.copy(todayStyle = style) } },
                )
            }
        }
    }
}

/** The tracker's streak; tap to open the tracker (pause, month view). */
@Composable
fun StreakChip(state: AppState, background: Color = Palette.primary.copy(alpha = 0.1f)) {
    val r = state.resolver
    val excused = r.isExcused(state.now)
    val paused = state.prefs.trackerPausedSince != null
    if (!state.prefs.trackerEnabled) {
        // Tracker is off: a faint dashed circle that still opens the tracker, so a new user can find it and turn it on.
        val faint = Palette.primary.copy(alpha = 0.5f)
        val offLabel = tr(R.string.settings_trackerOn)
        Box(
            Modifier.minTouch().clip(CircleShape).clickable { state.showTracker = true }
                .semantics(mergeDescendants = true) { contentDescription = offLabel },
            contentAlignment = Alignment.Center,
        ) {
            androidx.compose.foundation.Canvas(Modifier.size(34.dp)) {
                val u = 1.dp.toPx()
                drawCircle(faint, radius = 15 * u, style = androidx.compose.ui.graphics.drawscope.Stroke(
                    width = 2 * u, pathEffect = androidx.compose.ui.graphics.PathEffect.dashPathEffect(floatArrayOf(3 * u, 5 * u), 0f)))
            }
            Icon(Icons.Filled.Check, null, Modifier.size(16.dp), tint = faint)
        }
        return
    }
    Box(
        Modifier.minTouch().clip(CircleShape).clickable { state.showTracker = true }
            .semantics(mergeDescendants = true) { contentDescription = "Prayer tracker: streak ${r.streak(state.now)} days${if (paused) ", paused" else if (excused) ", excused today" else ""}" },
        contentAlignment = Alignment.Center,
    ) {
        Row(
            Modifier.background(background, CircleShape).padding(horizontal = 10.dp, vertical = 8.dp).clearAndSetSemantics {},
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            Icon(if (paused) Icons.Filled.Pause else if (excused) Icons.Filled.Opacity else Icons.Filled.Whatshot, null, Modifier.size(16.dp), tint = Palette.primary)
            Text("${r.streak(state.now)}", style = Txt.subheadlineSemibold.copy(fontFeatureSettings = "tnum"), color = Palette.primary)
        }
    }
}

@Composable
fun MusafirButton(state: AppState, background: Color = Palette.accent.copy(alpha = 0.25f)) {
    CircleIconButton(AppIcons.journey, "Musafir: you may shorten and combine prayers", background = background) {
        state.showJourney = true
    }
}

/** Musafir, streak, appearance and style: the Prayer screen's buttons. */
@Composable
fun HeaderButtons(state: AppState, showMusafir: Boolean = true, background: Color = Palette.primary.copy(alpha = 0.1f)) {
    // Each button has a 48 dp touch area around its smaller disc, so they sit close and still look apart.
    Row(horizontalArrangement = Arrangement.spacedBy(2.dp), verticalAlignment = Alignment.CenterVertically) {
        if (showMusafir && state.prefs.musafirEnabled && state.resolver.musafirStatus(state.now)?.isTraveller == true) {
            MusafirButton(state, if (background == Palette.primary.copy(alpha = 0.1f)) Palette.accent.copy(alpha = 0.25f) else background)
        }
        WakeChip(state, background)
        StreakChip(state, background)
        AppearanceButton(state, background)
        StyleButton(state, background)
    }
}

/** "➤ Pasir Ris 🇸🇬 ⌄" - where we are; tap to change. */
/** The GPS arrow (or a pin for a chosen city). It pulses while the phone checks where it is now. */
@Composable
private fun PlaceIcon(state: AppState, size: Dp) {
    val pulse = rememberInfiniteTransition(label = "checking location")
    val fade by pulse.animateFloat(1f, 0.3f, infiniteRepeatable(tween(700), RepeatMode.Reverse), label = "alpha")
    val alpha = if (state.isCheckingLocation) fade else 1f
    Icon(if (state.prefs.useGPS) Icons.Filled.NearMe else Icons.Filled.Place, null, Modifier.size(size).alpha(alpha), tint = Palette.primary)
}

@Composable
fun PlaceChip(state: AppState, onClick: () -> Unit, big: Boolean = false, outlined: Boolean = true) {
    val place = state.resolver.activePlace
    Row(
        Modifier
            .then(if (outlined) Modifier.outlinedCapsule(Palette.accent.copy(alpha = 0.7f)) else Modifier.clip(CircleShape))
            .clickable(onClickLabel = "Change location", onClick = onClick)
            .padding(horizontal = if (big) 0.dp else 10.dp, vertical = if (big) 0.dp else 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        PlaceIcon(state, if (big) 15.dp else 12.dp)
        Text(place?.name ?: "Choose a place", style = if (big) Txt.title3.copy(fontWeight = FontWeight.Bold) else Txt.subheadlineSemibold,
            color = Palette.primary, maxLines = 1)
        if (place != null && place.isInAsia) Text(place.profile.flag, fontSize = if (big) 18.sp else 14.sp)
        Icon(Icons.Filled.KeyboardArrowDown, null, Modifier.size(16.dp), tint = Palette.primary.copy(alpha = 0.6f))
    }
}

/** "TODAY | ➤ Pasir Ris 🇸🇬" - which day and where, in one centred chip. */
@Composable
fun DayPlaceChip(state: AppState, offset: Int, onClick: () -> Unit) {
    val place = state.resolver.activePlace
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        Row(
            Modifier.outlinedCapsule(Palette.sunArc.copy(alpha = 0.7f), Palette.primary.copy(alpha = 0.06f))
                .clickable(onClickLabel = "Change location", onClick = onClick)
                .padding(horizontal = 14.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(dayLabel(offset), style = Txt.captionSemibold.copy(fontWeight = FontWeight.ExtraBold, letterSpacing = 0.5.sp), color = Palette.primary)
            Box(Modifier.width(1.dp).height(12.dp).background(Palette.primary.copy(alpha = 0.3f)))
            PlaceIcon(state, 12.dp)
            Text(place?.name ?: "Choose a place", style = Txt.subheadlineSemibold, color = Palette.primary, maxLines = 1)
            if (place != null && place.isInAsia) Text(place.profile.flag, fontSize = 14.sp)
            Icon(Icons.Filled.KeyboardArrowDown, null, Modifier.size(16.dp), tint = Palette.primary.copy(alpha = 0.6f))
        }
    }
}

/** One tap to be told when each prayer begins (all five, at the exact time). */
@Composable
fun AlertsPrompt(state: AppState) {
    Row(
        Modifier.fillMaxWidth().clip(CircleShape).background(Palette.primary.copy(alpha = 0.08f), CircleShape)
            .border(1.dp, Palette.primary.copy(alpha = 0.1f), CircleShape)
            .padding(start = 14.dp, end = 8.dp, top = 8.dp, bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Icon(Icons.Filled.NotificationsActive, null, Modifier.size(20.dp), tint = Palette.sunArc)
        Text(tr(R.string.today_alertPrompt), style = Txt.subheadlineSemibold, color = Palette.primary,
            maxLines = 2, modifier = Modifier.weight(1f))
        Text(tr(R.string.common_turnOn), style = Txt.subheadline.copy(fontWeight = FontWeight.Bold), color = Color.Black.copy(alpha = 0.8f),
            modifier = Modifier.clip(CircleShape).background(Palette.sunArc).clickable {
                state.enableAlerts(com.prayertimesasia.core.Prayer.obligatory.toSet())
            }.padding(horizontal = 14.dp, vertical = 8.dp))
        Box(Modifier.size(24.dp).clip(CircleShape).clickable(onClickLabel = "Not now") {
            state.update { it.copy(alertsPromptDismissed = true) }
        }, contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.Close, "Not now", Modifier.size(14.dp), tint = Palette.primary.copy(alpha = 0.6f))
        }
    }
}

@Composable
fun ShowMoreButton(state: AppState, modifier: Modifier = Modifier) {
    val more = state.prefs.showMore
    Box(modifier, contentAlignment = Alignment.Center) {
        CapsuleButton(
            if (more) "SHOW LESS" else "SHOW MORE",
            trailing = if (more) Icons.Filled.KeyboardArrowUp else Icons.Filled.KeyboardArrowDown,
        ) { state.update { it.copy(showMore = !it.showMore) } }
    }
}

/** "‹ TODAY / Sun 25 Oct / 14 Jamadilawal 1448 ›" with ‹ › to move between days (Side Dial). */
@Composable
fun DateBlock(state: AppState, shown: PrayerDay, offset: Int, onOffset: (Int) -> Unit, onCalendar: () -> Unit) {
    val r = state.resolver
    // The arrows have full 48 dp touch areas laid over the edges of the date, so the date
    // keeps the room it had and nothing is cut off next to the dial.
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterStart) {
        // The arrows are drawn on top: the middle of the date opens the calendar, its two ends
        // change the day. (With the date on top, the arrows were left only 24 dp to tap.)
        Column(Modifier.padding(horizontal = 24.dp).quietClick { if (offset == 0) onCalendar() else onOffset(0) }) {
            Text(dayLabel(offset), style = Txt.caption2Heavy.copy(letterSpacing = 0.5.sp), color = Palette.accentText)
            Text(dateText(state, shown, "EEE d MMM"), style = Txt.headline, color = Palette.primary, maxLines = 1)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(r.hijri(shown.time(com.prayertimesasia.core.Prayer.DHUHR)), style = Txt.caption, color = Palette.secondary, maxLines = 1)
                Icon(Icons.Filled.Event, null, Modifier.size(11.dp), tint = Palette.secondary)
            }
        }
        Box(Modifier.align(Alignment.CenterStart).size(48.dp).quietClick { onOffset(offset - 1) }, contentAlignment = Alignment.CenterStart) {
            Icon(Icons.Filled.ChevronLeft, "Previous day", Modifier.size(22.dp), tint = Palette.primary.copy(alpha = 0.6f))
        }
        Box(Modifier.align(Alignment.CenterEnd).size(48.dp).quietClick { onOffset(offset + 1) }, contentAlignment = Alignment.CenterEnd) {
            Icon(Icons.Filled.ChevronRight, "Next day", Modifier.size(22.dp), tint = Palette.primary.copy(alpha = 0.6f))
        }
    }
}

/** "TODAY / Sunday 25 October / 14 Jamadilawal 1448" above the hero dial. */
@Composable
fun DateHeader(state: AppState, shown: PrayerDay, offset: Int, onOffset: (Int) -> Unit, onCalendar: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().quietClick { if (offset == 0) onCalendar() else onOffset(0) },
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(3.dp),
    ) {
        Text(dayLabel(offset), style = Txt.captionSemibold.copy(fontWeight = FontWeight.ExtraBold, letterSpacing = 0.8.sp), color = Palette.accentText)
        Text(dateText(state, shown, "EEEE d MMMM"), style = display(26.sp, FontWeight.Bold), color = Palette.primary, maxLines = 1)
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(state.resolver.hijri(shown.time(com.prayertimesasia.core.Prayer.DHUHR)), style = Txt.subheadline, color = Palette.secondary)
            Icon(if (offset == 0) Icons.Filled.Event else Icons.Filled.Undo, null, Modifier.size(14.dp), tint = Palette.secondary)
        }
    }
}

/** ‹ the source of these times › (Day Dial). */
@Composable
fun DayRow(state: AppState, shown: PrayerDay, offset: Int, onOffset: (Int) -> Unit, onSource: () -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        CircleIconButton(Icons.Filled.ChevronLeft, "Previous day", size = 36.dp, background = Palette.primary.copy(alpha = 0.08f)) { onOffset(offset - 1) }
        Spacer(Modifier.weight(1f))
        SourceBadge(state, shown, onClick = onSource)
        Spacer(Modifier.weight(1f))
        CircleIconButton(Icons.Filled.ChevronRight, "Next day", size = 36.dp, background = Palette.primary.copy(alpha = 0.08f)) { onOffset(offset + 1) }
    }
}

/** "‹  Sunday 25 October / 14 Jamadilawal 1448  ›" (Sun Path and Centre Dial). */
@Composable
fun DayNavigator(state: AppState, shown: PrayerDay, offset: Int, onOffset: (Int) -> Unit, onCalendar: () -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Filled.ChevronLeft, "Previous day", Modifier.size(48.dp).quietClick { onOffset(offset - 1) }.padding(12.dp),
            tint = Palette.primary.copy(alpha = 0.6f))
        Column(Modifier.weight(1f).quietClick { if (offset == 0) onCalendar() else onOffset(0) }, horizontalAlignment = Alignment.CenterHorizontally) {
            Text(dateText(state, shown, "EEEE d MMMM"), style = Txt.title3, color = Palette.primary, maxLines = 1)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(state.resolver.hijri(shown.time(com.prayertimesasia.core.Prayer.DHUHR)), style = Txt.subheadline, color = Palette.secondary)
                Icon(Icons.Filled.Event, null, Modifier.size(12.dp), tint = Palette.secondary)
            }
        }
        Icon(Icons.Filled.ChevronRight, "Next day", Modifier.size(48.dp).quietClick { onOffset(offset + 1) }.padding(12.dp),
            tint = Palette.primary.copy(alpha = 0.6f))
    }
}

/** Shown when a trip starts. Closing it tucks it away as the luggage button with the others. */
@Composable
fun MusafirChip(state: AppState) {
    Row(
        Modifier.fillMaxWidth().clip(CircleShape).background(Palette.primary.copy(alpha = 0.12f)),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            Modifier.weight(1f).heightIn(min = 48.dp).clickable { state.showJourney = true }.padding(start = 16.dp, top = 12.dp, bottom = 12.dp, end = 4.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(AppIcons.journey, null, Modifier.size(18.dp), tint = Palette.primary)
            Text(tr(R.string.today_musafirLine), style = Txt.subheadlineSemibold, color = Palette.primary, modifier = Modifier.weight(1f), maxLines = 1)
            Icon(Icons.Filled.ChevronRight, null, Modifier.size(16.dp), tint = Palette.primary)
        }
        Box(
            Modifier.padding(end = 2.dp).size(48.dp).clip(CircleShape)
                .clickable(onClickLabel = "Hide, keep the luggage button at the top") { state.update { it.copy(musafirChipDismissed = true) } },
            contentAlignment = Alignment.Center,
        ) {
            Icon(Icons.Filled.Close, "Hide, keep the luggage button at the top",
                Modifier.size(30.dp).background(Palette.primary.copy(alpha = 0.1f), CircleShape).padding(7.dp), tint = Palette.primary)
        }
    }
}

/** Welcome to a new country: what switched, and the travel choices. */
/** Far from the equator in summer: why Fajr and Isha look unusual. Once per place and summer, closable. */
@Composable
fun LongDaysNote(state: AppState, now: Instant) {
    val r = state.resolver
    val key = r.longDaysNote(now) ?: return
    val w = LongDays.words(r.appLang)
    GlassCard {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Icon(Icons.Filled.LightMode, null, Modifier.size(26.dp), tint = Palette.accent)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(w.title, style = Txt.headline, color = Palette.primary)
                Text(w.body(Prayer.FAJR.name(r.naming), Prayer.ISHA.name(r.naming)), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
            }
            Icon(Icons.Filled.Close, w.close, Modifier.size(48.dp).clip(CircleShape)
                .clickable { state.update { p -> p.copy(longDaysClosed = (p.longDaysClosed - key + key).takeLast(30)) } }.padding(16.dp), tint = Palette.primary)
        }
    }
}

/** 1 Rajab only: the dua many Muslims make, closable. */
@Composable
fun RajabNote(state: AppState, now: Instant) {
    val r = state.resolver
    val key = r.rajabNote(now) ?: return
    val w = RajabDua.words(r.appLang)
    GlassCard {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(w.title, style = Txt.headline, color = Palette.primary)
                Text(RajabDua.ARABIC, fontSize = 24.sp, lineHeight = 40.sp, textAlign = TextAlign.Center, color = Palette.primary)
                Text(w.meaning, style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.9f), textAlign = TextAlign.Center)
                Text(w.weak, style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center)
            }
            Icon(Icons.Filled.Close, w.close, Modifier.size(48.dp).clip(CircleShape)
                .clickable { state.update { p -> p.copy(longDaysClosed = (p.longDaysClosed - key + key).takeLast(30)) } }.padding(16.dp), tint = Palette.primary)
        }
    }
}

/** "New here? Take the quick tour": a small nudge on the first 3 days, never forced. */
@Composable
fun TourTip(state: AppState) {
    if (!state.tourTipDue) return
    LaunchedEffect(Unit) { state.countTourTip() }
    GlassCard {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Icon(Icons.Filled.Lightbulb, null, Modifier.size(26.dp), tint = Palette.accent)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(tr(R.string.tour_tipTitle), style = Txt.headline, color = Palette.primary)
                Text(tr(R.string.tour_tipSub), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
                Box(Modifier.padding(top = 6.dp).heightIn(min = 48.dp).clip(CircleShape).background(Palette.accent)
                    .clickable { state.showTourRequest = true }.padding(horizontal = 18.dp),
                    contentAlignment = Alignment.Center) {
                    Text(tr(R.string.tour_tipGo), style = Txt.subheadlineSemibold, color = Color.Black.copy(alpha = 0.85f))
                }
            }
            Icon(Icons.Filled.Close, tr(R.string.tour_tipClose), Modifier.size(48.dp).clip(CircleShape)
                .clickable { state.closeTourTip() }.padding(16.dp), tint = Palette.primary)
        }
    }
}

/** A method pinned in Settings and used in another country: say whose times these are. */
@Composable
fun SourceAwayNote(state: AppState) {
    val r = state.resolver
    val key = r.sourceAwayKey() ?: return
    val away = r.awayFromSourceCountry ?: return
    val country = away.name
    val dismiss = tr(R.string.common_dismiss)
    GlassCard {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Icon(Icons.Filled.Public, null, Modifier.size(26.dp), tint = Palette.accent)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(tr(R.string.travel_sourceTitle, "country" to country), style = Txt.headline, color = Palette.primary)
                Text(tr(R.string.travel_sourceBody, "method" to r.method.name, "country" to country), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
                Box(Modifier.padding(top = 6.dp).heightIn(min = 48.dp).clip(CircleShape).background(Palette.accent)
                    .clickable { state.update { p -> p.copy(methodOverrideId = null) } }.padding(horizontal = 18.dp),
                    contentAlignment = Alignment.Center) {
                    Text(tr(R.string.travel_sourceFollow), style = Txt.subheadlineSemibold, color = Color.Black.copy(alpha = 0.85f))
                }
            }
            Icon(Icons.Filled.Close, dismiss, Modifier.size(48.dp).clip(CircleShape)
                .clickable { state.update { p -> p.copy(sourceAwayClosed = (p.sourceAwayClosed - key + key).takeLast(30)) } }.padding(16.dp), tint = Palette.primary)
        }
    }
}

/** Selangor's nine district timetables from 1 January 2027, before the new zone codes are in the app. */
@Composable
fun SelangorNote(state: AppState, now: Instant) {
    val r = state.resolver
    if (!r.selangorNotice(now) || "selangor2027" in state.prefs.sourceAwayClosed) return
    val dismiss = tr(R.string.common_dismiss)
    GlassCard {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Icon(Icons.Filled.Place, null, Modifier.size(26.dp), tint = Palette.accent)
            Text(tr(R.string.source_selangor2027), Modifier.weight(1f), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
            Icon(Icons.Filled.Close, dismiss, Modifier.size(48.dp).clip(CircleShape)
                .clickable { state.update { p -> p.copy(sourceAwayClosed = (p.sourceAwayClosed - "selangor2027" + "selangor2027").takeLast(30)) } }.padding(16.dp), tint = Palette.primary)
        }
    }
}

/**
 * The quiet "You are now in ... Times updated." line (fades after about 10 seconds, tap opens the Location
 * card). The "Date looks a day off?" fix lives in the Calendar sheet.
 */
@Composable
fun WrongPlaceLines(state: AppState) {
    var showPlaces by remember { mutableStateOf(false) }
    val city = state.cityNotice
    if (city != null) {
        androidx.compose.runtime.LaunchedEffect(city) {
            kotlinx.coroutines.delay(10_000)
            if (state.cityNotice == city) state.dismissCityNotice()
        }
        Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Palette.primary.copy(alpha = 0.07f)).padding(start = 14.dp),
            verticalAlignment = Alignment.CenterVertically) {
            Text(tr(R.string.places_nowIn, "place" to city), style = Txt.footnote, color = Palette.secondary,
                modifier = Modifier.weight(1f).heightIn(min = 48.dp).clickable { state.dismissCityNotice(); showPlaces = true }
                    .padding(vertical = 14.dp))
            Icon(Icons.Filled.Close, tr(R.string.common_dismiss), Modifier.size(48.dp).clip(CircleShape)
                .clickable { state.dismissCityNotice() }.padding(16.dp), tint = Palette.secondary)
        }
    }
    if (showPlaces) AppSheet(onDismiss = { showPlaces = false }) { PlacesSheetContent(state, onDone = { showPlaces = false }) }
}

@Composable
fun ArrivalCard(state: AppState) {
    val r = state.resolver
    val profile = r.profile
    var asrMenu by remember { mutableStateOf(false) }
    val switchColors = SwitchDefaults.colors(checkedTrackColor = Palette.accent, checkedThumbColor = Color.White)
    GlassCard {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(profile.flag.ifEmpty { "🌏" }, fontSize = 34.sp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(if (profile.code.isEmpty()) "Welcome" else "Welcome to ${profile.name}", style = Txt.headline, color = Palette.primary)
                Text(
                    if (r.isMethodAutomatic) "Switched to ${r.method.name} (${r.method.parameterSummary}), local time. Works offline."
                    else "Local time applied. You've pinned ${r.method.shortName} in Settings.",
                    style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f),
                )
                Text(r.sourceShort, style = Txt.caption, color = Palette.primary.copy(alpha = 0.75f))
            }
            Icon(Icons.Filled.Close, "Dismiss", Modifier.size(48.dp).clip(CircleShape)
                .clickable { state.update { it.copy(arrivalBannerDismissed = true) } }.padding(16.dp), tint = Palette.primary)
        }
        HorizontalDivider(Modifier.padding(vertical = 8.dp), color = Palette.primary.copy(alpha = 0.25f))
        Row(Modifier.heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(tr(R.string.today_switchAuto), style = Txt.subheadlineSemibold, color = Palette.primary)
                Text(tr(R.string.today_switchAutoSub), style = Txt.caption, color = Palette.primary.copy(alpha = 0.75f))
            }
            Switch(r.isMethodAutomatic, onCheckedChange = { auto ->
                val id = r.method.id
                state.update { it.copy(methodOverrideId = if (auto) null else id) }
            }, colors = switchColors)
        }
        val home = state.prefs.home?.countryCode
        if (home != null && home != profile.code) {
            Row(Modifier.padding(top = 6.dp).heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(tr(R.string.settings_musafir), style = Txt.subheadlineSemibold, color = Palette.primary)
                    Text(tr(R.string.today_musafirSub), style = Txt.caption, color = Palette.primary.copy(alpha = 0.75f))
                }
                Switch(state.prefs.musafirEnabled, onCheckedChange = { on -> state.update { it.copy(musafirEnabled = on) } }, colors = switchColors)
            }
            if (state.prefs.musafirEnabled && !state.prefs.homeConfirmed) {
                Box(Modifier.padding(top = 6.dp)) { com.prayertimesasia.app.ui.journey.HomeQuestionCard(state) }
            }
        }
        Row(Modifier.padding(top = 6.dp).heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(tr(R.string.settings_asr), style = Txt.subheadlineSemibold, color = Palette.primary, modifier = Modifier.weight(1f))
            Box {
                Text(
                    (if (r.asrSchool == AsrSchool.HANAFI) "Later Asr (Hanafi)" else "Earlier Asr (Shafi'i)") + "  ▾",
                    style = Txt.subheadline, color = Palette.primary, textAlign = TextAlign.End,
                    modifier = Modifier.clickable { asrMenu = true },
                )
                DropdownMenu(expanded = asrMenu, onDismissRequest = { asrMenu = false }) {
                    DropdownMenuItem(text = { Text("Automatic (${profile.asr.label})") },
                        onClick = { asrMenu = false; state.update { it.copy(asrOverride = null) } })
                    AsrSchool.entries.forEach { school ->
                        DropdownMenuItem(text = { Text(school.label) }, onClick = { asrMenu = false; state.update { it.copy(asrOverride = school) } })
                    }
                }
            }
        }
    }
}
