package com.prayertimesasia.app.ui.qibla

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.DashPathEffect
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Undo
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.KaabaSheet
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.LookButton
import com.prayertimesasia.app.ui.components.LookIcons
import com.prayertimesasia.app.ui.components.lookCard
import com.prayertimesasia.app.ui.components.lookText
import com.prayertimesasia.app.ui.components.word
import com.prayertimesasia.app.ui.theme.LocalLook
import com.prayertimesasia.app.ui.theme.LocalSkyScheme
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.core.Coordinates
import com.prayertimesasia.core.Geo
import com.prayertimesasia.core.Kaaba
import com.prayertimesasia.core.KaabaGlobe
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.text.NumberFormat
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.max

/*
 * Journey to the Kaaba, as on the web app (web/src/ui/KaabaJourney.tsx). Once in a long
 * while someone sets out for Umrah or Hajj: they start the journey on the Qibla screen, tap
 * I'm here in each new city (the app asks once if they forget), and end with a card worth
 * sharing: a drawn globe with the route, never a photo. Everything stays on this phone
 * until they share it.
 */

// MARK: Words

private fun Context.locale(): Locale = resources.configuration.locales[0] ?: Locale.getDefault()

private fun Context.num(n: Number, digits: Int = 0): String =
    NumberFormat.getNumberInstance(locale()).apply { maximumFractionDigits = digits }.format(n)

/** "4,330 km" far away, "about 200 m" at the end. */
internal fun Context.kaabaDist(km: Double): String {
    val r = Kaaba.rounded(km)
    return if (r.m != null) word(R.string.kaaba_aboutM, "n" to num(r.m!!))
    else word(R.string.common_km, "n" to num(r.km ?: 0.0, 1))
}

private fun Context.stopName(st: Kaaba.Stop): String = when (st.kind) {
    Kaaba.StopKind.HARAM -> word(R.string.kaaba_haram)
    Kaaba.StopKind.KAABA -> word(R.string.kaaba_kaaba)
    else -> st.name
}

private fun Context.kindWord(k: Kaaba.Kind): String = word(when (k) {
    Kaaba.Kind.UMRAH -> R.string.kaaba_umrah
    Kaaba.Kind.HAJJ -> R.string.kaaba_hajj
    Kaaba.Kind.VISIT -> R.string.kaaba_visit
})

private fun Context.date(ms: Long, pattern: String): String =
    DateTimeFormatter.ofPattern(pattern, locale()).format(Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault()))

/** Where the route is drawn from: every stop but the Kaaba itself. */
private fun Context.globeStops(j: Kaaba.Journey): List<Pair<String, Coordinates>> =
    j.stops.filter { it.kind != Kaaba.StopKind.KAABA }.map { stopName(it) to it.coordinates }

// MARK: The globe, drawn the same way on screen and on the share card

internal object KaabaArt {
    private var rings: List<DoubleArray>? = null

    /** Natural Earth 110m land, rounded to half a degree (public domain). Read once. */
    fun land(context: Context): List<DoubleArray> = rings ?: runCatching {
        val text = context.resources.openRawResource(R.raw.kaaba_land).bufferedReader().use { it.readText() }
        val arr = org.json.JSONArray(text)
        List(arr.length()) { i -> arr.getJSONArray(i).let { r -> DoubleArray(r.length()) { r.getDouble(it) } } }
    }.getOrDefault(emptyList()).also { rings = it }

    class Colors(
        val halo: Int, val sea0: Int, val sea1: Int, val land: Int, val grid: Int, val been: Int, val toGo: Int,
        val dotStroke: Int, val city: Int, val cityHalo: Int, val country: Int,
    )

    const val GOLD = 0xFFE2B65A.toInt()
    const val NAVY = 0xFF151A45.toInt()

