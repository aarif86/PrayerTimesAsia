package com.prayertimesasia.app.ui.today

import java.time.ZonedDateTime
import com.prayertimesasia.core.MoonSighting
import com.prayertimesasia.app.alarms.MoonWatch
import androidx.compose.ui.platform.LocalContext
import androidx.compose.material.icons.filled.ExpandMore
import androidx.compose.material.icons.filled.ExpandLess
import androidx.compose.material3.ExperimentalMaterial3Api
import com.prayertimesasia.app.ui.theme.LocalLook

import com.prayertimesasia.core.HadithId
import com.prayertimesasia.app.ui.components.HadithView
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.MyLocation
import androidx.compose.material.icons.filled.Undo
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import com.prayertimesasia.core.restQuietAt
import androidx.compose.ui.layout.layout
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.filled.Brightness2
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import com.prayertimesasia.core.AlertChoice
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.ui.components.CapsuleButton
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.quietClick
import com.prayertimesasia.app.ui.makers.MakersCard
import com.prayertimesasia.app.ui.theme.BandsPalette
import com.prayertimesasia.app.ui.theme.LivingSkyBackground
import com.prayertimesasia.app.ui.theme.LocalSkyScheme
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.SkyColors
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.theme.display
import com.prayertimesasia.app.ui.theme.textTint
import com.prayertimesasia.app.ui.theme.tint
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.CommunityCard
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.PrayerLead
import com.prayertimesasia.core.Season
import java.time.Duration
import java.time.LocalDate
import com.prayertimesasia.core.PrayerDay
import com.prayertimesasia.core.TodayStyle
import com.prayertimesasia.core.secondsSince
import kotlinx.coroutines.delay
import java.time.Instant
import com.prayertimesasia.app.ui.makers.ReviewLine
import com.prayertimesasia.app.ui.makers.TellUsLine
import com.prayertimesasia.core.Reviews
import com.prayertimesasia.app.ui.makers.StarBoxAsker
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.R

/** Everything one frame of the Prayer screen needs. */
class TodayFrame(
    val state: AppState,
    val now: Instant,
    val day: PrayerDay,
    val shown: PrayerDay,
    val offset: Int,
    val current: Pair<Prayer, Instant>?,
    val next: Pair<Prayer, Instant>?,
    val tomorrowFajr: Instant,
    val shownNextFajr: Instant,
) {
    val isToday get() = offset == 0
    /** Little surprise: in Ramadan, for 20 minutes after Maghrib, the dial glows warm (off with the Settings switch). */
    val iftarWarm: Boolean get() {
        val c = current ?: return false
        return state.prefs.littleSurprises && isToday && c.first == Prayer.MAGHRIB &&
            java.time.Duration.between(c.second, now).toMinutes() < 20 && !now.isBefore(c.second) &&
            state.resolver.season(now).phase == com.prayertimesasia.core.Season.Phase.RAMADAN
    }
    /** Marked NOW in lists and bands: null between Syuruk and Zohor, when no prayer is open. */
    val currentPrayer get() = if (isToday) PrayerLead.open(current)?.first else null
    /** Leads the dial and status line: the open prayer, or from Syuruk the next one. */
    val lead get() = PrayerLead.of(current, next)
    val nextForList get() = if (isToday) next else null
    fun name(p: Prayer, t: Instant) = state.resolver.prayerName(p, t)
}

/**
 * The prayer times are the product: a small "where we are now" line, the day's
 * times large and colour-coded, AM/PM never wrapping. Five styles share it.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TodayScreen(state: AppState, openPlaces: () -> Unit, openCalendar: () -> Unit, openSanad: (PrayerDay) -> Unit) {
    val now = state.now
    val r = state.resolver
    val day = r.day(now)
    var offset by rememberSaveable { mutableIntStateOf(0) }
    LaunchedEffect(state.showDayRequest) {
        state.showDayRequest?.let { offset = it; state.showDayRequest = null }
    }
    if (day == null) {
        NoPlace(state, openPlaces)
        return
    }
    val shown = if (offset == 0) day else r.day(now, offset) ?: day
    val f = TodayFrame(
        state, now, day, shown, offset, r.current(now), r.next(now),
        tomorrowFajr = r.day(now, 1)?.time(Prayer.FAJR) ?: day.time(Prayer.FAJR).plusSeconds(86_400),
        shownNextFajr = r.day(shown.time(Prayer.DHUHR).plusSeconds(86_400))?.time(Prayer.FAJR) ?: shown.time(Prayer.FAJR).plusSeconds(86_400),
    )
    val setOffset: (Int) -> Unit = { offset = it }
    StarBoxAsker(state, f.current?.second, f.next?.second)
    val style = state.prefs.todayStyle.look

    Box(Modifier.fillMaxSize()) {
        // No page background of our own here: Root draws the same sky or flat page edge to edge behind the
        // column. A second one inside the column showed as a hard seam (and a doubled sun) on an unfolded Fold.
        var pulling by remember { mutableStateOf(false) }
        androidx.compose.material3.pulltorefresh.PullToRefreshBox(
            isRefreshing = pulling,
            onRefresh = { pulling = true; state.recheckLocation() },
        ) { V12Page(f, setOffset, openPlaces, openCalendar, openSanad) }
        // The little spinner only needs to show that the pull was heard.
        LaunchedEffect(pulling) { if (pulling) { delay(1200); pulling = false } }
        StyleToast(state)
        RestLine(state, Modifier.align(Alignment.BottomCenter))
        BellNoteBar(state, Modifier.align(Alignment.BottomCenter))
    }
}

/**
 * After a bell tap on a prayer row: "Asar is now an alarm. It rings even on silent." with Undo,
 * for about 4 seconds at the bottom of the screen. Read out when it appears.
 */
