package com.prayertimesasia.app.ui.journey

import android.app.DatePickerDialog
import android.app.TimePickerDialog
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.CapsuleButton
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.GlassCard
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.today.AppSheet
import com.prayertimesasia.app.ui.today.PlacesSheetContent
import com.prayertimesasia.core.FlightPlan
import com.prayertimesasia.core.Place
import com.prayertimesasia.core.TimeFormat
import java.time.Duration
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

private val whenFormat = DateTimeFormatter.ofPattern("EEE d MMM, HH:mm", Locale.ENGLISH)

/** Pick a date then a time, read as the wall clock of [zone]. Typed here only, never saved or sent. */
private fun pickDateTime(context: android.content.Context, initial: Instant, zone: ZoneId, onPicked: (Instant) -> Unit) {
    val start = initial.atZone(zone)
    DatePickerDialog(context, { _, y, m, d ->
        TimePickerDialog(context, { _, h, min ->
            onPicked(LocalDateTime.of(y, m + 1, d, h, min).atZone(zone).toInstant())
        }, start.hour, start.minute, true).show()
    }, start.year, start.monthValue - 1, start.dayOfMonth).show()
}

/** Plan my flight prayers, and the Qibla on the plane as a clock position. Guidance, not a fatwa. */
@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
fun FlightSheet(state: AppState, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val r = state.resolver
    val from: Place? = r.activePlace
    var to by remember { mutableStateOf<Place?>(null) }
    var picking by remember { mutableStateOf(false) }
    var departs by remember { mutableStateOf(Instant.now().plus(Duration.ofHours(1))) }
    var arrives by remember { mutableStateOf(Instant.now().plus(Duration.ofHours(4))) }
    var shown by remember { mutableStateOf(false) }
    var progress by remember { mutableFloatStateOf(0.5f) }

    if (picking) {
        AppSheet(onDismiss = { picking = false }) {
            PlacesSheetContent(state, onPickPlace = { to = it; shown = false }) { picking = false }
        }
    }
    AppSheet(onDismiss = onDismiss) {
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Dims.gutter),
            verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(tr(R.string.flight_title), style = Txt.title2, color = Palette.primary)
            val ok = from != null && to != null && arrives.isAfter(departs)
            GlassCard(padding = 20.dp) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row { Text(tr(R.string.flight_from), style = Txt.headline, color = Palette.primary, modifier = Modifier.weight(1f)); Text(from?.name ?: "", style = Txt.body, color = Palette.primary) }
                    Row(Modifier.fillMaxWidth().clickable { picking = true }) {
                        Text(tr(R.string.flight_to), style = Txt.headline, color = Palette.primary, modifier = Modifier.weight(1f))
                        Text(to?.name ?: tr(R.string.flight_chooseTo), style = Txt.body, color = Palette.primary.copy(alpha = if (to == null) 0.6f else 1f))
                    }
                    if (from != null) Row(Modifier.fillMaxWidth().clickable { pickDateTime(context, departs, from.zone) { departs = it; shown = false } }) {
                        Text(tr(R.string.flight_leaves), style = Txt.headline, color = Palette.primary, modifier = Modifier.weight(1f))
                        Text(whenFormat.format(departs.atZone(from.zone)), style = Txt.body, color = Palette.primary)
                    }
                    val dest = to
                    if (dest != null) Row(Modifier.fillMaxWidth().clickable { pickDateTime(context, arrives, dest.zone) { arrives = it; shown = false } }) {
                        Text(tr(R.string.flight_arrives), style = Txt.headline, color = Palette.primary, modifier = Modifier.weight(1f))
                        Text(whenFormat.format(arrives.atZone(dest.zone)), style = Txt.body, color = Palette.primary)
                    }
                    if (dest != null && !arrives.isAfter(departs)) Text(tr(R.string.flight_badTimes), style = Txt.footnote, color = Palette.accent)
                    Text(tr(R.string.flight_privacy), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.7f))
                    CapsuleButton(tr(R.string.flight_show), style = Txt.subheadlineSemibold, background = Palette.primary.copy(alpha = if (ok) 0.12f else 0.05f)) {
                        if (ok) shown = true
                    }
                }
            }
            val dest = to
            if (shown && from != null && dest != null && arrives.isAfter(departs)) {
                val rows = FlightPlan.rows(from, dest, departs, arrives)
                GlassCard(padding = 20.dp) {
                    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        Text(tr(R.string.flight_planTitle), style = Txt.title2, color = Palette.primary)
                        if (rows.isEmpty()) Text(tr(R.string.flight_empty), style = Txt.body, color = Palette.primary)
                        rows.forEach { row ->
                            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(row.prayer.name(r.naming), style = Txt.headline, color = Palette.primary)
                                Text(tr(R.string.flight_windowAt,
                                    "start" to TimeFormat.formatted(row.start, row.place.zone, state.prefs.use24Hour),
                                    "end" to TimeFormat.formatted(row.end, row.place.zone, state.prefs.use24Hour),
                                    "city" to row.place.name), style = Txt.subheadline, color = Palette.primary)
                                Text(tr(when (row.advice) {
                                    FlightPlan.Advice.BEFORE_OR_AIR -> R.string.flight_beforeOrAir
                                    FlightPlan.Advice.IN_THE_AIR -> R.string.flight_inTheAir
                                    FlightPlan.Advice.AIR_OR_LANDING -> R.string.flight_airOrLanding
                                    FlightPlan.Advice.AFTER_LANDING -> R.string.flight_afterLanding
                                }), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.85f))
                            }
                        }
                        Text(tr(R.string.flight_onPlaneHelp), style = Txt.footnote, color = Palette.primary)
                    }
                }
                val now = Instant.now()
                val flying = !now.isBefore(departs) && !now.isAfter(arrives)
                val at = if (flying) now else departs.plusMillis((progress * Duration.between(departs, arrives).toMillis()).toLong())
                val est = FlightPlan.estimate(from.coordinates, dest.coordinates, departs, arrives, at)
                if (est != null) {
                    val hour = FlightPlan.clockHour(est.position, est.course)
                    val angle = FlightPlan.relativeAngle(est.position, est.course)
                    GlassCard(padding = 20.dp) {
                        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text(tr(R.string.flight_qiblaTitle), style = Txt.title2, color = Palette.primary)
                            val ink = Palette.primary
                            val orange = Palette.accent
                            Canvas(Modifier.size(220.dp).align(Alignment.CenterHorizontally)) {
                                val c = Offset(size.width / 2, size.height / 2)
                                drawCircle(ink.copy(alpha = 0.3f), radius = size.width / 2 - 4f, center = c, style = androidx.compose.ui.graphics.drawscope.Stroke(width = 3f))
                                val a = Math.toRadians(angle).toFloat()
                                drawLine(orange, c, Offset(c.x + sin(a) * 70.dp.toPx(), c.y - cos(a) * 70.dp.toPx()), strokeWidth = 12f, cap = StrokeCap.Round)
                                val h = Math.toRadians(hour * 30.0).toFloat()
                                drawCircle(ink, radius = 6.dp.toPx(), center = Offset(c.x + sin(h) * (size.width / 2 - 14.dp.toPx()), c.y - cos(h) * (size.width / 2 - 14.dp.toPx())))
                            }
                            Text(tr(R.string.flight_qiblaClock, "hour" to hour), style = Txt.title2, color = Palette.primary)
                            Text(tr(R.string.flight_qiblaDegrees, "deg" to angle.roundToInt()), style = Txt.subheadline, color = Palette.primary)
                            if (!flying) {
                                Text(tr(R.string.flight_qiblaNotFlying), style = Txt.footnote, color = Palette.primary)
                                Text(tr(R.string.flight_qiblaSlider), style = Txt.footnote, color = Palette.primary)
                                Slider(value = progress, onValueChange = { progress = it }, valueRange = 0.02f..0.98f)
                            }
                            Text(tr(R.string.flight_qiblaFront), style = Txt.footnote, color = Palette.primary)
                            Text(tr(R.string.flight_qiblaEstimate), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.8f))
                        }
                    }
                }
            }
            Text(tr(R.string.journey_notFatwa), style = Txt.footnote, color = Palette.primary.copy(alpha = 0.7f))
            Spacer(Modifier.height(24.dp))
        }
    }
}
