package com.prayertimesasia.app.ui.today

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.imageResource
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.GlassCard
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.components.trCount
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.core.Rugs

/**
 * One rug. [fraction] weaves it from the bottom up: the woven part in colour, the rest a quiet grey.
 * The pictures carry no words. Same look as the web tracker.
 */
@Composable
fun RugPicture(rug: Rugs.Rug, modifier: Modifier = Modifier, fraction: Float = 1f, locked: Boolean = false) {
    val ctx = LocalContext.current
    val id = remember(rug.id) { ctx.resources.getIdentifier(rug.drawable, "drawable", ctx.packageName) }
    if (id == 0) return
    val picture: ImageBitmap = ImageBitmap.imageResource(id)
    val grey = remember { ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(0f) }) }
    val f = fraction.coerceIn(0f, 1f)
    val shape = RoundedCornerShape(6.dp)
    Box(modifier.aspectRatio(660f / 1004f).shadow(4.dp, shape).clip(shape)) {
        Image(picture, null, Modifier.fillMaxSize().alpha(if (locked) 0.3f else 0.45f), contentScale = ContentScale.Crop, colorFilter = grey)
        if (!locked && f > 0f) {
            Image(
                picture, null,
                Modifier.fillMaxSize().drawWithContent {
                    clipRect(top = size.height * (1f - f)) { this@drawWithContent.drawContent() }
                    if (f < 1f) drawRect(Color.White.copy(alpha = 0.85f), Offset(0f, size.height * (1f - f) - 1.dp.toPx()), Size(size.width, 2.dp.toPx()))
                },
                contentScale = ContentScale.Crop,
            )
        }
    }
}

@Composable
private fun Bar(fraction: Float, label: String, now: Int, max: Int) {
    Box(
        Modifier.fillMaxWidth().padding(vertical = 2.dp).height(6.dp).clip(CircleShape)
            .background(Palette.primary.copy(alpha = 0.14f))
            .semantics { contentDescription = label; progressBarRangeInfo = ProgressBarRangeInfo(now.toFloat(), 0f..max.toFloat()) },
    ) {
        Box(Modifier.fillMaxHeight().fillMaxWidth(fraction.coerceIn(0f, 1f)).background(Palette.accent))
    }
}

/** The rug in progress, the Ramadan edition, the collection of finished rugs, and the rugs still to come. */
@Composable
fun RugSection(state: AppState) {
    val r = state.resolver
    val threads = r.rugThreads(state.now)
    val country = state.prefs.home?.countryCode ?: r.activePlace?.countryCode
    val ramadan = r.ramadanRug(state.now)
    // On the last day of Ramadan the rug is unlocked as the tracker opens.
    LaunchedEffect(ramadan?.ended, ramadan?.counted, ramadan?.pick) { if (ramadan?.ended == true) state.settleRamadanRug() }
    var open by remember { mutableStateOf<Rugs.Rug?>(null) }

    val order = Rugs.order(country)
    val progress = Rugs.progress(threads)
    val current = Rugs.at(order, progress.finished) ?: return
    val done = order.take(progress.finished.coerceAtMost(order.size))
    val next = if (order.size > 1) order.filter { it !in done && it != current }.take(4) else emptyList()
    val pct = Math.round(progress.fraction * 100)
    val specials = Rugs.ramadanRugs()
    val won = state.prefs.ramadanEarned.entries.sortedBy { it.key }.mapNotNull { (year, id) -> Rugs.byId(id)?.let { year to it } }

    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        if (ramadan != null) RamadanCard(state, ramadan, specials) { open = it }

        GlassCard {
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                RugPicture(current, Modifier.width(104.dp), progress.fraction)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(tr(R.string.rug_yours), style = Txt.headline, color = Palette.primary)
                    Text(current.name, style = Txt.title3, color = Palette.primary)
                    Text(tr(R.string.rug_woven, "n" to pct), style = Txt.caption, color = Palette.secondary)
                    Bar(progress.fraction, tr(R.string.rug_progressLabel), progress.woven, Rugs.THREADS_PER_RUG)
                    Text(tr(R.string.rug_help), style = Txt.caption, color = Palette.secondary)
                }
            }
        }

        GlassCard {
            Text(tr(R.string.rug_collection), style = Txt.headline, color = Palette.primary)
            if (progress.finished == 0 && won.isEmpty()) {
                Text(tr(R.string.rug_firstOne), style = Txt.caption, color = Palette.secondary, modifier = Modifier.padding(top = 6.dp))
            }
            Row(Modifier.horizontalScroll(rememberScrollState()).padding(top = 10.dp, bottom = 6.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                done.forEach { rug -> ShelfItem(rug, rug.name, null, false) { open = rug } }
                won.forEach { (year, rug) -> ShelfItem(rug, rug.name, tr(R.string.rug_ramadanYear, "year" to year), false) { open = rug } }
                next.forEach { rug -> ShelfItem(rug, tr(R.string.rug_locked), null, true) {} }
            }
            if (progress.finished > 0) {
                Text(trCount(R.string.rug_finishedCount, R.string.rug_finishedCount_one, progress.finished), style = Txt.caption, color = Palette.secondary)
            }
        }
    }

    open?.let { rug -> RugViewer(rug) { open = null } }
}

