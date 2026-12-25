package com.prayertimesasia.app.ui.today

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.minTouch
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.theme.LocalSkyScheme
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.core.HaramJamaah
import com.prayertimesasia.core.JanazahText
import com.prayertimesasia.core.Prayer
import java.time.Duration
import java.time.Instant

/**
 * "Catch the jamaah" card, only inside the Masjidil Haram, Masjid Nabawi and Masjid Quba areas. One timeline in every state:
 * Tahajjud (Subuh only) or the lead up, Azan, Iqamah window, Janazah (no Janazah at Quba). Friday runs Azan, Khutbah, Jumaat, Janazah. Estimates, never an official time.
 * Muted gold on deep indigo (dark) or warm cream (light), never orange, never a dark filled button. Same card as ios HaramJamaahCard.swift.
 */
private val Gold = Color(0xFFE2B65A)
private val GoldHi = Color(0xFFF3DCA0)
private val dark: Boolean @Composable @ReadOnlyComposable get() = LocalSkyScheme.current.dark
private val GoldText: Color @Composable @ReadOnlyComposable get() = if (dark) Gold else Color(0xFF7A570A)
private val Ink: Color @Composable @ReadOnlyComposable get() = if (dark) Color.White else Color(0xFF141A45)
private val InkSoft: Color @Composable @ReadOnlyComposable get() = Ink.copy(alpha = if (dark) 0.78f else 0.72f)
/** Deep indigo in the dark, warm cream in the light, as on iPhone. */
private val Fill: List<Color> @Composable @ReadOnlyComposable
    get() = if (dark) listOf(Color(0xFF2A246B), Color(0xFF14163F)) else listOf(Color(0xFFFFFBF0), Color(0xFFFAF0D6))