@Composable
private fun BellNoteBar(state: AppState, modifier: Modifier) {
    val note = state.bellNote ?: return
    LaunchedEffect(note) {
        delay(4000)
        if (state.bellNote === note) state.bellNote = null
    }
    val name = state.resolver.prayerName(note.prayer, Instant.now())
    val line = tr(when (note.choice) {
        AlertChoice.OFF -> R.string.alerts_nowOff
        AlertChoice.NOTIFY -> R.string.alerts_nowNotify
        AlertChoice.ALARM -> R.string.alerts_nowAlarm
        AlertChoice.AZAN -> R.string.alerts_nowAzan
    }, "name" to name)
    Row(
        modifier.padding(16.dp).fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.materialStrong)
            .padding(start = 16.dp, end = 6.dp, top = 4.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(line, style = Txt.subheadlineSemibold, color = Palette.primary,
            modifier = Modifier.weight(1f).padding(vertical = 8.dp).semantics { liveRegion = LiveRegionMode.Polite })
        Box(
            Modifier.heightIn(min = 48.dp).clip(RoundedCornerShape(10.dp)).clickable { state.undoBell(note) }
                .semantics { role = Role.Button }.padding(horizontal = 12.dp),
            contentAlignment = Alignment.Center,
        ) {
            Text(tr(R.string.common_undo), style = Txt.subheadlineSemibold, color = Palette.sunArc)
        }
    }
}

/** One plain line only while resting, and once, the day rest days end, a welcome back card. Neither shows to anyone who has hidden rest days. */
@Composable
private fun RestLine(state: AppState, modifier: Modifier) {
    val p = state.prefs
    if (p.restDaysHidden) return
    val today = state.resolver.trackerToday(state.now)
    androidx.compose.foundation.layout.Column(modifier.padding(horizontal = Dims.gutter, vertical = 12.dp),
        verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(8.dp),
        horizontalAlignment = Alignment.CenterHorizontally) {
        if (p.restEndedAt == today && p.trackerPausedSince == null) {
            // The wording needs a scholar's read before release.
            androidx.compose.foundation.layout.Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.primary.copy(alpha = 0.12f)).padding(14.dp),
                verticalArrangement = androidx.compose.foundation.layout.Arrangement.spacedBy(8.dp),
                horizontalAlignment = Alignment.CenterHorizontally) {
                Text(com.prayertimesasia.app.ui.components.tr(R.string.tracker_endedTitle), style = Txt.headline, color = Palette.primary)
                Text(com.prayertimesasia.app.ui.components.tr(R.string.tracker_endedBody), style = Txt.footnote, color = Palette.primary,
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                Text(com.prayertimesasia.app.ui.components.tr(R.string.tracker_endedDone), style = Txt.subheadlineSemibold, color = Palette.accent,
                    modifier = Modifier.clickable { state.update { it.copy(restEndedAt = null) } }.padding(12.dp))
            }
        }
        if (p.trackerPausedSince != null) {
            val quiet = p.restQuietAt(state.resolver.trackerToday(state.now))
            Text(
                com.prayertimesasia.app.ui.components.tr(if (quiet) R.string.tracker_restLineQuiet else R.string.tracker_restLine),
                style = Txt.footnote, color = Palette.primary, textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                modifier = Modifier.clip(androidx.compose.foundation.shape.CircleShape).background(Palette.primary.copy(alpha = 0.12f))
                    .padding(horizontal = 14.dp, vertical = 8.dp),
            )
        }
    }
}