    fun colors(dark: Boolean) = if (dark) Colors(
        halo = 0x1FE2B65A, sea0 = 0xFF2A3790.toInt(), sea1 = 0xFF121846.toInt(), land = 0xFF3D4A98.toInt(), grid = 0x12FFFFFF,
        been = GOLD, toGo = 0x99FFFFFF.toInt(), dotStroke = GOLD, city = 0xFFFFFFFF.toInt(), cityHalo = 0x990A0E28.toInt(), country = 0x73FFFFFF,
    ) else Colors(
        halo = 0x1FB8862A, sea0 = 0xFFDFE7F7.toInt(), sea1 = 0xFFB9C7E6.toInt(), land = 0xFFF8F6EF.toInt(), grid = 0x14151A45,
        been = 0xFFB8862A.toInt(), toGo = 0x80151A45.toInt(), dotStroke = 0xFFB8862A.toInt(), city = NAVY, cityHalo = 0xD9FFFFFF.toInt(), country = 0x66151A45,
    )

    private fun path(pts: List<KaabaGlobe.Pt>, close: Boolean = false) = Path().apply {
        pts.forEachIndexed { i, p -> if (i == 0) moveTo(p.x.toFloat(), p.y.toFloat()) else lineTo(p.x.toFloat(), p.y.toFloat()) }
        if (close) close()
    }

    /**
     * Draws the globe into a [size] square at the canvas origin: land, a light grid, the
     * route on the real great circle (solid where they have been, dashed where they are
     * going), a dot and a name at each stop, a few country names and the Ka'bah.
     */
    fun drawGlobe(
        c: android.graphics.Canvas, size: Float, stops: List<Pair<String, Coordinates>>, arrived: Boolean,
        rings: List<DoubleArray>, col: Colors, locale: Locale, countries: Boolean = true,
    ) {
        val s = size.toDouble()
        val u = size / 300f // the web draws at about 300 px: line widths scale from there
        val v = KaabaGlobe.viewFor(stops.map { it.second }, s)
        val cx = v.cx.toFloat(); val cy = v.cy.toFloat(); val r = v.r.toFloat()
        val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND }

        fill.color = col.halo
        c.drawCircle(cx, cy, r + 6 * u, fill)
        // The sea: lit from the upper left, as the web's radial gradient (38%, 32%, 75% of the globe's box).
        fill.shader = RadialGradient(cx - r + 0.76f * r, cy - r + 0.64f * r, 1.5f * r, col.sea0, col.sea1, Shader.TileMode.CLAMP)
        c.drawCircle(cx, cy, r, fill)
        fill.shader = null

        c.save()
        c.clipPath(Path().apply { addCircle(cx, cy, r, Path.Direction.CW) })
        line.color = col.grid; line.strokeWidth = max(1f, u)
        KaabaGlobe.grid(v).forEach { c.drawPath(path(it), line) }
        fill.color = col.land
        val landPath = Path().apply { fillType = Path.FillType.EVEN_ODD }
        KaabaGlobe.land(v, rings).forEach { landPath.addPath(path(it, close = true)) }
        c.drawPath(landPath, fill)

        val route = KaabaGlobe.route(v, stops.map { it.second }, arrived)
        line.color = col.toGo; line.strokeWidth = 2.2f * u; line.pathEffect = DashPathEffect(floatArrayOf(5 * u, 6 * u), 0f)
        route.toGo.forEach { c.drawPath(path(it), line) }
        line.pathEffect = null
        line.color = col.been; line.strokeWidth = 3.5f * u
        route.been.forEach { c.drawPath(path(it), line) }