@Composable
fun HaramJamaahCard(f: TodayFrame) {
    val state = f.state
    if (!state.prefs.haramCard || f.offset != 0) return
    val r = state.resolver
    val place = r.activePlace ?: return
    val site = HaramJamaah.site(place.coordinates) ?: return
    val now = f.now
    val ramadan = r.isRamadanDay(now)
    val phase = HaramJamaah.phase(now, f.day.times, site, r.isFriday(now), ramadan) ?: return
    var guide by rememberSaveable { mutableStateOf(false) }
    val shape = RoundedCornerShape(28.dp)
    val quba = site == HaramJamaah.Site.QUBA
    fun clock(i: Instant) = r.formatted(i)
    fun name(p: Prayer, friday: Boolean = false) = p.name(r.naming, friday)

    Column(
        Modifier.fillMaxWidth().padding(bottom = 16.dp).clip(shape)
            .background(Brush.linearGradient(Fill), shape)
            .border(1.dp, if (dark) Color.White.copy(alpha = 0.16f) else Color.Black.copy(alpha = 0.08f), shape)
            .padding(start = 20.dp, end = 12.dp, top = 14.dp, bottom = 16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            SiteMark(site)
            Text(tr(when (site) {
                HaramJamaah.Site.MAKKAH -> R.string.haram_titleMakkah
                HaramJamaah.Site.MADINAH -> R.string.haram_titleMadinah
                HaramJamaah.Site.QUBA -> R.string.haram_titleQuba
            }),
                Modifier.weight(1f).padding(horizontal = 10.dp), style = Txt.footnoteSemibold, color = InkSoft)
            Text(tr(R.string.haram_tag).uppercase(), style = Txt.captionSemibold.copy(letterSpacing = 1.sp), color = GoldText,
                modifier = Modifier.background(Gold.copy(alpha = 0.16f), CircleShape).padding(horizontal = 9.dp, vertical = 3.dp))
            Box(Modifier.minTouch().clip(CircleShape).clickable { state.update { it.copy(haramCard = false) } },
                contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Close, tr(R.string.haram_hide), Modifier.size(24.dp).background(Ink.copy(alpha = 0.12f), CircleShape).padding(6.dp), tint = InkSoft)
            }
        }
        Column(Modifier.padding(end = 8.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            when (phase) {
                is HaramJamaah.Phase.BeforeAzan -> {
                    val g = HaramJamaah.gap(phase.prayer, site, ramadan) ?: HaramJamaah.Gap(14, 20)
                    val imsak = phase.azan.minus(HaramJamaah.imsakBefore)
                    val sahur = ramadan && phase.prayer == Prayer.FAJR && now.isBefore(imsak)
                    if (sahur) Kicker(tr(R.string.haram_sahurTitle)) else if (phase.firstCall && !ramadan) Kicker(tr(R.string.haram_tahajjud))
                    Big(if (sahur) tr(R.string.haram_sahurEnds, "time" to short(Duration.between(now, imsak)))
                        else tr(R.string.haram_azanIn, "name" to name(phase.prayer), "time" to short(Duration.between(now, phase.azan))))
                    Soft(if (sahur) tr(R.string.haram_sahurBody, "imsak" to clock(imsak), "name" to name(phase.prayer), "azan" to clock(phase.azan))
                        else if (phase.firstCall && !ramadan) tr(R.string.haram_tahajjudBody)
                        else if (g.single) tr(R.string.haram_oneBefore, "n" to g.low)
                        else tr(R.string.haram_beforeBody, "low" to g.low, "high" to g.high))
                    Timeline(r, HaramJamaah.line(phase.prayer, phase.azan, site, ramadan), phase.prayer, site, ramadan, now)
                }
                is HaramJamaah.Phase.Waiting -> {
                    val g = HaramJamaah.gap(phase.prayer, site, ramadan) ?: HaramJamaah.Gap(14, 20)
                    val highLeft = HaramJamaah.minutesLeft(phase.latest, now)
                    val lowLeft = HaramJamaah.minutesLeft(phase.earliest, now)
                    Big(if (g.single) tr(R.string.haram_oneLeft, "n" to highLeft)
                        else if (!now.isBefore(phase.earliest) || phase.nearly) tr(R.string.haram_upTo, "to" to highLeft)
                        else tr(R.string.haram_minLeft, "from" to lowLeft, "to" to highLeft))
                    Soft(if (phase.nearly) tr(R.string.haram_nearBody)
                        else if (g.single) tr(R.string.haram_oneWait, "n" to g.low)
                        else tr(R.string.haram_waitBody, "low" to g.low, "high" to g.high))
                    Timeline(r, HaramJamaah.line(phase.prayer, phase.azan, site, ramadan), phase.prayer, site, ramadan, now)
                }
                is HaramJamaah.Phase.Passed -> {
                    val early = !now.isAfter(phase.latest.plus(HaramJamaah.afterGrace))
                    // Ramadan Isyak goes on to Janazah (not at Masjid Quba) and Taraweeh.
                    val (title, body) = when {
                        !(ramadan && phase.prayer == Prayer.ISHA) || (quba && early) -> R.string.haram_passed to R.string.haram_passedBody
                        early -> R.string.haram_janazahThenTaraweeh to R.string.haram_janazahThenTaraweehBody
                        else -> R.string.haram_taraweehNow to R.string.haram_taraweehBody
                    }
                    Big(tr(title))
                    Soft(tr(body))
                    Timeline(r, HaramJamaah.line(phase.prayer, phase.azan, site, ramadan), phase.prayer, site, ramadan, now)
                }
                is HaramJamaah.Phase.Friday -> {
                    val jumaat = name(Prayer.DHUHR, true)
                    when (phase.part) {
                        HaramJamaah.FridayPart.BEFORE -> {
                            Big(tr(R.string.haram_azanIn, "name" to jumaat, "time" to short(Duration.between(now, phase.azan))))
                            Soft(tr(R.string.haram_fridayBefore))
                        }
                        HaramJamaah.FridayPart.AZAN -> { Big(tr(R.string.haram_fridayAzan)); Soft(tr(R.string.haram_fridayAzanBody)) }
                        HaramJamaah.FridayPart.KHUTBAH -> { Big(tr(R.string.haram_fridayKhutbah)); Soft(tr(R.string.haram_fridayKhutbahBody, "name" to jumaat)) }
                    }
                    Timeline(r, HaramJamaah.fridayLine(phase.azan, site), Prayer.DHUHR, site, ramadan, now)
                }
            }
            // The Qiyam line: Isyak only, in the last 10 nights of Ramadan.
            val isIsha = (phase as? HaramJamaah.Phase.Waiting)?.prayer == Prayer.ISHA || (phase as? HaramJamaah.Phase.Passed)?.prayer == Prayer.ISHA
            if (!quba && ramadan && r.hijriOf(now).day >= 21 && isIsha) Pill(tr(R.string.haram_qiyam))
            // No Janazah prayer at Masjid Quba, it is taken to Masjid Nabawi. Its card says the reward of praying there.
            if (quba) Pill(tr(R.string.haram_qubaNote), tr(R.string.haram_qubaSource))
            else {
                Pill(tr(R.string.haram_janazah))
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Gold.copy(alpha = 0.16f)).clickable { guide = true }
                        .padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(tr(R.string.haram_guideLink), Modifier.weight(1f), style = Txt.subheadlineSemibold, color = Ink)
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = GoldText)
                }
            }
            Text(tr(if (quba) R.string.haram_estimateQuba else R.string.haram_estimate), style = Txt.caption, color = InkSoft.copy(alpha = 0.85f), modifier = Modifier.padding(top = 4.dp))
        }
    }
    if (guide) JanazahGuideSheet { guide = false }
}