/** The new style's (or appearance's) name, shown for a moment after switching. */
@Composable
private fun StyleToast(state: AppState) {
    var toast by remember { mutableStateOf<String?>(null) }
    var first by remember { mutableStateOf(true) }
    val style = state.prefs.todayStyle
    val appearance = state.prefs.appearance
    val fajrSet = state.fajrSetCount
    val fajrLine = tr(R.string.alerts_fajrSet, "name" to Prayer.FAJR.name(state.resolver.naming))
    // Only a new switch-on speaks, not the screen coming back with the count already above zero.
    var fajrSeen by remember { mutableStateOf(fajrSet) }
    LaunchedEffect(fajrSet) {
        if (fajrSet == fajrSeen) return@LaunchedEffect
        fajrSeen = fajrSet
        // A bell tap on Subuh already says what it did in the note at the bottom, so one note is enough.
        if (state.bellNote?.prayer == Prayer.FAJR) return@LaunchedEffect
        toast = fajrLine
        delay(2200)
        if (toast == fajrLine) toast = null
    }
    LaunchedEffect(style) {
        if (first) return@LaunchedEffect
        toast = style.label
        delay(1400)
        if (toast == style.label) toast = null
    }
    LaunchedEffect(appearance) {
        if (first) { first = false; return@LaunchedEffect }
        val label = if (appearance == Appearance.SYSTEM) "Automatic: follows the sky" else appearance.label
        toast = label
        delay(1400)
        if (toast == label) toast = null
    }
    Box(Modifier.fillMaxWidth().padding(top = 52.dp), contentAlignment = Alignment.TopCenter) {
        AnimatedVisibility(toast != null, enter = fadeIn(), exit = fadeOut()) {
            Text(toast ?: "", style = Txt.subheadlineSemibold, color = Palette.primary,
                modifier = Modifier.clip(CircleShape).background(Palette.materialStrong).padding(horizontal = 16.dp, vertical = 8.dp))
        }
    }
}

/** Swipe left or right to move a day. */
fun Modifier.daySwipe(offset: Int, onOffset: (Int) -> Unit): Modifier = pointerInput(offset) {
    var total = 0f
    detectHorizontalDragGestures(
        onDragStart = { total = 0f },
        onDragEnd = { if (kotlin.math.abs(total) > 30.dp.toPx()) onOffset(if (total < 0) offset + 1 else offset - 1) },
    ) { _, dx -> total += dx }
}

@Composable
internal fun ColumnScope.Prompts(f: TodayFrame, hadith: Boolean = false) {
    val p = f.state.prefs
    // One first-run card at a time: alerts, then arrival, then the tour tip.
    val alertsDue = !p.notificationsEnabled && !p.alertsPromptDismissed
    val arrivalDue = !alertsDue && !p.arrivalBannerDismissed
    if (alertsDue) AlertsPrompt(f.state)
    // Before Subuh and before Asar: the hadith of the two cool prayers. Today only, and only on the list pages.
    val next = f.next?.first
    if (hadith && f.isToday && (next == Prayer.FAJR || next == Prayer.ASR)) {
        HadithView(f.state, HadithId.COOL_PRAYERS, tag = "Before ${next!!.name(f.state.resolver.naming)}")
    }
    if (arrivalDue) ArrivalCard(f.state)
    WrongPlaceLines(f.state)
    com.prayertimesasia.app.ui.qibla.KaabaAskCard(f.state)
    if (f.offset == 0 && !alertsDue && p.arrivalBannerDismissed) TourTip(f.state)
    if (f.offset == 0) TodayNotes(f)
}

/** The notes that can sit above the times, most pressing first. */
private enum class TodayNote { MOON, RAJAB, SEASON_RAMADAN, SOURCE_AWAY, SELANGOR, LONG_DAYS, SEASON, JUMUAH, QADR }

@Composable
private fun todayNotes(f: TodayFrame): List<TodayNote> {
    val r = f.state.resolver
    val context = LocalContext.current
    val phase = r.season(f.now).phase
    val zoned = ZonedDateTime.ofInstant(f.state.now, r.zone)
    val invite = MoonSighting.invite(f.state.directories.calendar, r.activePlace?.countryCode, zoned)
    return buildList {
        if (invite != null && !MoonWatch.isHandled(context, invite)) add(TodayNote.MOON)
        // 1 Rajab only: the dua note comes first.
        if (r.rajabNote(f.now) != null) add(TodayNote.RAJAB)
        // In Ramadan the fasting card comes before every other note.
        if (phase == Season.Phase.RAMADAN) add(TodayNote.SEASON_RAMADAN)
        if (r.sourceAwayKey() != null && r.awayFromSourceCountry != null) add(TodayNote.SOURCE_AWAY)
        if (r.selangorNotice(f.now) && "selangor2027" !in f.state.prefs.sourceAwayClosed) add(TodayNote.SELANGOR)
        if (r.longDaysNote(f.now) != null) add(TodayNote.LONG_DAYS)
        if (phase != Season.Phase.NONE && phase != Season.Phase.RAMADAN) add(TodayNote.SEASON)
        // Little surprises: a quiet line on Fridays, and on the odd nights of the last ten of Ramadan.
        if (f.state.prefs.littleSurprises) {
            if (r.isFriday(f.now) && f.now < jumuahLineEnds(f.state, f.day)) add(TodayNote.JUMUAH)
            if (r.season(f.now).oddNight) add(TodayNote.QADR)
        }
    }
}

