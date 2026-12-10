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
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.foundation.isSystemInDarkTheme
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

/** What a tapped rug shows in the big viewer. */
private data class Viewing(val rug: Rugs.Rug, val note: String? = null, val canWeave: Boolean = false)

/** The Rugs section on the tracker home: the rug being woven, what it means, and a row into My rugs. */
@Composable
fun RugsHomeSection(state: AppState, onMyRugs: () -> Unit) {
    val r = state.resolver
    val progress = Rugs.progress(r.rugThreads(state.now))
    val current = r.rugAt(progress.finished)
    val total = r.rugOrder().size
    var open by remember { mutableStateOf<Viewing?>(null) }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(tr(R.string.tracker_rugsTitle).uppercase(), style = Txt.caption, color = Palette.secondary, modifier = Modifier.padding(horizontal = 4.dp))
        GlassCard {
            if (current != null) {
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                    RugPicture(current, Modifier.width(64.dp).clickable(onClickLabel = tr(R.string.rug_tapToSee)) { open = Viewing(current) }, progress.fraction)
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(tr(R.string.rug_weavingNow), style = Txt.caption, color = Palette.accent)
                        Text(current.name, style = Txt.title3, color = Palette.primary)
                        Text(tr(R.string.tracker_rugThreads, "done" to progress.woven, "total" to Rugs.THREADS_PER_RUG), style = Txt.caption, color = Palette.secondary)
                        Bar(progress.fraction, tr(R.string.rug_progressLabel), progress.woven, Rugs.THREADS_PER_RUG)
                    }
                }
                Text(tr(R.string.tracker_rugIntro, "total" to Rugs.THREADS_PER_RUG), style = Txt.caption, color = Palette.secondary, modifier = Modifier.padding(top = 10.dp))
                Box(Modifier.padding(top = 12.dp).fillMaxWidth().heightIn(min = 48.dp).clip(RoundedCornerShape(14.dp)).background(Palette.accent.copy(alpha = 0.16f))
                    .clickable(onClickLabel = tr(R.string.rug_tapToSee)) { open = Viewing(current) }, contentAlignment = Alignment.Center) {
                    Text(tr(R.string.tracker_seeShareRug), style = Txt.subheadlineSemibold, color = Palette.primary, textAlign = TextAlign.Center)
                }
            }
            Row(Modifier.padding(top = 8.dp).fillMaxWidth().heightIn(min = 56.dp).clickable(onClickLabel = tr(R.string.tracker_myRugs), onClick = onMyRugs),
                verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(tr(R.string.tracker_myRugs), style = Txt.body, color = Palette.primary)
                    Text(tr(R.string.tracker_myRugsHint), style = Txt.caption, color = Palette.secondary)
                }
                Text(tr(R.string.tracker_rugsOf, "n" to progress.finished, "total" to total) + "  \u203A", style = Txt.subheadline, color = Palette.secondary)
            }
        }
    }
    open?.let { v -> RugViewer(v.rug, v.note, null) { open = null } }
}