/** The Ka'bah for Makkah, the green dome for Madinah, the white dome for Quba, in a gold ringed badge. Same marks as ios HaramJamaahCard.swift. */
@Composable
private fun SiteMark(site: HaramJamaah.Site) {
    if (site == HaramJamaah.Site.QUBA) return QubaMark()
    Canvas(Modifier.size(34.dp).background(Gold.copy(alpha = if (dark) 0.16f else 0.22f), CircleShape).border(1.dp, Gold.copy(alpha = 0.8f), CircleShape)) {
        val s = (if (site == HaramJamaah.Site.MAKKAH) 18.dp else 22.dp).toPx()
        val o = Offset((size.width - s) / 2, (size.height - s) / 2)
        /** A box centred at (x, y), all as parts of the mark's own size. */
        fun box(c: Color, x: Float, y: Float, w: Float, h: Float, round: Float = 0f) =
            drawRoundRect(c, o + Offset(s * (x - w / 2), s * (y - h / 2)), Size(s * w, s * h), CornerRadius(s * round))
        if (site == HaramJamaah.Site.MAKKAH) {
            box(Color(0xFF111111), 0.5f, 0.5f, 1f, 1f, 0.14f)
            box(Gold, 0.5f, 0.34f, 1f, 0.12f)
        } else {
            drawCircle(Color(0xFF2E7D54), s * 0.33f, o + Offset(s * 0.5f, s * 0.60f))
            box(Color(0xFFF2EBD9), 0.5f, 0.76f, 0.84f, 0.32f, 0.06f)
            box(Gold, 0.5f, 0.62f, 0.84f, 0.05f)
            box(Gold, 0.5f, 0.20f, 0.06f, 0.18f, 0.03f)
        }
    }
}

private val qubaMinarets = PathParser().parsePathString("M6.4 31V14.6h-.5v-1.1h.7v-2.3L8 8l1.4 3.2v2.3h.7v1.1h-.5V31zM33.6 31V14.6h.5v-1.1h-.7v-2.3L32 8l-1.4 3.2v2.3h-.7v1.1h.5V31z").toPath()
private val qubaSideDomes = PathParser().parsePathString("M10.9 25a3.6 3.8 0 0 1 7.2 0zM21.9 25a3.6 3.8 0 0 1 7.2 0z").toPath()
private val qubaDome = PathParser().parsePathString("M12.9 24.6c-.6-4.9 2.6-8.3 7.1-9.4 4.5 1.1 7.7 4.5 7.1 9.4z").toPath()
private val qubaRibs = PathParser().parsePathString("M20 15.6V24.5M19.3 15.9c-2.1 2-3 5-2.9 8.6M20.7 15.9c2.1 2 3 5 2.9 8.6").toPath()
private val qubaWall = PathParser().parsePathString("M4 34V25.4h1.6v-1h1.6v1h1.6v-1h1.6v1H12v-1h1.6v1h1.6v-1h1.6v1h1.6v-1H20v1h1.6v-1h1.6v1h1.6v-1h1.6v1H28v-1h1.6v1h1.6v-1h1.6v1h1.6v-1H36V34z").toPath()
private val qubaDoors = PathParser().parsePathString("M18 34v-3.6a2 2 0 0 1 4 0V34zM11.8 34v-2.4a1.3 1.3 0 0 1 2.6 0V34zM25.6 34v-2.4a1.3 1.3 0 0 1 2.6 0V34z").toPath()