@Composable
private fun TodayNoteView(f: TodayFrame, note: TodayNote) {
    when (note) {
        TodayNote.MOON -> MoonInviteCard(f.state)
        TodayNote.RAJAB -> RajabNote(f.state, f.now)
        TodayNote.SEASON_RAMADAN, TodayNote.SEASON -> SeasonCard(f.state, f.now)
        TodayNote.SOURCE_AWAY -> SourceAwayNote(f.state)
        TodayNote.SELANGOR -> SelangorNote(f.state, f.now)
        TodayNote.LONG_DAYS -> LongDaysNote(f.state, f.now)
        TodayNote.JUMUAH -> QuietLine(tr(R.string.today_jumuahLine))
        TodayNote.QADR -> QuietLine(tr(R.string.today_qadrLine))
    }
}

/** At most one note shows above the times; the rest wait behind "About these times", which opens them in place. */
@Composable
private fun TodayNotes(f: TodayFrame) {
    val notes = todayNotes(f)
    val first = notes.firstOrNull() ?: return
    var open by rememberSaveable { mutableStateOf(false) }
    TodayNoteView(f, first)
    if (notes.size > 1) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable { open = !open }.padding(horizontal = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(tr(R.string.today_aboutTimes), Modifier.weight(1f), style = Txt.subheadline, color = Palette.accent,
                fontWeight = FontWeight.SemiBold)
            Text("${notes.size - 1}", style = Txt.subheadline, color = Palette.accent.copy(alpha = 0.7f))
            Icon(if (open) Icons.Filled.ExpandLess else Icons.Filled.ExpandMore, null, tint = Palette.accent)
        }
        if (open) notes.drop(1).forEach { TodayNoteView(f, it) }
    }
}

@Composable
private fun QuietLine(text: String) {
    Text(text, style = Txt.footnote, color = Palette.accent, textAlign = TextAlign.Center,
        modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp))
}

/** Today's one community card, below the times and only with Show more open (docs/community-cards.md). */
@Composable
internal fun Makers(f: TodayFrame) {
    if (f.offset == 0) ReviewLine(f.state, f.now, f.current?.second, f.next?.second)
    TellUsLine(f.state, Reviews.NoteKind.TIME)
    if (!f.state.prefs.showOffers || !f.state.prefs.showMore) return
    val r = f.state.resolver
    // Never in the half hour before Berbuka in Ramadan.
    val next = f.next
    if (next != null && next.first == Prayer.MAGHRIB && Duration.between(f.now, next.second).toMinutes() < 30 &&
        r.season(f.now).phase == Season.Phase.RAMADAN) return
    val card = CommunityCard.ofTheDay(f.state.offerCountry, f.now.atZone(r.zone).toLocalDate()) ?: return
    MakersCard(card, "prayer", compact = true, state = f.state)
}

/**
 * Lays out [top], the list and [bottom] to fill the screen when they fit - the
 * rows stretch so the day breathes - and scrolls when they don't (small phones,
 * Show more open), like the iOS ViewThatFits.
 */
@Composable
private fun FillOrScroll(
    f: TodayFrame,
    setOffset: (Int) -> Unit,
    spacing: Dp,
    top: @Composable ColumnScope.() -> Unit,
    bottom: @Composable ColumnScope.() -> Unit,
    contentPadding: PaddingValues = PaddingValues(start = Dims.gutter, end = Dims.gutter, top = 4.dp, bottom = 8.dp),
) {
    val density = LocalDensity.current
    var topH by remember { mutableStateOf(0.dp) }
    var bottomH by remember { mutableStateOf(0.dp) }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val extra = contentPadding.calculateTopPadding() + contentPadding.calculateBottomPadding() + spacing * 2
        val avail = maxHeight - topH - bottomH - extra
        val blessed = f.state.resolver.blessedTimes(f.shown).count { f.state.prefs.showMore || it.first == com.prayertimesasia.core.BlessedTime.IMSAK }
        // Six rows share what's left (the list's own padding and gaps come off first).
        val perRow = (avail - 16.dp - 6.dp * (5 + blessed) - 58.dp * blessed) / 6
        val rowHeight = if (perRow >= 60.dp) minOf(perRow, 92.dp) else null
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(contentPadding),
            verticalArrangement = Arrangement.spacedBy(spacing),
        ) {
            Column(Modifier.onSizeChanged { topH = with(density) { it.height.toDp() } }, verticalArrangement = Arrangement.spacedBy(spacing)) { top() }
            PrayerList(f.state, f.shown, f.now, f.currentPrayer, f.nextForList, f.state.prefs.showMore, rowHeight,
                Modifier.daySwipe(f.offset, setOffset))
            Column(Modifier.onSizeChanged { bottomH = with(density) { it.height.toDp() } }, verticalArrangement = Arrangement.spacedBy(spacing)) { bottom() }
        }
    }
}

/** Lets a child be wider than its padded parent by [h] on each side (full-bleed). */
fun Modifier.bleed(h: Dp): Modifier = layout { measurable, constraints ->
    val extra = h.roundToPx() * 2
    val w = constraints.maxWidth + extra
    val placeable = measurable.measure(constraints.copy(minWidth = w, maxWidth = w))
    layout(constraints.maxWidth, placeable.height) { placeable.place(-extra / 2, 0) }
}

// MARK: Side Dial