        // Names: the Ka'bah mark stays clear, then stops, then countries where there is room.
        val k = KaabaGlobe.project(v, Geo.kaaba)
        val labels = KaabaGlobe.Labels(v, s)
        labels.reserve(k.x - s / 30, k.y + s / 30, s / 15, s / 15)
        val bold = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val fs = size / 26f
        val city = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = bold; textSize = fs; color = col.city }
        val cityHalo = Paint(city).apply { style = Paint.Style.STROKE; strokeWidth = 3 * u; color = col.cityHalo; strokeJoin = Paint.Join.ROUND }
        class Label(val text: String, val x: Float, val y: Float, val paint: Paint, val halo: Paint?)
        val drawn = mutableListOf<Label>()
        for ((name, at) in stops) {
            val p = KaabaGlobe.project(v, at)
            val w = city.measureText(name).toDouble()
            val left = p.x > v.cx
            val x = if (left) p.x - 8 * u - w else p.x + 8 * u
            val y = p.y + fs * 0.35
            if (labels.fits(x, y, w, fs.toDouble())) drawn += Label(name, x.toFloat(), y.toFloat(), city, cityHalo)
        }
        val countryLabels = mutableListOf<Label>()
        if (countries && rings.isNotEmpty()) {
            val cfs = size / 34f
            val cp = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD); textSize = cfs; color = col.country; letterSpacing = 0.08f }
            for ((code, la, lo) in KaabaGlobe.countryLabels) {
                if (countryLabels.size >= 8) break
                val p = KaabaGlobe.project(v, lo, la)
                if (p.front < 0.45) continue
                val name = Locale("", code).getDisplayCountry(locale).ifEmpty { code }.uppercase(locale)
                val w = cp.measureText(name).toDouble()
                if (labels.fits(p.x - w / 2, p.y + cfs * 0.35, w, cfs.toDouble())) {
                    countryLabels += Label(name, (p.x - w / 2).toFloat(), (p.y + cfs * 0.35).toFloat(), cp, null)
                }
            }
        }
        countryLabels.forEach { c.drawText(it.text, it.x, it.y, it.paint) }

        fill.color = 0xFFFFFFFF.toInt()
        line.color = col.dotStroke; line.strokeWidth = 2.5f * u
        for ((_, at) in stops) {
            val p = KaabaGlobe.project(v, at)
            c.drawCircle(p.x.toFloat(), p.y.toFloat(), size / 70f, fill)
            c.drawCircle(p.x.toFloat(), p.y.toFloat(), size / 70f, line)
        }
        drawn.forEach { l -> l.halo?.let { c.drawText(l.text, l.x, l.y, it) }; c.drawText(l.text, l.x, l.y, l.paint) }

        // The Ka'bah: a black cube with its gold band.
        val h = size / 44f
        val box = RectF(k.x.toFloat() - h, k.y.toFloat() - h, k.x.toFloat() + h, k.y.toFloat() + h)
        fill.color = 0xFF111111.toInt()
        c.drawRoundRect(box, size / 160f, size / 160f, fill)
        line.color = 0xFFFFFFFF.toInt(); line.strokeWidth = max(1f, u * 0.8f)
        c.drawRoundRect(box, size / 160f, size / 160f, line)
        fill.color = GOLD
        c.drawRect(box.left, k.y.toFloat() - size / 120f, box.right, k.y.toFloat() - size / 120f + size / 110f, fill)
        c.restore()
    }

    /** A drawn card, 1080 by 1350: the globe with the route, the distance and a few numbers. No photos, no names of people. */
    fun card(context: Context, j: Kaaba.Journey, now: Long): Bitmap {
        val w = 1080; val h = 1350
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = android.graphics.Canvas(bmp)
        val bg = Paint().apply { shader = LinearGradient(0f, 0f, 0f, h.toFloat(), NAVY, 0xFF0A0D2A.toInt(), Shader.TileMode.CLAMP) }
        c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), bg)
        val bold = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        val medium = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        fun text(s: String, y: Float, size: Float, color: Int, face: Typeface) {
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.CENTER; textSize = size; this.color = color; typeface = face }
            // Long words in some languages: shrink to fit rather than run off the card.
            while (p.measureText(s) > w - 80 && p.textSize > 18f) p.textSize -= 2f
            c.drawText(s, w / 2f, y, p)
        }
        text(context.word(R.string.kaaba_title), 120f, 64f, GOLD, bold)
        text(context.word(R.string.kaaba_cardFrom, "place" to context.stopName(j.stops.first()), "month" to context.date(j.startedAt, "LLLL yyyy")),
            180f, 36f, 0xCCFFFFFF.toInt(), medium)

        val size = 780f
        c.save()
        c.translate((w - size) / 2f, 220f)
        drawGlobe(c, size, context.globeStops(j), j.arrived, land(context), colors(dark = true), context.locale(), countries = false)
        c.restore()

        val sum = Kaaba.summary(j, now)
        if (j.arrived) {
            text(context.word(R.string.kaaba_arrived), 1100f, 76f, GOLD, bold)
            text(context.word(R.string.kaaba_fromPlace, "dist" to context.kaabaDist(sum.travelledKm), "place" to context.stopName(j.stops.first())),
                1160f, 38f, 0xFFFFFFFF.toInt(), medium)
        } else {
            text(context.kaabaDist(j.last.km), 1100f, 84f, 0xFFFFFFFF.toInt(), bold)
            text(context.word(R.string.kaaba_toTheKaaba), 1160f, 38f, 0xCCFFFFFF.toInt(), medium)
        }
        val stats = listOf(
            "${context.num(sum.stops)} ${context.word(R.string.kaaba_statStops)}",
            "${context.num(sum.qiblaTurned)}° ${context.word(R.string.kaaba_statTurned)}",
            "${context.num(sum.days)} ${context.word(R.string.kaaba_statDays)}",
        ).joinToString("  ·  ")
        text(stats, 1225f, 32f, 0xB3FFFFFF.toInt(), medium)
        text("Prayer Times Asia · prayertimes.asia", h - 50f, 28f, 0x8CFFFFFF.toInt(), medium)
        return bmp
    }

    /** Draws the card, saves it in the cache and opens the share sheet. */
    suspend fun share(context: Context, j: Kaaba.Journey, now: Long) {
        val file = withContext(Dispatchers.Default) {
            val bmp = card(context, j, now)
            val dir = File(context.cacheDir, "kaaba").apply { mkdirs() }
            File(dir, "journey-to-the-kaaba.png").also { f -> f.outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) } }
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.files", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_TEXT, "${context.word(R.string.kaaba_title)} · prayertimes.asia")
            clipData = ClipData.newRawUri(null, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(Intent.createChooser(send, context.word(R.string.kaaba_shareCard)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }
}

/** The globe on screen, [size] square. */
@Composable
private fun Globe(stops: List<Pair<String, Coordinates>>, arrived: Boolean, size: Dp) {
    val context = LocalContext.current
    val dark = LocalSkyScheme.current.dark
    val rings = remember { KaabaArt.land(context) }
    val label = context.word(R.string.kaaba_globe)
    Canvas(Modifier.size(size).semantics { contentDescription = label }) {
        drawIntoCanvas { KaabaArt.drawGlobe(it.nativeCanvas, this.size.width, stops, arrived, rings, KaabaArt.colors(dark), context.locale()) }
    }
}

@Composable
private fun globeSize(): Dp = (LocalConfiguration.current.screenWidthDp - 64).coerceIn(220, 320).dp

/** A thin progress line. */
@Composable
private fun Bar(value: Double, track: Color, fill: Color, modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)).background(track)) {
        Box(Modifier.fillMaxHeight().fillMaxWidth(value.toFloat().coerceIn(0f, 1f)).clip(RoundedCornerShape(3.dp)).background(fill))
    }
}