/** My rugs: the rug weaving now, what comes next, the Ramadan rugs as previews, and the collection of finished rugs. */
@Composable
fun RugSection(state: AppState) {
    val r = state.resolver
    val threads = r.rugThreads(state.now)
    val country = state.prefs.home?.countryCode ?: r.activePlace?.countryCode
    val ramadan = r.ramadanRug(state.now)
    // On the last day of Ramadan the rug is unlocked as the tracker opens (only while earning is on).
    LaunchedEffect(ramadan?.ended, ramadan?.counted, ramadan?.pick) { if (Rugs.RAMADAN_EARNING_ENABLED && ramadan?.ended == true) state.settleRamadanRug() }
    var open by remember { mutableStateOf<Viewing?>(null) }

    val order = r.rugOrder()
    val progress = Rugs.progress(threads)
    val current = r.rugAt(progress.finished) ?: return
    val done = r.finishedRugs(state.now)
    val doneIds = done.map { it.id }.toSet()
    val chosen = state.prefs.rugChosen
    val nextId = if (chosen.size > progress.finished + 1) r.rugAt(progress.finished + 1)?.id else null
    val pct = Math.round(progress.fraction * 100)
    val specials = Rugs.ramadanRugs()
    val won = state.prefs.ramadanEarned.entries.sortedBy { it.key }.mapNotNull { (year, id) -> Rugs.byId(id)?.let { year to it } }
    val home = country?.uppercase().orEmpty()
    val countryName = { cc: String -> java.util.Locale("", cc).getDisplayCountry(java.util.Locale.getDefault()).ifEmpty { cc } }
    val ownDrawing = tr(R.string.rug_ownDrawing)
    val lockedNote = tr(R.string.rug_lockedNote)

    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        if (Rugs.RAMADAN_EARNING_ENABLED && ramadan != null) RamadanCard(state, ramadan, specials) { open = Viewing(it) }

        // Weaving now
        GlassCard {
            Text(tr(R.string.rug_weavingNow).uppercase(), style = Txt.caption, color = Palette.secondary)
            Row(Modifier.padding(top = 8.dp), horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                RugPicture(current, Modifier.width(150.dp).clickable(onClickLabel = tr(R.string.rug_tapToSee)) { open = Viewing(current) }, progress.fraction)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(current.name, style = Txt.title3, color = Palette.primary)
                    Text(tr(R.string.rug_threadsOf, "n" to progress.woven), style = Txt.caption, color = Palette.secondary)
                    Bar(progress.fraction, tr(R.string.rug_progressLabel), progress.woven, Rugs.THREADS_PER_RUG)
                    Text(tr(R.string.rug_help), style = Txt.caption, color = Palette.secondary)
                    Text(tr(R.string.rug_tapSeeFinished), style = Txt.subheadlineSemibold, color = Palette.accent,
                        modifier = Modifier.clickable(onClickLabel = tr(R.string.rug_tapToSee)) { open = Viewing(current) }.padding(vertical = 12.dp))
                }
            }
        }

        // Choose what comes next
        GlassCard {
            Text(tr(R.string.rug_chooseNext), style = Txt.headline, color = Palette.primary)
            Text(tr(R.string.rug_chooseHelp), style = Txt.caption, color = Palette.secondary, modifier = Modifier.padding(vertical = 6.dp))
            Text(tr(R.string.rug_surprise), style = Txt.subheadlineSemibold, color = Color(0xFF1B1410),
                modifier = Modifier.clip(CircleShape).background(Palette.accent).clickable(onClickLabel = tr(R.string.rug_surprise)) { state.surpriseRug() }
                    .padding(horizontal = 14.dp, vertical = 12.dp))
            order.map { it.country }.distinct().forEach { cc ->
                val rugs = order.filter { it.country == cc && it.id !in doneIds }
                if (rugs.isNotEmpty()) {
                    Row(Modifier.fillMaxWidth().padding(top = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(countryName(cc), style = Txt.subheadlineSemibold, color = Palette.primary, modifier = Modifier.weight(1f))
                        val hint = if (cc == home) tr(R.string.rug_homeCountry)
                            else if (!Rugs.isOpen(rugs[0], country, done, order)) tr(R.string.rug_finishToOpen, "country" to countryName(home)) else ""
                        if (hint.isNotEmpty()) Text(hint, style = Txt.caption, color = Palette.secondary)
                    }
                    Row(Modifier.horizontalScroll(rememberScrollState()).padding(top = 8.dp, bottom = 4.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        rugs.forEach { rug ->
                            val isCurrent = rug.id == current.id
                            val openRug = Rugs.isOpen(rug, country, done, order)
                            val status = when {
                                isCurrent -> tr(R.string.rug_weavingNow)
                                !openRug -> tr(R.string.rug_lockedLabel)
                                rug.id == nextId -> tr(R.string.rug_nextChosen)
                                else -> tr(R.string.rug_readyToWeave)
                            }
                            val mark = isCurrent || rug.id == nextId
                            Column(
                                Modifier.width(88.dp).clickable(onClickLabel = rug.name) {
                                    open = Viewing(rug, if (openRug) null else lockedNote, openRug && !isCurrent)
                                }.semantics(mergeDescendants = true) { contentDescription = "${rug.name}, $status" },
                                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Box {
                                    RugPicture(rug, Modifier.fillMaxWidth()
                                        .then(if (mark) Modifier.border(3.dp, rugMarkColour(), RoundedCornerShape(6.dp)) else Modifier))
                                    if (!openRug) RugLockBadge(Modifier.align(Alignment.TopEnd))
                                }
                                Text(rug.name, style = Txt.caption2, color = Palette.primary, textAlign = TextAlign.Center)
                                Text(status, style = Txt.caption2, color = Palette.secondary, textAlign = TextAlign.Center)
                            }
                        }
                    }
                }
            }
        }

        // Ramadan rugs: seen to entice, earned only in the Ramadan special.
        if (specials.isNotEmpty() && !(Rugs.RAMADAN_EARNING_ENABLED && ramadan != null)) {
            GlassCard {
                Text(tr(R.string.rug_ramadanPreviewTitle), style = Txt.headline, color = Palette.primary)
                Text(tr(R.string.rug_ramadanPreviewNote), style = Txt.caption, color = Palette.secondary, modifier = Modifier.padding(top = 6.dp))
                Row(Modifier.horizontalScroll(rememberScrollState()).padding(top = 10.dp, bottom = 6.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    specials.forEach { rug ->
                        Column(
                            Modifier.width(84.dp).clickable(onClickLabel = rug.name) { open = Viewing(rug, ownDrawing) }
                                .semantics(mergeDescendants = true) { contentDescription = rug.name },
                            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Box {
                                RugPicture(rug, Modifier.fillMaxWidth())
                                RugLockBadge(Modifier.align(Alignment.TopEnd))
                            }
                            Text(rug.name, style = Txt.caption2, color = Palette.primary, textAlign = TextAlign.Center)
                        }
                    }
                }
                Text(ownDrawing, style = Txt.caption, color = Palette.secondary)
            }
        }

        GlassCard {
            Text(tr(R.string.rug_collection), style = Txt.headline, color = Palette.primary)
            if (progress.finished == 0 && won.isEmpty()) {
                Box(Modifier.padding(top = 10.dp).width(88.dp).height(134.dp).border(1.dp, Palette.secondary.copy(alpha = 0.6f), RoundedCornerShape(8.dp)).padding(6.dp),
                    contentAlignment = Alignment.Center) {
                    Text(tr(R.string.rug_collectionEmpty), style = Txt.caption2, color = Palette.secondary, textAlign = TextAlign.Center)
                }
            } else {
                Row(Modifier.horizontalScroll(rememberScrollState()).padding(top = 10.dp, bottom = 6.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    done.forEach { rug -> ShelfItem(rug, rug.name, null, false) { open = Viewing(rug) } }
                    won.forEach { (year, rug) -> ShelfItem(rug, rug.name, tr(R.string.rug_ramadanYear, "year" to year), false) { open = Viewing(rug) } }
                }
            }
            if (progress.finished > 0) {
                Text(trCount(R.string.rug_finishedCount, R.string.rug_finishedCount_one, progress.finished), style = Txt.caption, color = Palette.secondary)
            }
            Text(tr(R.string.rug_privateNote), style = Txt.caption, color = Palette.secondary, modifier = Modifier.padding(top = 4.dp))
        }
    }

    open?.let { v -> RugViewer(v.rug, v.note, if (v.canWeave) ({ state.chooseRug(v.rug.id) }) else null) { open = null } }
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

/** A rug, large. Tap anywhere to close. [note] is a line under the name, [onWeave] picks the rug to come next. */
@Composable
private fun RugViewer(rug: Rugs.Rug, note: String?, onWeave: (() -> Unit)?, onClose: () -> Unit) {
    val width = (LocalConfiguration.current.screenWidthDp * 0.82f).coerceAtMost(360f).dp
    Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Box(Modifier.fillMaxSize().background(Color(0xEB080A18)).clickable(onClickLabel = tr(R.string.rug_close), onClick = onClose), contentAlignment = Alignment.Center) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
                RugPicture(rug, Modifier.width(width))
                Text(rug.name, style = Txt.headline, color = Color.White, fontWeight = FontWeight.Bold)
                if (note != null) Text(note, style = Txt.caption, color = Color.White.copy(alpha = 0.8f), textAlign = TextAlign.Center, modifier = Modifier.width(300.dp))
                if (onWeave != null) {
                    Text(tr(R.string.rug_weaveNext), style = Txt.subheadlineSemibold, color = Color(0xFF1B1410),
                        modifier = Modifier.clip(CircleShape).background(Palette.accent).clickable(onClickLabel = tr(R.string.rug_weaveNext)) { onWeave(); onClose() }
                            .padding(horizontal = 18.dp, vertical = 12.dp))
                }
            }
            Box(
                Modifier.align(Alignment.TopEnd).padding(14.dp).size(48.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.16f))
                    .clickable(onClickLabel = tr(R.string.rug_close), onClick = onClose),
                contentAlignment = Alignment.Center,
            ) { Icon(Icons.Filled.Close, tr(R.string.rug_close), tint = Color.White) }
        }
    }
}


/** Dusk Indigo on light, Kiswah Gold on dark: outline for the rug being woven or chosen next. No orange. */
@Composable
private fun rugMarkColour(): Color = if (isSystemInDarkTheme()) Color(0xFFE2B65A) else Color(0xFF3A3480)

/** One look for every locked rug: a small quiet lock in the corner, the rug itself always clear. */
@Composable
private fun RugLockBadge(modifier: Modifier = Modifier) {
    Box(modifier.padding(4.dp).size(20.dp).clip(CircleShape).background(if (isSystemInDarkTheme()) Color(0xFF23232A) else Color.White).border(1.dp, Palette.secondary.copy(alpha = 0.4f), CircleShape),
        contentAlignment = Alignment.Center) {
        Icon(Icons.Filled.Lock, null, Modifier.size(12.dp), tint = Palette.secondary)
    }
}
