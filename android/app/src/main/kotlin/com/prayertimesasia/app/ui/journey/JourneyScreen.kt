package com.prayertimesasia.app.ui.journey

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.clickable
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Home
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.ui.components.CapsuleButton
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.GlassCard
import com.prayertimesasia.app.ui.theme.AppIcons
import com.prayertimesasia.app.ui.today.AppSheet
import com.prayertimesasia.app.ui.today.PlacesSheetContent
import com.prayertimesasia.app.ui.theme.LivingSkyBackground
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.theme.display
import com.prayertimesasia.core.AsiaRegions
import com.prayertimesasia.core.AsrSchool
import com.prayertimesasia.core.JoinChoice
import com.prayertimesasia.core.Niat
import com.prayertimesasia.core.Musafir
import com.prayertimesasia.core.Prayer
import java.text.NumberFormat
import java.time.Instant
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.roundToInt
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.R

/**
 * Travel mode: where home is, how far you are, whether the traveller's
 * concessions (jamak & qasar) apply, and the trail of countries you've prayed in.
 */
@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
fun JourneyScreen(state: AppState, onDone: () -> Unit) {
    val r = state.resolver
    val now = state.now
    val status = r.musafirStatus(now)
    var pickingHome by remember { mutableStateOf(false) }
    var showingFlight by remember { mutableStateOf(false) }
    if (showingFlight) FlightSheet(state) { showingFlight = false }
    if (pickingHome) AppSheet(onDismiss = { pickingHome = false }) { PlacesSheetContent(state, forHome = true) { pickingHome = false } }
    Box(Modifier.fillMaxSize()) {
        LivingSkyBackground(state.skyNow)
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding().padding(horizontal = Dims.gutter).padding(bottom = 32.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Box(Modifier.fillMaxWidth().padding(top = 8.dp)) {
                CapsuleButton("Done", Modifier.align(Alignment.CenterEnd), style = Txt.headline, onClick = onDone)
            }
            Text(tr(R.string.settings_myJourneys), style = display(34.sp, FontWeight.Bold), color = Palette.primary)
            SectionHeader(tr(R.string.journey_sectionPlan), null)
            if (!state.prefs.musafirEnabled) MusafirOffCard(state)
            else if (state.prefs.home != null && !state.prefs.homeConfirmed) HomeQuestionCard(state)
            else GlassCard(padding = 20.dp) {
                if (status != null) {
                    val (title, body) = Musafir.guidance(status, r.musafirRules, r.naming, state.prefs.stayLonger)
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Icon(if (status.isTraveller) AppIcons.journey else Icons.Filled.Home, null, Modifier.size(30.dp), tint = Palette.primary)
                            Text(title, style = Txt.title2, color = Palette.primary)
                        }
                        status.distance?.let { km ->
                            Row(verticalAlignment = Alignment.Bottom) {
                                Text(NumberFormat.getIntegerInstance(Locale.US).format(km.roundToInt()) + " km", style = display(48.sp),
                                    color = Palette.primary, modifier = Modifier.alignByBaseline())
                                Text("  from home", style = Txt.headline, color = Palette.primary, modifier = Modifier.alignByBaseline())
                            }
                        }
                        Text(body, style = Txt.body, color = Palette.primary.copy(alpha = 0.9f))
                        if (status.isTraveller) PlanTable(state)
                        if (state.prefs.arrivedAt != null && (status.isTraveller || status is Musafir.Status.Settled)) {
                            val place = r.profile.name.ifEmpty { tr(R.string.journey_thisPlace) }
                            val d = r.daysHere(now)
                            val max = r.musafirRules.maxStayDays
                            Text(
                                when {
                                    d <= 0 -> tr(R.string.journey_arrivalDayIn, "place" to place)
                                    d > max -> tr(R.string.journey_leavingDayIn, "place" to place)
                                    else -> tr(R.string.journey_dayOfIn, "n" to d, "max" to max, "place" to place)
                                },
                                style = Txt.subheadlineSemibold, color = Palette.primary.copy(alpha = 0.8f))
                            val arrived = state.prefs.arrivedAt
                            if (status.isTraveller && arrived != null) {
                                val last = Musafir.lastDay(Instant.ofEpochMilli(arrived).atZone(r.zone).toLocalDate(), r.musafirRules)
                                Text(tr(R.string.journey_endsAfter, "date" to DateTimeFormatter.ofPattern("EEE d MMM", Locale.ENGLISH).format(last)),
                                    style = Txt.footnote, color = Palette.primary.copy(alpha = 0.8f))
                            }
                        }
                    }
                } else {
                    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text(tr(R.string.journey_setHome), style = Txt.title2, color = Palette.primary)
                        Text(tr(R.string.journey_setHomeHelp), style = Txt.body,
                            color = Palette.primary.copy(alpha = 0.85f))
                        CapsuleButton("Set home", style = Txt.subheadlineSemibold, background = Palette.primary.copy(alpha = 0.12f)) { pickingHome = true }
                    }
                }
            }
            if (state.prefs.musafirEnabled && status?.isTraveller == true && r.isRamadanDay(now)) {
                GlassCard {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text("FASTING ON THIS JOURNEY", fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
                        Text(tr(R.string.phone_fastingToday),
                            style = Txt.footnote, color = Palette.primary)
                        Text(tr(R.string.phone_markRamadan), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.8f))
                    }
                }
            }
            val today = r.day(now)
            val tomorrow = r.day(now, 1)
            if (state.prefs.musafirEnabled && status?.isTraveller == true && r.asrSchool != AsrSchool.HANAFI && today != null && tomorrow != null) {
                GlassCard {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(tr(R.string.journey_combined).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
                        Text(tr(R.string.journey_joinLead), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.85f))
                        val maghribAt = today.time(Prayer.MAGHRIB)
                        val night = java.time.Duration.between(maghribAt, tomorrow.time(Prayer.FAJR)).toMillis()
                        val midMs = Math.ceil((maghribAt.toEpochMilli() + night / 2.0) / 60_000.0).toLong() * 60_000L
                        val midnight = Instant.ofEpochMilli(midMs)
                        JoinPair(state, Prayer.DHUHR, Prayer.ASR, 2, 2,
                            tr(R.string.journey_windowRange, "from" to r.formatted(today.time(Prayer.DHUHR)), "to" to r.formatted(maghribAt)))
                        JoinPair(state, Prayer.MAGHRIB, Prayer.ISHA, 3, 2,
                            tr(R.string.journey_windowBest, "from" to r.formatted(maghribAt), "to" to r.formatted(midnight)))
                        Text(tr(R.string.journey_joinFoot, "name" to Prayer.FAJR.name(r.naming)),
                            style = Txt.footnote, color = Palette.primary.copy(alpha = 0.85f))
                    }
                }
            }
            GlassCard {
                Row(Modifier.fillMaxWidth().clickable { showingFlight = true }, verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(tr(R.string.flight_open), style = Txt.headline, color = Palette.primary)
                        Text(tr(R.string.flight_openSub), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
                    }
                }
            }
            SectionHeader(tr(R.string.journey_sectionSetup), tr(R.string.journey_sectionSetupSub))
            GlassCard {
                Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("HOME", fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
                        Text(state.prefs.home?.let { "${it.profile.flag} ${it.name}" } ?: "Not set", style = Txt.headline, color = Palette.primary)
                        state.prefs.home?.subtitle?.takeIf { it.isNotEmpty() }?.let { Text(it, style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.75f)) }
                    }
                    CapsuleButton(if (state.prefs.home == null) "Set home" else "Change home", style = Txt.subheadlineSemibold,
                        background = Palette.primary.copy(alpha = 0.12f)) { pickingHome = true }
                }
            }
            GlassCard {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text("TRAVEL DISTANCE", fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
                    if (r.asrSchool == AsrSchool.HANAFI) {
                        Text(tr(R.string.journey_hanafi), style = Txt.subheadline, color = Palette.primary)
                    } else {
                        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                            listOf(81.0 to "81 km (2 marhalah)", 89.0 to "89 km").forEachIndexed { i, (km, label) ->
                                SegmentedButton(state.prefs.musafirThresholdKm == km, { state.update { it.copy(musafirThresholdKm = km) } },
                                    SegmentedButtonDefaults.itemShape(i, 2),
                                    colors = SegmentedButtonDefaults.colors(activeContainerColor = Palette.primary.copy(alpha = 0.18f),
                                        activeContentColor = Palette.primary, inactiveContainerColor = Color.Transparent, inactiveContentColor = Palette.primary),
                                    icon = {}) { Text(label) }
                            }
                        }
                        Text(tr(R.string.journey_distanceHelp),
                            style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
                        Text(tr(R.string.journey_shafii),
                            style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
                    }
                    Text(tr(R.string.journey_straightLine), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
                    status?.let { Musafir.distanceCheck(it, r.musafirRules) }?.let { (counts, text) ->
                        // Re-key on the chosen distance so switching 81 km and 89 km visibly refreshes the answer.
                        AnimatedContent(targetState = counts to text, transitionSpec = { fadeIn() togetherWith fadeOut() }, label = "distance-check") { (ok, msg) ->
                            Row(
                                Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Palette.primary.copy(alpha = 0.06f)).padding(12.dp),
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                Icon(if (ok) Icons.Filled.CheckCircle else Icons.Filled.Cancel, null, Modifier.size(20.dp),
                                    tint = if (ok) Color(0xFF2E9E5B) else Color(0xFFE08A1E))
                                Text(msg, style = Txt.subheadlineSemibold, color = Palette.primary)
                            }
                        }
                    }
                }
            }
            if (state.prefs.musafirEnabled && (status?.isTraveller == true || status is Musafir.Status.Settled)) NewJourneyCard(state)
            if (state.prefs.musafirEnabled && (status?.isTraveller == true || state.prefs.stayLonger)) StayCard(state)
            if (state.prefs.musafirEnabled && r.asrSchool != AsrSchool.HANAFI && status?.isTraveller == true) JoinCard(state)
            GlassCard {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text(tr(R.string.settings_musafirMode), style = Txt.headline, color = Palette.primary)
                        Text(tr(R.string.settings_musafirModeSub), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
                    }
                    Switch(state.prefs.musafirEnabled, { on -> state.update { it.copy(musafirEnabled = on) } })
                }
            }
            if (state.prefs.trip.isNotEmpty()) {
                SectionHeader(tr(R.string.journey_sectionTrips), tr(R.string.journey_sectionTripsSub))
                GlassCard {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("WHERE YOU'VE PRAYED", fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
                        state.prefs.trip.take(12).forEach { stop ->
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                Text(AsiaRegions.profile(stop.countryCode)?.flag ?: "🌏", fontSize = 18.sp)
                                Column(Modifier.weight(1f)) {
                                    Text(stop.countryName, style = Txt.subheadlineSemibold, color = Palette.primary)
                                    Text(stop.placeName, style = Txt.caption, color = Palette.primary.copy(alpha = 0.7f))
                                }
                                Text(DateTimeFormatter.ofPattern("d MMM yyyy", Locale.ENGLISH).format(Instant.ofEpochMilli(stop.arrived).atZone(r.zone)),
                                    style = Txt.caption, color = Palette.primary.copy(alpha = 0.75f))
                            }
                        }
                    }
                }
            }
            Text(tr(R.string.journey_notFatwa),
                style = Txt.caption, color = Palette.primary.copy(alpha = 0.7f))
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
private fun SectionHeader(title: String, sub: String?) {
    Column(Modifier.fillMaxWidth().padding(top = 8.dp)) {
        Text(title, style = Txt.title3, color = Palette.primary)
        if (sub != null) Text(sub, style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
    }
}

/** With the switch off the page says so plainly and offers to turn it on. */
@Composable
private fun MusafirOffCard(state: AppState) {
    GlassCard(padding = 20.dp) {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(tr(R.string.journey_musafirOffTitle), style = Txt.title3, color = Palette.primary)
            Text(tr(R.string.journey_musafirOffBody), style = Txt.body, color = Palette.primary.copy(alpha = 0.9f))
            CapsuleButton(tr(R.string.journey_musafirOffButton), style = Txt.subheadlineSemibold, background = Palette.primary.copy(alpha = 0.12f)) {
                state.update { it.copy(musafirEnabled = true) }
            }
        }
    }
}