// MARK: On the Qibla screen

/** One quiet card under the compass: start a journey, or see the one under way. */
@Composable
fun KaabaEntry(state: AppState, modifier: Modifier = Modifier) {
    val look = LocalLook.current
    val context = LocalContext.current
    val j = state.kaabaJourney
    val title = context.word(R.string.kaaba_title)
    if (j != null) {
        Row(modifier.fillMaxWidth().lookCard(look).clickable(role = Role.Button) { state.kaabaSheet = KaabaSheet.Journey() }.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(title, style = lookText(17.sp, FontWeight.SemiBold), color = look.c.tx)
                Text(context.word(R.string.kaaba_underWay, "dist" to context.kaabaDist(j.last.km), "place" to context.stopName(j.last)),
                    style = lookText(15.sp), color = look.c.tx2)
                Bar(Kaaba.progress(j), look.c.stroke, look.c.accent, Modifier.padding(top = 6.dp))
            }
            Icon(LookIcons.get("chevron"), null, Modifier.size(20.dp), tint = look.c.tx2)
        }
        return
    }
    Column(modifier.fillMaxWidth().lookCard(look).padding(16.dp)) {
        Text(title, style = lookText(17.sp, FontWeight.SemiBold), color = look.c.tx, modifier = Modifier.semantics { heading() })
        Text(context.word(R.string.kaaba_question), style = lookText(15.sp), color = look.c.tx2, modifier = Modifier.padding(top = 4.dp))
        LookButton(context.word(R.string.kaaba_start), null, Modifier.padding(top = 12.dp)) { state.kaabaSheet = KaabaSheet.Start }
        if (state.prefs.kaabaJourneys.isNotEmpty()) {
            Text(context.word(R.string.kaaba_mine), style = lookText(15.sp, FontWeight.SemiBold), color = look.c.accentText,
                modifier = Modifier.align(Alignment.CenterHorizontally).padding(top = 8.dp).heightIn(min = 48.dp)
                    .clickable(role = Role.Button) { state.kaabaSheet = KaabaSheet.Past }.padding(horizontal = 12.dp, vertical = 12.dp))
        }
    }
}