@Composable
private fun ClassicPage(f: TodayFrame, setOffset: (Int) -> Unit, openPlaces: () -> Unit, openCalendar: () -> Unit, openSanad: (PrayerDay) -> Unit) {
    FillOrScroll(f, setOffset, 12.dp, top = {
        // The buttons get their own line, so each keeps a full touch area.
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterEnd) { HeaderButtons(f.state) }
        // The Day Dial on the left; where, when and the source on the right.
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            val cur = f.lead
            val nxt = f.next
            if (cur != null && nxt != null) {
                DayDial(f.now, f.day, f.tomorrowFajr, f.state.resolver.zone, f.name(cur.prayer, cur.time), cur.prayer,
                    Countdown.of(f.state, f.now, nxt).count, Countdown.of(f.state, f.now, nxt).label, 172.dp, isNext = cur.isNext, warm = f.iftarWarm)
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                PlaceChip(f.state, openPlaces)
                DateBlock(f.state, f.shown, f.offset, setOffset, openCalendar)
                SourceBadge(f.state, f.shown, onClick = { openSanad(f.shown) })
            }
        }
        Prompts(f, hadith = true)
    }, bottom = {
        ShowMoreButton(f.state, Modifier.fillMaxWidth())
        Makers(f)
    })
}

// MARK: Centre Dial

@Composable
private fun CentrePage(f: TodayFrame, setOffset: (Int) -> Unit, openPlaces: () -> Unit, openCalendar: () -> Unit, openSanad: (PrayerDay) -> Unit) {
    FillOrScroll(f, setOffset, 8.dp, top = {
        Box(Modifier.fillMaxWidth().padding(bottom = 10.dp)) {
            val cur = f.lead
            val nxt = f.next
            if (cur != null && nxt != null) {
                DayDial(f.now, f.day, f.tomorrowFajr, f.state.resolver.zone, f.name(cur.prayer, cur.time), cur.prayer,
                    Countdown.of(f.state, f.now, nxt).count, Countdown.of(f.state, f.now, nxt).label, 148.dp,
                    Modifier.align(Alignment.Center), isNext = cur.isNext, warm = f.iftarWarm)
            }
            // Each button has a 48 dp touch area, so they stack with no extra gap.
            Column(Modifier.align(Alignment.TopEnd), verticalArrangement = Arrangement.spacedBy(0.dp),
                horizontalAlignment = Alignment.CenterHorizontally) {
                if (f.state.prefs.musafirEnabled && f.state.prefs.musafirChipDismissed && f.state.resolver.musafirStatus(f.now)?.isTraveller == true) {
                    MusafirButton(f.state)
                }
                StyleButton(f.state)
                AppearanceButton(f.state)
                WakeChip(f.state)
                StreakChip(f.state)
            }
        }
        DayPlaceChip(f.state, f.offset, openPlaces)
        Prompts(f, hadith = true)
        if (f.state.prefs.musafirEnabled && !f.state.prefs.musafirChipDismissed && f.state.resolver.musafirStatus(f.now)?.isTraveller == true) MusafirChip(f.state)
        DayNavigator(f.state, f.shown, f.offset, setOffset, openCalendar)
    }, bottom = {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            SourceBadge(f.state, f.shown, onClick = { openSanad(f.shown) })
            Spacer(Modifier.weight(1f))
            ShowMoreButton(f.state)
        }
        Makers(f)
    })
}

// MARK: Day Dial

@Composable
private fun DialPage(f: TodayFrame, setOffset: (Int) -> Unit, openPlaces: () -> Unit, openCalendar: () -> Unit, openSanad: (PrayerDay) -> Unit) {
    val state = f.state
    val density = LocalDensity.current
    var topH by remember { mutableStateOf(0.dp) }
    var bottomH by remember { mutableStateOf(0.dp) }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val dialHeight = (maxHeight - topH - bottomH - 14.dp * 2 - 12.dp).coerceAtLeast(300.dp)
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = Dims.gutter, end = Dims.gutter, top = 4.dp, bottom = 8.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Column(Modifier.onSizeChanged { topH = with(density) { it.height.toDp() } }, verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    PlaceChip(state, openPlaces)
                    Spacer(Modifier.weight(1f))
                    HeaderButtons(state)
                }
                Prompts(f)
                DateHeader(state, f.shown, f.offset, setOffset, openCalendar)
            }
            HeroDialFor(f, Modifier.bleed(Dims.gutter - 8.dp).height(dialHeight).daySwipe(f.offset, setOffset))
            Column(Modifier.onSizeChanged { bottomH = with(density) { it.height.toDp() } }, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                DayRow(state, f.shown, f.offset, setOffset) { openSanad(f.shown) }
                ShowMoreButton(state, Modifier.fillMaxWidth())
                Makers(f)
            }
        }
    }
}

