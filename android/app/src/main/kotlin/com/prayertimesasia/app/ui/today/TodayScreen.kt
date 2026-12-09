package com.prayertimesasia.app.ui.today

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