/** Asked once in a new country, and once on arriving in Makkah, when the app opens there. On the Qibla and Prayer screens. */
@Composable
fun KaabaAskCard(state: AppState, modifier: Modifier = Modifier) {
    val here = state.kaabaAsk ?: return
    if (state.kaabaJourney == null) return
    val look = LocalLook.current
    val context = LocalContext.current
    Column(modifier.fillMaxWidth().lookCard(look).padding(16.dp)) {
        Text(context.word(R.string.kaaba_welcome, "place" to here.name), style = lookText(17.sp, FontWeight.Bold), color = look.c.tx)
        Text(context.word(R.string.kaaba_askLine, "dist" to context.kaabaDist(Geo.distanceKm(here.coordinates, Geo.kaaba))),
            style = lookText(15.sp), color = look.c.tx2, modifier = Modifier.padding(top = 4.dp))
        LookButton(context.word(R.string.kaaba_markStop), null, Modifier.padding(top = 12.dp)) {
            state.markKaabaHere()
            state.kaabaSheet = KaabaSheet.Journey()
        }
        Text(context.word(R.string.common_notNow), style = lookText(15.sp, FontWeight.SemiBold), color = look.c.tx2,
            modifier = Modifier.align(Alignment.CenterHorizontally).padding(top = 4.dp).heightIn(min = 48.dp)
                .clickable(role = Role.Button) { state.dismissKaabaAsk() }.padding(horizontal = 12.dp, vertical = 12.dp))
    }
}

// MARK: Sheets

@Composable
private fun SheetColumn(content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Dims.gutter, vertical = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        content()
        Spacer(Modifier.height(24.dp))
    }
}

@Composable
private fun SheetTitle(text: String) =
    Text(text, style = Txt.title2, color = Palette.primary, modifier = Modifier.fillMaxWidth().semantics { heading() })

/** The big number: the km to go, or "You've arrived". */
@Composable
private fun Big(text: String, small: String, gold: Boolean = false) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(text, style = lookText(40.sp, FontWeight.ExtraBold, 1.1f).copy(fontFeatureSettings = "tnum"), textAlign = TextAlign.Center,
            color = if (gold) Palette.goldText else Palette.primary)
        Text(small, style = Txt.subheadline, color = Palette.secondary, textAlign = TextAlign.Center, modifier = Modifier.padding(top = 4.dp))
    }
}

@Composable
private fun Caption(text: String) = Text(text, style = Txt.subheadline, color = Palette.secondary, textAlign = TextAlign.Center)

@Composable
private fun Foot(text: String) = Text(text, style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center,
    modifier = Modifier.fillMaxWidth().padding(top = 6.dp))