/** The Day Dial with every time of the day inside it, and the day in its centre. */
@Composable
private fun HeroDialFor(f: TodayFrame, modifier: Modifier) {
    val state = f.state
    val r = state.resolver
    val blessed = r.blessedTimes(f.shown).filter { state.prefs.showMore || it.first == com.prayertimesasia.core.BlessedTime.IMSAK }
    val marks = Prayer.all.map { p ->
        DialMark(p.raw, f.shown.time(p), extraLine = f.shown.jamaah[p] != null || f.shown.alternate[p] != null, tint = p.tint)
    } + blessed.map { DialMark(it.first.raw, it.second, minor = true) }
    HeroDial(
        f.now, f.shown, f.shownNextFajr, r.zone, if (f.isToday) f.lead?.prayer else null, marks, modifier,
        label = { mark, size ->
            val prayer = Prayer.fromRaw(mark.id)
            if (prayer != null) {
                PrayerMark(state, f.shown, prayer, mark.date, f.now, size, prayer == f.currentPrayer)
            } else {
                blessed.firstOrNull { it.first.raw == mark.id }?.let { BlessedMark(state, it.first, it.second, f.now, size) }
            }
        },
        centre = { size -> DialCentre(f, size) },
    )
}

/** One prayer inside the dial: its name and time, tinted when it is now. Tap for its alert. */
@Composable
private fun PrayerMark(state: AppState, day: PrayerDay, prayer: Prayer, time: Instant, now: Instant, size: Dp, isCurrent: Boolean) {
    val r = state.resolver
    val p = state.prefs
    val passed = time <= now && !isCurrent
    val trackable = p.trackerEnabled && prayer.isObligatory && time <= now
    val prayed = trackable && r.isPrayed(prayer, time)
    var menu by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(size * 0.035f)
    Box(
        Modifier.fillMaxSize()
            .then(if (isCurrent) Modifier.clip(shape).background(prayer.tint.copy(alpha = 0.16f)).border(1.dp, prayer.tint.copy(alpha = 0.5f), shape) else Modifier)
            .quietClick { menu = true },
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.padding(horizontal = 4.dp)
            .alpha(if (passed && !prayed) 0.55f else 1f)) {
            val own = r.prayerName(prayer, time)
            val name = r.localName(prayer, time)?.let { "$own · $it" } ?: own
            Text(name, fontSize = (size.value * 0.034f).sp, lineHeight = (size.value * 0.04f).sp, fontWeight = if (isCurrent) FontWeight.Bold else FontWeight.SemiBold,
                color = if (isCurrent) prayer.textTint else Palette.primary.copy(alpha = 0.75f), maxLines = 1, textAlign = TextAlign.Center,
                fontFamily = com.prayertimesasia.app.ui.theme.Rounded)
            com.prayertimesasia.app.ui.components.TimeText(r.timeParts(time), size = (size.value * 0.05f).sp,
                weight = if (isCurrent) FontWeight.Bold else FontWeight.SemiBold)
            val jamaah = day.jamaah[prayer]
            val other = day.alternate[prayer]
            if (jamaah != null) {
                Text(jamaahLine(r, day, prayer, jamaah, now), fontSize = (size.value * 0.027f).sp, color = Palette.primary.copy(alpha = 0.75f))
            } else if (other != null && day.alternateSource != null) {
                Text("${day.alternateSource} ${r.formatted(other)}", fontSize = (size.value * 0.027f).sp, maxLines = 1,
                    color = com.prayertimesasia.core.SourceGrade.MASJID.tint)
            }
        }
        androidx.compose.material3.DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
            AlertMenuItems(state, prayer) { menu = false }
            if (trackable) {
                androidx.compose.material3.DropdownMenuItem(
                    text = { Text(if (prayed) "Mark as not prayed" else "Mark as prayed") },
                    onClick = { menu = false; state.togglePrayed(prayer, time) })
                androidx.compose.material3.DropdownMenuItem(
                    text = { Text(tr(R.string.tracker_markMadeUp)) },
                    onClick = { menu = false; state.toggleMadeUp(prayer, time) })
            }
        }
    }
}


/** A blessed time inside the dial, smaller and quieter than the prayers. */
@Composable
private fun BlessedMark(state: AppState, blessed: com.prayertimesasia.core.BlessedTime, time: Instant, now: Instant, size: Dp) {
    val r = state.resolver
    Column(Modifier.fillMaxSize().alpha(if (time <= now) 0.55f else 1f),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            Icon(blessed.icon, null, Modifier.size((size.value * 0.03f).dp), tint = Palette.secondary)
            Text(blessed.shortName, fontSize = (size.value * 0.028f).sp, lineHeight = (size.value * 0.034f).sp, fontWeight = FontWeight.SemiBold, color = Palette.secondary, maxLines = 1)
        }
        com.prayertimesasia.app.ui.components.TimeText(r.timeParts(time), size = (size.value * 0.04f).sp, weight = FontWeight.Medium,
            color = Palette.primary.copy(alpha = 0.85f))
    }
}