/** A trip inside the same country (Makkah to Taif) starts a new stay count. Home does not change. */
@Composable
private fun NewJourneyCard(state: AppState) {
    GlassCard {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(tr(R.string.journey_newJourney).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
            Text(tr(R.string.journey_newJourneyHelp, "km" to state.resolver.musafirRules.thresholdKm.toInt()), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
            CapsuleButton(tr(R.string.journey_newJourneyButton), style = Txt.subheadlineSemibold, background = Palette.primary.copy(alpha = 0.12f)) { state.startNewJourney() }
        }
    }
}

/** How long they will stay, so the 3 day rule follows their plan and not just a guess. */
@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
private fun StayCard(state: AppState) {
    val max = state.resolver.musafirRules.maxStayDays
    GlassCard {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(tr(R.string.journey_stayTitle).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                listOf(false to tr(R.string.journey_stayShort, "max" to max), true to tr(R.string.journey_stayLong, "max" to max)).forEachIndexed { i, (longer, label) ->
                    SegmentedButton(state.prefs.stayLonger == longer, { state.update { it.copy(stayLonger = longer) } },
                        SegmentedButtonDefaults.itemShape(i, 2),
                        colors = SegmentedButtonDefaults.colors(activeContainerColor = Palette.primary.copy(alpha = 0.18f),
                            activeContentColor = Palette.primary, inactiveContainerColor = Color.Transparent, inactiveContentColor = Palette.primary),
                        icon = {}) { Text(label) }
                }
            }
            Text(tr(R.string.journey_stayHelp), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
        }
    }
}

@Composable
private fun JoinCard(state: AppState) {
    val choices = listOf(JoinChoice.EARLY to tr(R.string.join_early), JoinChoice.LATER to tr(R.string.join_later))
    var niat by remember { mutableStateOf(false) }
    val chosen = state.prefs.joinChoice
    GlassCard {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(tr(R.string.join_title).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
            Text(tr(R.string.join_sub), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
            // Two buttons. Neither is on until chosen, and tapping the chosen one again switches it off.
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                choices.forEach { (choice, label) ->
                    val on = chosen == choice
                    Box(
                        Modifier.weight(1f).heightIn(min = 48.dp).clip(RoundedCornerShape(14.dp))
                            .background(Palette.primary.copy(alpha = if (on) 0.18f else 0.06f))
                            .border(2.dp, if (on) Palette.primary else Color.Transparent, RoundedCornerShape(14.dp))
                            .clickable { state.update { it.copy(joinChoice = if (on) JoinChoice.NONE else choice) } },
                        contentAlignment = Alignment.Center,
                    ) { Text(label, style = Txt.subheadlineSemibold, color = Palette.primary) }
                }
            }
            Text(tr(when (chosen) {
                JoinChoice.NONE -> R.string.join_noneHelp
                JoinChoice.EARLY -> R.string.join_earlyHelp
                JoinChoice.LATER -> R.string.join_laterHelp
            }), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
            if (chosen != JoinChoice.NONE) {
                Text(tr(R.string.join_done), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.85f))
                CapsuleButton(tr(R.string.join_niatOpen), style = Txt.subheadlineSemibold, background = Palette.primary.copy(alpha = 0.12f)) { niat = true }
            }
        }
    }
    if (niat) AppSheet(onDismiss = { niat = false }) { NiatSheetContent(state) }
}

/** The niat for both pairs, words only. Shown from the Joining prayers card. */
@Composable
private fun NiatSheetContent(state: AppState) {
    val r = state.resolver
    val choice = state.prefs.joinChoice
    Column(Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(tr(R.string.niat_title), style = Txt.title3, color = Palette.primary)
        if (choice == JoinChoice.NONE) {
            Text(tr(R.string.niat_none), style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
        } else {
            listOf(Niat.Duo.ZUHR, Niat.Duo.MAGHRIB).forEach { duo ->
                val (a, b) = Niat.prayers(duo, choice)
                val names = "first" to a.prayer.name(r.naming)
                GlassCard {
                    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        if (choice == JoinChoice.LATER) {
                            val (ar, rumi) = Niat.delay(duo)
                            Text(tr(R.string.niat_delayTitle).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
                            Text(tr(R.string.niat_delayHint, names, "second" to b.prayer.name(r.naming)), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.8f))
                            Text(ar, fontSize = 22.sp, color = Palette.primary, textAlign = TextAlign.End, modifier = Modifier.fillMaxWidth())
                            Text(rumi, style = Txt.subheadline, color = Palette.primary)
                            Text(tr(R.string.niat_delayMeaning, names, "second" to b.prayer.name(r.naming)), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
                        }
                        Text(tr(R.string.niat_prayersTitle).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.primary.copy(alpha = 0.7f))
                        listOf(a to R.string.niat_first, b to R.string.niat_second).forEach { (line, label) ->
                            Text(tr(label, "name" to line.prayer.name(r.naming)), style = Txt.subheadlineSemibold, color = Palette.primary)
                            Text(line.arabic, fontSize = 22.sp, color = Palette.primary, textAlign = TextAlign.End, modifier = Modifier.fillMaxWidth())
                            Text(line.rumi, style = Txt.subheadline, color = Palette.primary)
                            Text(tr(R.string.niat_meaning, "prayer" to line.prayer.name(r.naming), "rakaat" to line.rakaat,
                                "when" to tr(if (choice == JoinChoice.EARLY) R.string.niat_whenEarly else R.string.niat_whenLater)),
                                style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
                        }
                    }
                }
            }
            Text(tr(R.string.niat_heart), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.7f))
        }
    }
}

/** Each prayer on its own line: how many rakaat, and what it joins with. */
@Composable
private fun PlanTable(state: AppState) {
    val r = state.resolver
    val rows = Musafir.plan(r.musafirRules, r.naming)
    Column {
        rows.forEachIndexed { i, row ->
            Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.Top) {
                Column(Modifier.weight(1f)) {
                    Text(row.name, style = Txt.headline, color = Palette.primary)
                    Text(row.join, style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
                }
                Column(horizontalAlignment = Alignment.End) {
                    Text(row.rakaat, style = Txt.headline, color = Palette.primary)
                    Text(row.change, style = Txt.footnote, color = Palette.primary.copy(alpha = 0.75f))
                }
            }
            if (i < rows.lastIndex) HorizontalDivider(color = Palette.primary.copy(alpha = 0.12f))
        }
    }
}

@Composable
private fun JoinPair(state: AppState, a: Prayer, b: Prayer, na: Int, nb: Int, range: String) {
    val r = state.resolver
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(tr(R.string.journey_pairAnd, "a" to a.name(r.naming), "b" to b.name(r.naming)), style = Txt.headline, color = Palette.primary)
        Text(range, style = Txt.headline.copy(fontFeatureSettings = "tnum"), color = Palette.primary)
        Text(tr(R.string.journey_pairRakaat, "a" to a.name(r.naming), "na" to na, "b" to b.name(r.naming), "nb" to nb),
            style = Txt.footnote, color = Palette.primary.copy(alpha = 0.8f))
    }
}

/**
 * "Is Kuala Lumpur your home?" for a home the app only guessed (from where the
 * phone was when the app was first opened). Until it is answered, Journey and
 * the musafir line say nothing about travelling.
 */
@Composable
fun HomeQuestionCard(state: AppState) {
    val home = state.prefs.home ?: return
    if (state.prefs.homeConfirmed) return
    var pickingHome by remember { mutableStateOf(false) }
    if (pickingHome) AppSheet(onDismiss = { pickingHome = false }) { PlacesSheetContent(state, forHome = true) { pickingHome = false } }
    GlassCard(padding = 20.dp) {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Icon(Icons.Filled.Home, null, Modifier.size(30.dp), tint = Palette.primary)
                Text("Is ${home.name} your home?", style = Txt.title3, color = Palette.primary)
            }
            Text(tr(R.string.phone_homeGuess),
                style = Txt.subheadline, color = Palette.primary.copy(alpha = 0.85f))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                CapsuleButton("Yes, this is home", style = Txt.subheadlineSemibold, background = Palette.primary.copy(alpha = 0.2f)) { state.confirmHome() }
                CapsuleButton("Change home", style = Txt.subheadlineSemibold, background = Palette.primary.copy(alpha = 0.08f)) { pickingHome = true }
            }
        }
    }
}