/** The sheet's main button, in the app's accent. */
@Composable
private fun MainButton(text: String, enabled: Boolean = true, icon: ImageVector? = null, onClick: () -> Unit) {
    val look = LocalLook.current
    val shape = RoundedCornerShape(14.dp)
    Row(Modifier.fillMaxWidth().heightIn(min = 50.dp).padding(top = 6.dp).alpha(if (enabled) 1f else 0.45f).clip(shape).background(look.appAccent, shape)
        .clickable(enabled = enabled, role = Role.Button, onClick = onClick).padding(horizontal = 16.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), verticalAlignment = Alignment.CenterVertically) {
        if (icon != null) Icon(icon, null, Modifier.size(18.dp), tint = look.onAppAccent)
        Text(text, style = Txt.headline, color = look.onAppAccent, textAlign = TextAlign.Center)
    }
}

/** A plain row button (share, undo, end). */
@Composable
private fun RowButton(text: String, icon: ImageVector? = null, danger: Boolean = false, onClick: () -> Unit) {
    val color = if (danger) Color(0xFFE5484D) else Palette.primary
    Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).clip(RoundedCornerShape(12.dp)).background(Palette.primary.copy(alpha = 0.06f))
        .clickable(role = Role.Button, onClick = onClick).padding(horizontal = 16.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), verticalAlignment = Alignment.CenterVertically) {
        if (icon != null) Icon(icon, null, Modifier.size(18.dp), tint = color)
        Text(text, style = Txt.bodySemibold, color = color)
    }
}

@Composable
private fun Quiet(text: String, onClick: () -> Unit) =
    Text(text, style = Txt.subheadlineSemibold, color = Palette.secondary, modifier = Modifier.heightIn(min = 48.dp)
        .clickable(role = Role.Button, onClick = onClick).padding(horizontal = 12.dp, vertical = 12.dp))

@Composable
private fun Link(text: String, onClick: () -> Unit) {
    val look = LocalLook.current
    Text(text, style = Txt.subheadlineSemibold, color = look.appAccent, modifier = Modifier.heightIn(min = 48.dp)
        .clickable(role = Role.Button, onClick = onClick).padding(horizontal = 12.dp, vertical = 12.dp))
}

@Composable
fun KaabaStartSheet(state: AppState) {
    val context = LocalContext.current
    val look = LocalLook.current
    var kind by remember { mutableStateOf(Kaaba.Kind.UMRAH) }
    val here = state.resolver.activePlace
    SheetColumn {
        SheetTitle(context.word(R.string.kaaba_title))
        if (here != null) {
            Globe(listOf(here.name to here.coordinates), arrived = false, size = globeSize())
            Big(context.kaabaDist(Geo.distanceKm(here.coordinates, Geo.kaaba)), context.word(R.string.kaaba_toTheKaaba))
        }
        // Umrah, Hajj or a visit: three choices side by side.
        Row(Modifier.fillMaxWidth().padding(top = 6.dp).clip(RoundedCornerShape(12.dp)).background(Palette.primary.copy(alpha = 0.06f)).padding(3.dp)) {
            Kaaba.Kind.entries.forEach { k ->
                val on = k == kind
                Box(Modifier.weight(1f).heightIn(min = 40.dp).clip(RoundedCornerShape(9.dp)).background(if (on) look.appAccent else Color.Transparent)
                    .clickable(role = Role.RadioButton) { kind = k }.padding(horizontal = 6.dp, vertical = 8.dp), contentAlignment = Alignment.Center) {
                    Text(context.kindWord(k), style = Txt.subheadlineSemibold, color = if (on) look.onAppAccent else Palette.primary, textAlign = TextAlign.Center)
                }
            }
        }
        if (here != null) Caption(context.word(R.string.kaaba_startingFrom, "place" to here.name))
        MainButton(context.word(R.string.kaaba_startNow), enabled = here != null) {
            state.startKaabaJourney(kind)
            state.kaabaSheet = KaabaSheet.Journey()
        }
        Quiet(context.word(R.string.common_notNow)) { state.kaabaSheet = null }
        Foot(context.word(R.string.kaaba_private))
    }
}