/** Masjid Quba: the white ribbed dome, white minarets and stepped wall, on a 40 by 40 grid. Same shapes as web/src/ui/HaramJamaah.tsx. */
@Composable
private fun QubaMark() {
    Canvas(Modifier.size(34.dp).clip(CircleShape).background(Color(0xFF7F9CC4)).border(1.dp, Gold.copy(alpha = 0.8f), CircleShape)) {
        scale(size.width / 40f, size.height / 40f, Offset.Zero) {
            drawPath(qubaMinarets, Color.White)
            drawPath(qubaSideDomes, Color(0xFFE9EFF8))
            drawPath(qubaDome, Color.White)
            drawPath(qubaRibs, Color(0xFFB9C7DC), style = Stroke(0.7f))
            drawRoundRect(Gold, Offset(19.5f, 11.6f), Size(1f, 4f), CornerRadius(0.5f))
            drawPath(qubaWall, Color(0xFFF7F3E8))
            drawRect(Color(0xFFDCCBA0), Offset(0f, 33.8f), Size(40f, 7f))
            drawPath(qubaDoors, Color(0xFF8A7A55))
        }
    }
}

@Composable private fun Kicker(text: String) = Text(text, style = Txt.footnoteSemibold, color = GoldText)
@Composable private fun Big(text: String) = Text(text, style = Txt.largeTitle.copy(fontSize = 34.sp, lineHeight = 40.sp), color = Ink)
@Composable private fun Soft(text: String) = Text(text, style = Txt.subheadline, color = InkSoft)

