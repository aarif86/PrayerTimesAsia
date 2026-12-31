package com.prayertimesasia.app.ui.today

import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.RamadanContent
import com.prayertimesasia.core.Sunnah
import java.time.Instant

/** Only while Show more is open and the Settings switch is on (it is, by default). */
fun sunnahShown(state: AppState): Boolean = state.prefs.showMore && state.prefs.showSunnah

@StringRes
private fun descWord(id: Sunnah.Id): Int = when (id) {
    Sunnah.Id.FAJR_BEFORE -> R.string.sunnah_fajrBefore
    Sunnah.Id.DHUHR_BEFORE -> R.string.sunnah_dhuhrBefore
    Sunnah.Id.DHUHR_AFTER -> R.string.sunnah_dhuhrAfter
    Sunnah.Id.MAGHRIB_AFTER -> R.string.sunnah_maghribAfter
    Sunnah.Id.ISHA_AFTER -> R.string.sunnah_ishaAfter
}

@Composable
private fun chipWord(g: Sunnah.Id): String =
    tr(if (g.before) R.string.sunnah_before else R.string.sunnah_after, "n" to g.rakaat)

/**
 * The quiet line under a prayer ("Before 2  After 2"). Tap for the card. With the tracker on, a prayed one shows a tick.
 * Nothing at all for a missed one. Asr has none.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SunnahLine(state: AppState, prayer: Prayer, time: Instant, fg: Color, accent: Color, onAccent: Color, modifier: Modifier = Modifier, fill: Color = accent, onFill: Color = onAccent) {
    val groups = Sunnah.forPrayer(prayer)
    if (groups.isEmpty()) return
    val ticks = state.prefs.trackerEnabled
    val r = state.resolver
    val said = tr(R.string.sunnah_aria, "name" to r.prayerName(prayer, time))
    // A flow row: side by side when they fit, the second chip drops to the next line on a narrow phone or with large text, never cut off.
    FlowRow(
        modifier.heightIn(min = 48.dp).clickable { state.sunnahCard = prayer to time }
            .semantics { contentDescription = said; role = Role.Button },
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterVertically),
    ) {
        for (g in groups) {
            val done = ticks && r.isSunnahDone(g, time)
            // Soft outline until it is prayed, then full colour with a tick. A missed one looks the same as one not yet due.
            Row(
                Modifier.clearAndSetSemantics {}.clip(CircleShape)
                    .then(if (done) Modifier.background(fill) else Modifier.border(1.5.dp, accent, CircleShape))
                    .padding(horizontal = 8.dp, vertical = 2.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                if (done) Icon(Icons.Filled.Check, null, Modifier.size(11.dp), tint = onFill)
                Text(chipWord(g), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = if (done) onFill else accent, maxLines = 1)
            }
        }
    }
}

/** The card: what it is, the count, the hadith, and (tracker on) "I prayed it". */
@Composable
fun SunnahSheetContent(state: AppState, prayer: Prayer, time: Instant) {
    val r = state.resolver
    val p = state.prefs
    val lang = r.appLang
    val groups = Sunnah.forPrayer(prayer)
    val h = Sunnah.hadithFor(prayer)
    val tickable = p.trackerEnabled && time <= state.now
    val ramadan = r.isRamadanKey(r.dayKey(time))
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Dims.gutter).padding(bottom = 28.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(tr(R.string.sunnah_title, "name" to r.prayerName(prayer, time)), style = Txt.headline, color = Palette.primary)
        Text(tr(R.string.sunnah_optional), style = Txt.subheadline, color = Palette.secondary)
        for (g in groups) {
            val done = r.isSunnahDone(g, time)
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.primary.copy(alpha = 0.06f)).padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(chipWord(g), style = Txt.bodySemibold, color = Palette.primary)
                        Text(tr(descWord(g)), style = Txt.caption, color = Palette.secondary)
                    }
                    Text(tr(R.string.sunnah_rakaat, "n" to g.rakaat), style = Txt.bodySemibold, color = Palette.primary)
                }
                if (tickable) {
                    if (done) {
                        Row(
                            Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable { state.setSunnah(g, time, false) },
                            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Icon(Icons.Filled.Check, null, Modifier.size(16.dp), tint = Palette.success)
                            Text(tr(R.string.sunnah_prayed), style = Txt.bodySemibold, color = Palette.primary)
                            Text(tr(R.string.sunnah_takeAway), style = Txt.caption, color = Palette.secondary)
                        }
                    } else {
                        Box(
                            Modifier.fillMaxWidth().heightIn(min = 48.dp).clip(RoundedCornerShape(14.dp)).background(Palette.accent)
                                .clickable { state.setSunnah(g, time, true) },
                            contentAlignment = Alignment.Center,
                        ) { Text(tr(R.string.sunnah_prayedIt), style = Txt.bodySemibold, color = Color.Black.copy(alpha = 0.85f)) }
                    }
                }
            }
        }
        if (p.trackerEnabled) {
            Text(tr(R.string.sunnah_weaves) + if (ramadan) " " + tr(R.string.sunnah_weavesRamadan) else "", style = Txt.caption, color = Palette.secondary)
        }
        if (p.showHadith) {
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).border(1.dp, Palette.primary.copy(alpha = 0.12f), RoundedCornerShape(16.dp)).padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(tr(R.string.sunnah_fromProphet).uppercase(), style = Txt.caption2Heavy.copy(letterSpacing = 1.2.sp), color = Palette.accentText)
                Text(h.arabic, style = Txt.title3.copy(textDirection = TextDirection.Rtl, fontSize = 22.sp, lineHeight = 40.sp),
                    color = Palette.primary, textAlign = TextAlign.Right, modifier = Modifier.fillMaxWidth())
                Text("“${h.quote[lang] ?: h.quote.getValue(RamadanContent.Lang.EN)}”",
                    style = Txt.body.copy(fontStyle = FontStyle.Italic, fontSize = 15.sp, lineHeight = 22.5.sp), color = Palette.primary)
                h.plain[lang]?.let { Text(it, style = Txt.subheadline, color = Palette.primary) }
                Text(h.source[lang] ?: h.source.getValue(RamadanContent.Lang.EN), style = Txt.caption, color = Palette.secondary)
            }
        }
        Text(tr(R.string.sunnah_note), style = Txt.caption, color = Palette.secondary)
    }
}