@Composable
fun KaabaJourneySheet(state: AppState, id: String?) {
    val context = LocalContext.current
    val look = LocalLook.current
    val scope = rememberCoroutineScope()
    val all = state.prefs.kaabaJourneys
    val j = (id?.let { i -> all.firstOrNull { it.id == i } }) ?: state.kaabaJourney ?: all.firstOrNull() ?: return
    var ending by remember { mutableStateOf(false) }
    val now = state.now.toEpochMilli()
    val done = j.doneAt != null
    val sum = Kaaba.summary(j, now)
    val here = state.resolver.activePlace
    val act = if (here != null && !done) Kaaba.hereAction(j, Kaaba.Here.of(here)) else Kaaba.Action.SAME
    val from = context.stopName(j.stops.first())
    SheetColumn {
        SheetTitle(context.word(R.string.kaaba_title))
        Globe(context.globeStops(j), j.arrived, globeSize())
        if (j.arrived) {
            Big(context.word(R.string.kaaba_arrived), context.word(R.string.kaaba_fromPlace, "dist" to context.kaabaDist(sum.travelledKm), "place" to from), gold = true)
        } else {
            Big(context.kaabaDist(j.last.km),
                if (done) context.word(R.string.kaaba_fromPlace, "dist" to context.kaabaDist(sum.travelledKm), "place" to from)
                else context.word(R.string.kaaba_toTheKaaba))
        }
        Caption(context.word(R.string.kaaba_kindDay, "kind" to context.kindWord(j.kind), "n" to context.num(sum.days)))
        if (!done) Bar(Kaaba.progress(j), Palette.primary.copy(alpha = 0.1f), look.appAccent)

        if (done) {
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.primary.copy(alpha = 0.06f)).padding(vertical = 12.dp, horizontal = 4.dp)) {
                listOf(context.num(sum.stops) to R.string.kaaba_statStops, "${context.num(sum.qiblaTurned)}°" to R.string.kaaba_statTurned,
                    context.num(sum.days) to R.string.kaaba_statDays).forEach { (n, w) ->
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(n, style = Txt.title3.copy(fontWeight = FontWeight.Bold, fontFeatureSettings = "tnum"), color = Palette.primary)
                        Text(context.word(w), style = Txt.caption, color = Palette.secondary, textAlign = TextAlign.Center)
                    }
                }
            }
        }

        // The stops, joined by a thin line.
        Column(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
            j.stops.forEachIndexed { i, st ->
                val last = i == j.stops.lastIndex
                Row(Modifier.fillMaxWidth().heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.width(20.dp), contentAlignment = Alignment.Center) {
                        if (last) Box(Modifier.size(20.dp).clip(CircleShape).background(look.appAccent.copy(alpha = 0.3f)))
                        Box(Modifier.size(12.dp).clip(CircleShape).background(look.appAccent))
                    }
                    Column(Modifier.weight(1f)) {
                        Text(context.stopName(st), style = Txt.bodySemibold, color = Palette.primary)
                        Text(context.date(st.at, "d MMM"), style = Txt.footnote, color = Palette.secondary)
                    }
                    if (st.kind != Kaaba.StopKind.KAABA) {
                        Text(context.kaabaDist(st.km), style = Txt.subheadline.copy(fontFeatureSettings = "tnum"), color = Palette.secondary)
                    }
                }
            }
        }

        if (!done && j.stops.size == 1) {
            Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Palette.primary.copy(alpha = 0.06f))
                .border(1.dp, Palette.primary.copy(alpha = 0.08f), RoundedCornerShape(14.dp)).padding(horizontal = 14.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(context.word(R.string.kaaba_tipTitle), style = Txt.subheadlineSemibold, color = Palette.primary)
                Text(context.word(R.string.kaaba_tipLine), style = Txt.subheadline, color = Palette.secondary)
            }
        }

        if (!done) {
            val label = when (act) {
                Kaaba.Action.HARAM -> R.string.kaaba_atHaram
                Kaaba.Action.KAABA -> R.string.kaaba_seeKaaba
                else -> R.string.kaaba_imHere
            }
            MainButton(context.word(label), enabled = act != Kaaba.Action.SAME) { state.markKaabaHere() }
            if (act == Kaaba.Action.SAME && j.stops.size > 1) Caption(context.word(R.string.kaaba_markedHere))
        }

        val share = { scope.launch { runCatching { KaabaArt.share(context, j, now) } }; Unit }
        if (done) MainButton(context.word(R.string.kaaba_shareCard), icon = Icons.Filled.Share, onClick = share)
        else RowButton(context.word(R.string.kaaba_shareCard), Icons.Filled.Share, onClick = share)
        if (j.stops.size > 1 && (!done || j.id == all.firstOrNull()?.id)) {
            RowButton(context.word(R.string.kaaba_undo), Icons.Filled.Undo) { state.undoKaabaStop() }
        }
        if (!done && !ending) RowButton(context.word(R.string.kaaba_end), danger = true) { ending = true }
        if (!done && ending) {
            RowButton(context.word(R.string.kaaba_end), danger = true) { state.endKaabaJourney(); ending = false }
            Quiet(context.word(R.string.common_notNow)) { ending = false }
        }
        if (all.size > 1) Link(context.word(R.string.kaaba_mine)) { state.kaabaSheet = KaabaSheet.Past }
        Foot(context.word(R.string.kaaba_private) + " " + context.word(R.string.kaaba_honest))
    }
}