/** The dial's centre: the prayer we are in and the time left until the next. From Syuruk to Zohor, the next prayer. */
@Composable
private fun DialCentre(f: TodayFrame, size: Dp) {
    val cur = if (f.isToday) f.lead else null
    val nxt = f.next
    if (cur != null && nxt != null) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy((size.value * 0.006f).dp)) {
            Text(if (cur.isNext) tr(R.string.today_next) else tr(R.string.today_now), fontSize = (size.value * 0.028f).sp, fontWeight = FontWeight.ExtraBold, letterSpacing = 0.6.sp, color = cur.prayer.textTint)
            Text(f.name(cur.prayer, cur.time), style = display((size.value * 0.085f).sp, FontWeight.Bold), color = Palette.primary, maxLines = 1)
            val count = Countdown.of(f.state, f.now, nxt)
            Text(count.count, style = display((size.value * 0.066f).sp, FontWeight.SemiBold),
                color = Palette.accentText, maxLines = 1)
            if (count.label.isNotEmpty()) Text(count.label, fontSize = (size.value * 0.034f).sp, fontWeight = FontWeight.Medium,
                color = Palette.secondary, maxLines = 1)
        }
    } else {
        Icon(Icons.Filled.Brightness2, null, Modifier.size((size.value * 0.08f).dp), tint = Palette.primary.copy(alpha = 0.5f))
    }
}

// MARK: Sun Path

@Composable
private fun SunPathPage(f: TodayFrame, setOffset: (Int) -> Unit, openPlaces: () -> Unit, openCalendar: () -> Unit, openSanad: (PrayerDay) -> Unit) {
    val state = f.state
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = Dims.gutter, end = Dims.gutter, bottom = 32.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        // Left: where we are in the day. Right: streak and buttons. One row.
        Row(Modifier.padding(top = 6.dp), verticalAlignment = Alignment.Top) {
            val cur = f.lead
            val nxt = f.next
            if (cur != null && nxt != null) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(Modifier.size(9.dp).clip(CircleShape).background(cur.prayer.tint))
                        Text(f.name(cur.prayer, cur.time), style = display(30.sp, FontWeight.Bold), color = Palette.primary)
                    }
                    val count = Countdown.of(state, f.now, nxt)
                    Text(
                        count.text,
                        style = Txt.subheadlineSemibold.copy(fontFeatureSettings = "tnum"), color = if (count.urgent) Palette.accent else Palette.primary,
                        modifier = Modifier.clip(CircleShape).background(Palette.primary.copy(alpha = 0.1f)).padding(horizontal = 12.dp, vertical = 6.dp),
                    )
                }
            } else {
                Spacer(Modifier.weight(1f))
            }
            HeaderButtons(state, showMusafir = state.prefs.musafirChipDismissed)
        }
        SunPath(f.now, f.day, state.resolver.zone, Palette.sunArc, Modifier.bleed(Dims.gutter).height(96.dp))
        Box(Modifier.offset(y = (-6).dp)) { DayPlaceChip(state, f.offset, openPlaces) }
        Prompts(f, hadith = true)
        if (state.prefs.musafirEnabled && !state.prefs.musafirChipDismissed && state.resolver.musafirStatus(f.now)?.isTraveller == true) MusafirChip(state)
        DayNavigator(state, f.shown, f.offset, setOffset, openCalendar)
        PrayerList(state, f.shown, f.now, f.currentPrayer, f.nextForList, state.prefs.showMore, null, Modifier.daySwipe(f.offset, setOffset))
        ShowMoreButton(state, Modifier.fillMaxWidth())
        SourceBadge(state, f.shown, compact = false, onClick = { openSanad(f.shown) }, modifier = Modifier.fillMaxWidth())
        Makers(f)
    }
}

// MARK: Colour Bands