@Composable
private fun ShelfItem(rug: Rugs.Rug, label: String, sub: String?, locked: Boolean, onClick: () -> Unit) {
    Column(
        Modifier.width(76.dp).then(if (locked) Modifier else Modifier.clickable(onClickLabel = label, onClick = onClick))
            .semantics(mergeDescendants = true) { contentDescription = listOfNotNull(label, sub).joinToString(", ") },
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        RugPicture(rug, Modifier.fillMaxWidth(), locked = locked)
        Text(label, style = Txt.caption2, color = if (locked) Palette.secondary else Palette.primary, textAlign = TextAlign.Center)
        if (sub != null) Text(sub, style = Txt.caption2, color = Palette.secondary, textAlign = TextAlign.Center)
    }
}

/** The Ramadan edition: pick a rug to work toward, see the days that count, and it unlocks on the last day. */
@Composable
private fun RamadanCard(state: AppState, s: Rugs.RamadanState, rugs: List<Rugs.Rug>, onOpen: (Rugs.Rug) -> Unit) {
    val earned = s.earned?.let { Rugs.byId(it) }
    GlassCard {
        Text(tr(R.string.rug_ramadanTitle), style = Txt.headline, color = Palette.primary)
        if (earned != null) {
            Row(Modifier.padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                RugPicture(earned, Modifier.width(104.dp).clickable(onClickLabel = earned.name) { onOpen(earned) })
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(earned.name, style = Txt.title3, color = Palette.primary)
                    Text(tr(R.string.rug_ramadanEarned), style = Txt.caption, color = Palette.secondary)
                }
            }
        } else {
            Text(if (s.canPick) tr(R.string.rug_ramadanPick) else tr(R.string.rug_ramadanLocked), style = Txt.caption, color = Palette.secondary,
                modifier = Modifier.padding(top = 6.dp))
            Row(Modifier.horizontalScroll(rememberScrollState()).padding(top = 10.dp, bottom = 6.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                rugs.forEach { rug ->
                    val on = rug.id == s.pick
                    val enabled = s.canPick || on
                    Column(
                        Modifier.width(84.dp).alpha(if (enabled) 1f else 0.5f)
                            .clip(RoundedCornerShape(10.dp))
                            .border(BorderStroke(2.dp, if (on) Palette.accent else Color.Transparent), RoundedCornerShape(10.dp))
                            .background(if (on) Palette.accent.copy(alpha = 0.14f) else Color.Transparent)
                            .selectable(selected = on, enabled = enabled, role = Role.RadioButton) { state.pickRamadanRug(rug.id) }
                            .padding(4.dp)
                            .semantics(mergeDescendants = true) { contentDescription = rug.name },
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        RugPicture(rug, Modifier.fillMaxWidth())
                        Text(rug.name, style = Txt.caption2, color = Palette.primary, textAlign = TextAlign.Center)
                    }
                }
            }
            if (state.prefs.ramadanPicks[s.year] != null) {
                val shown = s.counted.coerceAtMost(s.required)
                val line = tr(R.string.rug_ramadanProgress, "done" to shown, "n" to s.required)
                Bar(shown / s.required.toFloat(), line, shown, s.required)
                Text(line, style = Txt.caption, color = Palette.secondary)
            }
            Text(tr(R.string.rug_ramadanRule, "n" to s.required), style = Txt.caption, color = Palette.secondary, modifier = Modifier.padding(top = 6.dp))
        }
    }
}

/** A finished rug, large. Tap anywhere to close. */
@Composable
private fun RugViewer(rug: Rugs.Rug, onClose: () -> Unit) {
    val width = (LocalConfiguration.current.screenWidthDp * 0.82f).coerceAtMost(360f).dp
    Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Box(Modifier.fillMaxSize().background(Color(0xEB080A18)).clickable(onClickLabel = tr(R.string.rug_close), onClick = onClose), contentAlignment = Alignment.Center) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
                RugPicture(rug, Modifier.width(width))
                Text(rug.name, style = Txt.headline, color = Color.White, fontWeight = FontWeight.Bold)
            }
            Box(
                Modifier.align(Alignment.TopEnd).padding(14.dp).size(48.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.16f))
                    .clickable(onClickLabel = tr(R.string.rug_close), onClick = onClose),
                contentAlignment = Alignment.Center,
            ) { Icon(Icons.Filled.Close, tr(R.string.rug_close), tint = Color.White) }
        }
    }
}