@Composable
private fun Pill(text: String, source: String? = null) {
    Column(Modifier.fillMaxWidth().background(Gold.copy(alpha = 0.12f), RoundedCornerShape(16.dp)).padding(horizontal = 14.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(text, style = Txt.footnote, color = InkSoft)
        if (source != null) Text(source, style = Txt.caption.copy(fontSize = 11.sp), color = InkSoft.copy(alpha = 0.85f))
    }
}

/** "9m", "1h 8m". Under a minute shows "1m" so it never reads 0. */
private fun short(d: Duration): String {
    val mins = maxOf(1L, Math.ceil(d.toMillis() / 60000.0).toLong())
    return if (mins >= 60) "${mins / 60}h ${mins % 60}m" else "${mins}m"
}

/** One look in every state: equal parts, one glowing dot. The parts come from core HaramJamaah.kt. */
@Composable
private fun Timeline(r: com.prayertimesasia.core.Resolver, line: HaramJamaah.Line, prayer: Prayer, site: HaramJamaah.Site, ramadan: Boolean, now: Instant) {
    val quba = site == HaramJamaah.Site.QUBA
    val (seg, along) = line.position(now)
    val pos = along.toFloat()
    val count = line.steps.size
    val labels: List<Pair<String, String>> = line.steps.mapIndexed { i, step ->
        val time = r.formatted(line.marks[i])
        when (step) {
            HaramJamaah.Step.LEAD -> tr(when {
                prayer != Prayer.FAJR -> R.string.haram_nodeReady
                ramadan -> R.string.haram_nodeSahur
                quba -> R.string.haram_nodeReady
                else -> R.string.haram_nodeTahajjud
            }) to time
            HaramJamaah.Step.AZAN -> tr(R.string.haram_nodeAzanName) to time
            HaramJamaah.Step.IQAMAH -> tr(R.string.haram_nodeJamaahName) to
                if (quba) tr(R.string.haram_oneAt, "time" to time) else tr(R.string.haram_nodeRange, "from" to time, "to" to r.formatted(line.marks[i + 1]))
            HaramJamaah.Step.JANAZAH -> tr(R.string.haram_nodeJanazah) to tr(R.string.haram_nodeJanazahNote)
            HaramJamaah.Step.TARAWEEH -> tr(R.string.haram_nodeTaraweeh) to if (quba) "" else tr(R.string.haram_nodeAfterJanazah)
            HaramJamaah.Step.KHUTBAH -> tr(R.string.haram_nodeKhutbah) to tr(R.string.haram_nodeAfterAzan)
            HaramJamaah.Step.JUMAAT -> Prayer.DHUHR.name(r.naming, true) to tr(R.string.haram_nodeAfterKhutbah)
        }
    }
    Column(Modifier.padding(top = 6.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        BoxWithConstraints(Modifier.fillMaxWidth().height(14.dp)) {
            val w = maxWidth
            Box(Modifier.align(Alignment.CenterStart).fillMaxWidth().height(6.dp).background(InkSoft.copy(alpha = 0.16f), CircleShape))
            Box(Modifier.align(Alignment.CenterStart).fillMaxWidth(pos.coerceAtLeast(0.02f)).height(6.dp)
                .background(Brush.horizontalGradient(listOf(Gold.copy(alpha = 0.55f), Gold)), CircleShape))
            for (i in 1 until count) Box(Modifier.align(Alignment.CenterStart).offset(x = w * i / count - 1.dp).size(width = 2.dp, height = 12.dp).background(Gold.copy(alpha = 0.5f)))
            Box(Modifier.align(Alignment.CenterStart).offset(x = (w * pos - 7.dp).coerceAtLeast(0.dp)).size(14.dp).background(GoldHi, CircleShape))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            labels.forEachIndexed { i, (title, sub) ->
                Column(Modifier.weight(1f)) {
                    Text(title, style = Txt.caption, fontWeight = if (i == seg) FontWeight.Bold else FontWeight.Medium, color = if (i == seg) GoldText else InkSoft)
                    Text(sub, style = Txt.caption.copy(fontSize = 11.sp), color = InkSoft.copy(alpha = 0.85f))
                }
            }
        }
    }
}

/** How to pray Janazah: short steps first, "Show more" gives Arabic, rumi and the meaning. Group is the usual case, so it comes first. */
@Composable
private fun JanazahGuideSheet(onDismiss: () -> Unit) = AppSheet(onDismiss) { JanazahGuideContent() }

/** The page itself, without the sheet, so the screenshot tests can draw it. */
@Composable
internal fun JanazahGuideContent(startOpen: Boolean = false) {
    // Step 3 has two choices: the short dua, or the full one.
    var fullDua by rememberSaveable { mutableStateOf(false) }
    // Step 4 has two choices: the recommended dua, or a simple one most people know.
    var simple by rememberSaveable { mutableStateOf(false) }
    var more by rememberSaveable { mutableStateOf(startOpen) }
    var who by rememberSaveable { mutableStateOf(JanazahText.Gender.GROUP) }
    Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(tr(R.string.janazah_title), style = Txt.title3)
        Text(tr(R.string.janazah_intro), style = Txt.subheadline, color = com.prayertimesasia.app.ui.theme.Palette.secondary)
        val short = listOf(R.string.janazah_s1t to R.string.janazah_s1n, R.string.janazah_s2t to R.string.janazah_s2n, R.string.janazah_s3t to R.string.janazah_s3n,
            R.string.janazah_s4t to R.string.janazah_s4n, R.string.janazah_s5t to R.string.janazah_s5n)
        short.forEachIndexed { i, (t, n) ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Badge("${i + 1}")
                Column { Text(tr(t), style = Txt.bodySemibold); Text(tr(n), style = Txt.footnote, color = com.prayertimesasia.app.ui.theme.Palette.secondary) }
            }
        }
        Text(tr(if (more) R.string.janazah_less else R.string.janazah_more), style = Txt.bodySemibold, textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth().minTouch().clip(RoundedCornerShape(14.dp)).background(Gold.copy(alpha = 0.22f)).clickable { more = !more }.padding(vertical = 12.dp).wrapContentHeight())
        if (more) {
            Choices(listOf(JanazahText.Gender.GROUP to R.string.janazah_group, JanazahText.Gender.MAN to R.string.janazah_man, JanazahText.Gender.WOMAN to R.string.janazah_woman), who) { who = it }
            val steps = listOf(
                Triple(R.string.janazah_s1t, JanazahText.FATIHAH, R.string.janazah_m1), Triple(R.string.janazah_s2t, JanazahText.SELAWAT, R.string.janazah_m2),
                Triple(R.string.janazah_s3t, if (fullDua) JanazahText.deceased(who) else JanazahText.short(who), if (fullDua) R.string.janazah_m3 else R.string.janazah_m3short), Triple(R.string.janazah_s4t, if (simple) JanazahText.ALT else JanazahText.all(who), if (simple) R.string.janazah_altm else R.string.janazah_m4),
                Triple(R.string.janazah_s5t, JanazahText.SALAM, R.string.janazah_m5),
            )
            steps.forEachIndexed { i, (t, line, m) ->
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Badge("${i + 1}")
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(tr(t), style = Txt.footnoteSemibold, color = com.prayertimesasia.app.ui.theme.Palette.goldText)
                        if (i == 2) Choices(listOf(false to R.string.janazah_short, true to R.string.janazah_full), fullDua) { fullDua = it }
                        if (i == 3) Choices(listOf(false to R.string.janazah_recommended, true to R.string.janazah_simple), simple) { simple = it }
                        if (i == 0) {
                            Text(tr(R.string.niat_title), style = Txt.subheadlineSemibold)
                            LineText(JanazahText.niat(who), tr(R.string.janazah_niatm))
                            Text(tr(R.string.niat_heart), style = Txt.footnote, color = com.prayertimesasia.app.ui.theme.Palette.secondary)
                            Text(tr(R.string.janazah_fatihah), Modifier.padding(top = 8.dp), style = Txt.subheadlineSemibold)
                        }
                        LineText(line, tr(m))
                    }
                }
            }
            Text(tr(R.string.janazah_source), style = Txt.caption, color = com.prayertimesasia.app.ui.theme.Palette.secondary)
        }
        Spacer(Modifier.height(24.dp))
    }
}