@Composable
private fun BandsPage(f: TodayFrame, setOffset: (Int) -> Unit, openPlaces: () -> Unit, openCalendar: () -> Unit, openSanad: (PrayerDay) -> Unit) {
    val state = f.state
    val density = LocalDensity.current
    var headerH by remember { mutableStateOf(0.dp) }
    var footerH by remember { mutableStateOf(0.dp) }
    val buttonBg = Color.White.copy(alpha = 0.12f)
    androidx.compose.runtime.CompositionLocalProvider(LocalSkyScheme provides LocalSkyScheme.current.copy(dark = true, softNight = false)) {
        BoxWithConstraints(Modifier.fillMaxSize()) {
            val blessed = state.resolver.blessedTimes(f.shown).filter { state.prefs.showMore || it.first == com.prayertimesasia.core.BlessedTime.IMSAK }
            val bandsNatural = 64.dp * 6 + 52.dp * blessed.size + 48.dp
            val fill = maxHeight - headerH - footerH >= bandsNatural
            Column(Modifier.fillMaxSize().then(if (fill) Modifier else Modifier.verticalScroll(rememberScrollState()))) {
                Column(
                    Modifier.onSizeChanged { headerH = with(density) { it.height.toDp() } }
                        .padding(start = Dims.gutter, end = Dims.gutter, top = 4.dp, bottom = 12.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        PlaceChip(state, openPlaces, big = true, outlined = false)
                        Spacer(Modifier.weight(1f))
                        HeaderButtons(state, background = buttonBg)
                    }
                    val cur = f.lead
                    val nxt = f.next
                    if (cur != null && nxt != null && f.isToday) {
                        Text("${f.name(cur.prayer, cur.time)}${if (cur.isNext) "" else " now ·"} ${Countdown.of(f.state, f.now, nxt).text}",
                            style = Txt.subheadlineSemibold.copy(fontFeatureSettings = "tnum"), color = Color.White.copy(alpha = 0.75f))
                    }
                    Prompts(f)
                }
                BandsDateBar(f, setOffset, openCalendar)
                Column(Modifier.fillMaxWidth().then(if (fill) Modifier.weight(1f) else Modifier).daySwipe(f.offset, setOffset)) {
                    Prayer.all.forEach { p ->
                        PrayerBand(state, p, f.shown.time(p), f.now, isCurrent = p == f.currentPrayer,
                            next = if (f.isToday && p == f.next?.first) f.next else null, fill = fill)
                    }
                    blessed.forEach { BlessedBand(state, it.first, it.second, f.now) }
                }
                Column(
                    Modifier.onSizeChanged { footerH = with(density) { it.height.toDp() } }
                        .padding(start = Dims.gutter, end = Dims.gutter, top = 12.dp, bottom = 8.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        SourceBadge(state, f.shown, onClick = { openSanad(f.shown) })
                        Spacer(Modifier.weight(1f))
                        ShowMoreButton(state)
                    }
                    Makers(f)
                }
            }
        }
    }
}

/** "‹  25 Oct 2026 · 14 Jamadilawal 1448  ›" on a darker strip. */
@Composable
private fun BandsDateBar(f: TodayFrame, setOffset: (Int) -> Unit, openCalendar: () -> Unit) {
    val hijri = f.state.resolver.hijri(f.shown.time(Prayer.DHUHR))
    // 48 dp arrows laid over the ends of the bar, so the full date with the Hijri year keeps its room.
    Box(Modifier.fillMaxWidth().background(BandsPalette.dateBar).padding(horizontal = 4.dp), contentAlignment = Alignment.Center) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 40.dp).heightIn(min = 48.dp).quietClick { if (f.offset == 0) openCalendar() else setOffset(0) },
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
            if (f.offset != 0) Icon(Icons.Filled.Undo, null, Modifier.size(14.dp).padding(end = 4.dp), tint = Color.White)
            Text("${dateText(f.state, f.shown, "d MMM yyyy")} · $hijri", style = Txt.headline, color = Color.White, maxLines = 1)
        }
        Box(Modifier.align(Alignment.CenterStart).size(48.dp).quietClick { setOffset(f.offset - 1) }, contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.ChevronLeft, "Previous day", Modifier.size(28.dp), tint = Color.White)
        }
        Box(Modifier.align(Alignment.CenterEnd).size(48.dp).quietClick { setOffset(f.offset + 1) }, contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.ChevronRight, "Next day", Modifier.size(28.dp), tint = Color.White)
        }
    }
}

// MARK: No place yet

@Composable
private fun NoPlace(state: AppState, openPlaces: () -> Unit) {
    Box(Modifier.fillMaxSize()) {
        LivingSkyBackground(SkyColors.preDawn)
        Column(Modifier.fillMaxSize().padding(32.dp), verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(Icons.Filled.MyLocation, null, Modifier.size(54.dp), tint = Palette.primary)
            Spacer(Modifier.height(16.dp))
            Text(if (state.locationRequested && !state.location.hasPermission) "Location is off" else "Finding where you are…",
                style = Txt.title2, color = Palette.primary)
            Spacer(Modifier.height(16.dp))
            Text(tr(R.string.today_whereExplain), style = Txt.body,
                color = Palette.primary.copy(alpha = 0.85f), textAlign = TextAlign.Center)
            Spacer(Modifier.height(16.dp))
            CapsuleButton("Choose a city", background = Palette.primary.copy(alpha = 0.25f), onClick = openPlaces)
        }
    }
}


/** The Jumuah line shows only until Jumaat starts: your masjid's time or Zohor, or 2 PM when the second Jumaat is chosen in Singapore. */
private fun jumuahLineEnds(state: AppState, day: PrayerDay): Instant {
    val r = state.resolver
    val sg = r.activePlace?.let { com.prayertimesasia.core.MasjidExtras.inSingapore(it.coordinates, it.countryCode) } == true
    if (sg && state.prefs.jumuahSession == com.prayertimesasia.core.JumuahSession.SECOND) {
        val hm = com.prayertimesasia.core.JumuahLeave.SECOND_SESSION_FROM.split(":").mapNotNull { it.toIntOrNull() }
        if (hm.size == 2) return day.time(Prayer.DHUHR).atZone(r.zone).toLocalDate()
            .atTime(hm[0], hm[1]).atZone(r.zone).toInstant()
    }
    return day.jamaah[Prayer.DHUHR] ?: day.time(Prayer.DHUHR)
}