@Composable
fun KaabaListSheet(state: AppState) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var deleting by remember { mutableStateOf<String?>(null) }
    val now = state.now.toEpochMilli()
    SheetColumn {
        SheetTitle(context.word(R.string.kaaba_mine))
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Palette.primary.copy(alpha = 0.06f))) {
            state.prefs.kaabaJourneys.forEach { j ->
                val sum = Kaaba.summary(j, now)
                Row(Modifier.fillMaxWidth().heightIn(min = 56.dp).padding(start = 14.dp, end = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f).clickable(role = Role.Button) { state.kaabaSheet = KaabaSheet.Journey(j.id) }.padding(vertical = 10.dp)) {
                        Text("${context.kindWord(j.kind)}, ${context.date(j.startedAt, "LLLL yyyy")}", style = Txt.bodySemibold, color = Palette.primary)
                        Text(
                            if (j.arrived) context.word(R.string.kaaba_fromPlace, "dist" to context.kaabaDist(sum.travelledKm), "place" to context.stopName(j.stops.first()))
                            else context.word(R.string.kaaba_underWay, "dist" to context.kaabaDist(j.last.km), "place" to context.stopName(j.last)),
                            style = Txt.footnote, color = Palette.secondary)
                    }
                    Icon(Icons.Filled.Share, context.word(R.string.kaaba_shareCard), Modifier.size(48.dp).clip(CircleShape)
                        .clickable { scope.launch { runCatching { KaabaArt.share(context, j, now) } } }.padding(14.dp), tint = Palette.primary)
                    if (deleting == j.id) {
                        Text(context.word(R.string.kaaba_delete), style = Txt.subheadlineSemibold, color = Color(0xFFE5484D),
                            modifier = Modifier.heightIn(min = 48.dp).clickable(role = Role.Button) { state.deleteKaabaJourney(j.id); deleting = null }
                                .padding(horizontal = 10.dp, vertical = 12.dp))
                    } else {
                        Icon(Icons.Filled.Delete, context.word(R.string.kaaba_delete), Modifier.size(48.dp).clip(CircleShape)
                            .clickable { deleting = j.id }.padding(14.dp), tint = Palette.secondary)
                    }
                }
            }
        }
        if (state.kaabaJourney == null) MainButton(context.word(R.string.kaaba_startNew)) { state.kaabaSheet = KaabaSheet.Start }
        Foot(context.word(R.string.kaaba_private))
    }
}