/** Arabic, rumi and meaning, one under the other. */
@Composable
private fun LineText(line: JanazahText.Line, meaning: String) {
    Text(line.ar, fontSize = 22.sp, lineHeight = 36.sp, textAlign = TextAlign.Right, style = Txt.body.copy(textDirection = TextDirection.Rtl), modifier = Modifier.fillMaxWidth())
    Text(line.ru, style = Txt.bodySemibold)
    Text(meaning, style = Txt.footnote, color = com.prayertimesasia.app.ui.theme.Palette.secondary)
}

/** A row of equal pills, one of them on. */
@Composable
private fun <T> Choices(options: List<Pair<T, Int>>, selected: T, onPick: (T) -> Unit) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        options.forEach { (value, label) ->
            Text(tr(label), Modifier.weight(1f).minTouch().clip(RoundedCornerShape(12.dp))
                .background(Gold.copy(alpha = if (selected == value) 0.35f else 0.1f)).clickable { onPick(value) }.padding(vertical = 10.dp).wrapContentHeight(),
                textAlign = TextAlign.Center, style = Txt.subheadlineSemibold)
        }
    }
}

@Composable
private fun Badge(text: String) {
    Text(text, Modifier.size(28.dp).background(Gold.copy(alpha = 0.22f), CircleShape).padding(top = 4.dp), textAlign = TextAlign.Center,
        style = Txt.footnoteSemibold, color = com.prayertimesasia.app.ui.theme.Palette.goldText)
}
