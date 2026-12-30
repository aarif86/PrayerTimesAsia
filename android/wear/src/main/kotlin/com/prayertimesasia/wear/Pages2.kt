package com.prayertimesasia.wear

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.HapticFeedbackConstants
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.PositionIndicator
import com.google.android.gms.wearable.Wearable
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

/** Degrees to turn: negative is left, positive is right, between -180 and 180. */
fun turnDelta(bearing: Double, heading: Double): Double {
    var d = (bearing - heading) % 360
    if (d > 180) d -= 360
    if (d < -180) d += 360
    return d
}

/** The compass heading from the rotation-vector sensor, true north, smoothed on the circle. Null when the watch has no compass. */
@Composable
fun rememberHeading(lat: Double, lon: Double): Double? {
    val context = LocalContext.current
    var heading by remember { mutableStateOf<Double?>(null) }
    DisposableEffect(lat, lon) {
        val sm = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
        val sensor = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (sensor == null) return@DisposableEffect onDispose { }
        val declination = GeomagneticField(lat.toFloat(), lon.toFloat(), 0f, System.currentTimeMillis()).declination.toDouble()
        val matrix = FloatArray(9)
        val orientation = FloatArray(3)
        var smooth: Double? = null
        val l = object : SensorEventListener {
            override fun onSensorChanged(e: SensorEvent) {
                SensorManager.getRotationMatrixFromVector(matrix, e.values)
                SensorManager.getOrientation(matrix, orientation)
                val raw = Math.toDegrees(orientation[0].toDouble()) + declination
                val s = smooth?.let { it + turnDelta(raw, it) * 0.25 } ?: raw
                smooth = s
                heading = (s % 360 + 360) % 360
            }
            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
        sm.registerListener(l, sensor, SensorManager.SENSOR_DELAY_UI)
        onDispose { sm.unregisterListener(l) }
    }
    return heading
}

private fun c(hex: Long) = Color(0xFF000000 or hex)

/** Qibla, drawn in each look's own dial as on the phone: bezel, sun curve, colour ring, big arrow, gold ring. */
@Composable
fun QiblaPage(s: WatchSnapshot, look: Look) {
    val heading = rememberHeading(s.lat, s.lon)
    val delta = heading?.let { turnDelta(s.qibla, it) }
    val aligned = delta != null && abs(delta) < 3
    val view = LocalView.current
    LaunchedEffect(aligned) { if (aligned) view.performHapticFeedback(HapticFeedbackConstants.CONFIRM) }
    val line = when {
        delta == null -> "${s.qibla.roundToInt()}° ${s.qiblaPoint}"
        aligned -> s.wordFacing
        delta > 0 -> s.wordTurnRight.replace("{deg}", abs(delta).roundToInt().toString())
        else -> s.wordTurnLeft.replace("{deg}", abs(delta).roundToInt().toString())
    }
    val sub = if (s.style == "simple") s.qiblaKm else "${s.qibla.roundToInt()}° ${s.qiblaPoint} · ${s.qiblaKm}"
    val green = c(0x2E9E6B)
    // Where the Ka'bah sits relative to the top of the watch, degrees clockwise.
    val rel = (s.qibla - (heading ?: 0.0)).toFloat()
    val bigHeading = (heading ?: 0.0).toFloat()
    Box(
        Modifier.fillMaxSize().background(WatchBlack)
            .semantics(mergeDescendants = true) { contentDescription = "${s.wordQibla}, $line" },
        contentAlignment = Alignment.Center,
    ) {
        Canvas(
            if (s.style == "sunpath" || s.style == "simple") Modifier.fillMaxSize()
            // Leave room under the dial for the words, so the two never overlap.
            else Modifier.fillMaxSize().padding(start = 34.dp, end = 34.dp, top = 14.dp, bottom = 64.dp),
        ) {
            when (s.style) {
                "sunpath" -> sunCurve(look, rel)
                "bands" -> bandsDial(bigHeading, rel, aligned, green)
                "simple" -> simpleDial(look, bigHeading, rel, aligned, green)
                "gold" -> goldDial(look, bigHeading, rel, aligned)
                else -> bezelDial(look, bigHeading, rel, aligned, green)
            }
        }
        Column(Modifier.align(Alignment.BottomCenter).padding(bottom = 26.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(line, if (s.style == "simple") look.accent else look.fg, if (s.style == "simple") 18.sp else 15.sp, weight = FontWeight.Bold, textAlign = TextAlign.Center)
            Text(sub, look.fg2, 12.sp, textAlign = TextAlign.Center, maxLines = 1)
        }
        if (s.style == "sunpath" || s.style == "simple") {
            Text(s.wordQibla, look.fg, 15.sp, Modifier.align(Alignment.TopCenter).padding(top = 22.dp), FontWeight.Bold)
        }
    }
}

private fun DrawScope.kaabah(at: Offset, scale: Float = 1f) {
    val w = 18.dp.toPx() * scale
    val corner = androidx.compose.ui.geometry.CornerRadius(3.dp.toPx())
    drawRoundRect(c(0x141414), Offset(at.x - w / 2, at.y - w / 2), Size(w, w), corner)
    // A gold edge, so the Ka'bah shows on the black background.
    drawRoundRect(c(0xD4B25A), Offset(at.x - w / 2, at.y - w / 2), Size(w, w), corner, style = Stroke(1.5.dp.toPx()))
    drawRect(c(0xD4B25A), Offset(at.x - w / 2, at.y - w / 6), Size(w, w / 6))
}

private fun DrawScope.onRing(radius: Float, angleDeg: Float): Offset {
    val a = Math.toRadians((angleDeg - 90).toDouble())
    return Offset((center.x + radius * cos(a)).toFloat(), (center.y + radius * sin(a)).toFloat())
}

/** Centre Dial: the navy bezel turns with the watch, the Ka'bah rides the ring. */
private fun DrawScope.bezelDial(look: Look, heading: Float, rel: Float, aligned: Boolean, green: Color) {
    val r = size.minDimension / 2
    drawCircle(if (aligned) green else c(0x4F74C8), r * 0.91f, style = Stroke(r * 0.18f))
    rotate(-heading) {
        // N marker on the bezel
        drawCircle(c(0xCF6B66), 4.dp.toPx(), onRing(r * 0.9f, 0f))
    }
    drawLine(look.accent, center, onRing(r * 0.62f, rel), 4.dp.toPx(), StrokeCap.Round)
    drawCircle(look.accent, 6.dp.toPx(), center)
    kaabah(onRing(r * 0.9f, rel), 0.9f)
}

private fun DrawScope.bandsDial(heading: Float, rel: Float, aligned: Boolean, green: Color) {
    val r = size.minDimension / 2
    val sweep = Brush.sweepGradient(listOf(calmBand("isha"), calmBand("fajr"), calmBand("sunrise"), calmBand("asr"), calmBand("isha")))
    drawCircle(sweep, r * 0.9f, style = Stroke(r * 0.2f))
    if (aligned) drawCircle(green, r * 0.76f, style = Stroke(3.dp.toPx()))
    rotate(-heading) { drawCircle(c(0xCF6B66), 4.dp.toPx(), onRing(r * 0.62f, 0f)) }
    drawLine(Color.White, center, onRing(r * 0.55f, rel), 4.dp.toPx(), StrokeCap.Round)
    drawCircle(Color.White, 5.dp.toPx(), center)
    kaabah(onRing(r * 0.9f, rel), 0.85f)
}

private fun DrawScope.simpleDial(look: Look, heading: Float, rel: Float, aligned: Boolean, green: Color) {
    // Small enough to sit clear of the word Qibla above it and the turn words under it.
    val r = size.minDimension * 0.21f
    val cy = Offset(center.x, center.y - size.minDimension * 0.06f)
    drawCircle(if (aligned) green else c(0xB8B5DB), r, cy, style = Stroke(2.dp.toPx()))
    // N sits on the circle where north is, so the dial still tells you which way is which.
    val nRad = Math.toRadians((-heading).toDouble())
    drawCircle(look.accent, 3.dp.toPx(), Offset(cy.x + r * 0.86f * sin(nRad).toFloat(), cy.y - r * 0.86f * cos(nRad).toFloat()))
    // A clean arrow: a shaft and a triangular head, pointing at the qibla.
    val col = if (aligned) green else look.accent
    rotate(rel, cy) {
        val tipY = cy.y - r * 0.78f
        val headBase = cy.y - r * 0.18f
        val arrow = Path().apply {
            moveTo(cy.x, tipY)
            lineTo(cy.x + r * 0.34f, headBase)
            lineTo(cy.x + r * 0.13f, headBase)
            lineTo(cy.x + r * 0.13f, cy.y + r * 0.5f)
            lineTo(cy.x - r * 0.13f, cy.y + r * 0.5f)
            lineTo(cy.x - r * 0.13f, headBase)
            lineTo(cy.x - r * 0.34f, headBase)
            close()
        }
        drawPath(arrow, col)
    }
    val rad = Math.toRadians(rel.toDouble())
    val k = Offset(cy.x + (r + 4.dp.toPx()) * sin(rad).toFloat(), cy.y - (r + 4.dp.toPx()) * cos(rad).toFloat())
    kaabah(k, 1.1f)
}

private fun DrawScope.goldDial(look: Look, heading: Float, rel: Float, aligned: Boolean) {
    val r = size.minDimension / 2
    val gold = if (aligned) c(0x2E9E6B) else look.accent
    drawCircle(gold, r, style = Stroke(2.dp.toPx()))
    rotate(-heading) {
        for (i in 0 until 72) {
            val a = i * 5f
            val len = if (i % 6 == 0) 8.dp.toPx() else 4.dp.toPx()
            drawLine(gold.copy(alpha = .6f), onRing(r - 4.dp.toPx(), a), onRing(r - 4.dp.toPx() - len, a), 1.dp.toPx())
        }
        drawCircle(Color.White, 3.dp.toPx(), onRing(r * 0.7f, 0f))
    }
    drawLine(gold, center, onRing(r * 0.6f, rel), 3.dp.toPx(), StrokeCap.Round)
    drawCircle(gold, 5.dp.toPx(), center)
    val k = onRing(r - 2.dp.toPx(), rel)
    drawRoundRect(gold, Offset(k.x - 10.dp.toPx(), k.y - 10.dp.toPx()), Size(20.dp.toPx(), 20.dp.toPx()), androidx.compose.ui.geometry.CornerRadius(5.dp.toPx()))
    drawRoundRect(WatchBlack, Offset(k.x - 4.dp.toPx(), k.y - 4.dp.toPx()), Size(8.dp.toPx(), 8.dp.toPx()), androidx.compose.ui.geometry.CornerRadius(2.dp.toPx()))
}

/** Sun Path: you are the sun on the curve; the Ka'bah stands where the qibla is. */
private fun DrawScope.sunCurve(look: Look, rel: Float) {
    val w = size.width
    val h = size.height
    val path = Path()
    val steps = 40
    for (i in 0..steps) {
        val x = w * i / steps
        val y = h * 0.52f - (sin(i / steps.toFloat() * 2 * Math.PI.toFloat() * 1.2f) * h * 0.10f)
        if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
    }
    drawPath(path, look.accent, style = Stroke(3.dp.toPx(), cap = StrokeCap.Round))
    // Where you face is the middle; the Ka'bah slides along as you turn.
    val x = (w / 2 + (rel / 180f) * (w * 0.42f)).coerceIn(w * 0.08f, w * 0.92f)
    drawLine(look.fg, Offset(x, h * 0.34f), Offset(x, h * 0.50f), 2.dp.toPx())
    kaabah(Offset(x, h * 0.30f), 1.1f)
    drawCircle(look.accent.copy(alpha = .28f), 12.dp.toPx(), Offset(w / 2, h * 0.52f))
    drawCircle(look.accent, 6.dp.toPx(), Offset(w / 2, h * 0.52f))
}

/** A small drawn icon for each choice: speaker (Azan), bell (Notification), alarm clock (Alarm), crossed bell (Off). */
private fun DrawScope.choiceIcon(key: String, color: Color) {
    val w = size.width
    val st = Stroke(w * 0.08f, cap = StrokeCap.Round)
    val cx = w / 2
    when (key) {
        "azan" -> {
            val body = Path().apply {
                moveTo(w * .22f, w * .40f); lineTo(w * .38f, w * .40f); lineTo(w * .54f, w * .26f)
                lineTo(w * .54f, w * .74f); lineTo(w * .38f, w * .60f); lineTo(w * .22f, w * .60f); close()
            }
            drawPath(body, color)
            drawArc(color, -45f, 90f, false, Offset(w * .46f, w * .34f), Size(w * .24f, w * .32f), style = st)
            drawArc(color, -55f, 110f, false, Offset(w * .40f, w * .22f), Size(w * .40f, w * .56f), style = st)
        }
        "alarm" -> {
            drawCircle(color, w * .26f, Offset(cx, w * .54f), style = st)
            drawLine(color, Offset(cx, w * .54f), Offset(cx, w * .40f), w * .07f, StrokeCap.Round)
            drawLine(color, Offset(cx, w * .54f), Offset(cx + w * .12f, w * .60f), w * .07f, StrokeCap.Round)
            drawLine(color, Offset(w * .20f, w * .24f), Offset(w * .32f, w * .16f), w * .07f, StrokeCap.Round)
            drawLine(color, Offset(w * .80f, w * .24f), Offset(w * .68f, w * .16f), w * .07f, StrokeCap.Round)
        }
        else -> {
            val bell = Path().apply {
                moveTo(w * .26f, w * .66f); lineTo(w * .74f, w * .66f); lineTo(w * .66f, w * .56f)
                lineTo(w * .66f, w * .44f); cubicTo(w * .66f, w * .26f, w * .34f, w * .26f, w * .34f, w * .44f)
                lineTo(w * .34f, w * .56f); close()
            }
            drawPath(bell, color, style = if (key == "off") st else androidx.compose.ui.graphics.drawscope.Fill)
            drawCircle(color, w * .06f, Offset(cx, w * .76f))
            if (key == "off") drawLine(color, Offset(w * .20f, w * .20f), Offset(w * .80f, w * .80f), w * .08f, StrokeCap.Round)
        }
    }
}

/**
 * Alerts and alarms: scrolling cards with an icon, the prayer and its choice, the middle one larger.
 * Tap a card and the phone changes it as its own bell does.
 */
@Composable
fun AlertsPage(s: WatchSnapshot, look: Look) {
    val context = LocalContext.current
    val rows = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha").mapNotNull { p ->
        val name = s.entries.firstOrNull { it.p == p }?.name ?: return@mapNotNull null
        Triple(p, name, s.alerts[p] ?: "")
    }
    val listState = androidx.compose.foundation.lazy.rememberLazyListState()
    // The card nearest the middle of the screen is the big one.
    val middle by remember {
        androidx.compose.runtime.derivedStateOf {
            val info = listState.layoutInfo
            val mid = (info.viewportStartOffset + info.viewportEndOffset) / 2
            info.visibleItemsInfo.minByOrNull { abs(it.offset + it.size / 2 - mid) }?.index ?: 0
        }
    }
    Box(
        Modifier.fillMaxSize().background(WatchBlack),
        contentAlignment = Alignment.Center,
    ) {
        androidx.compose.foundation.lazy.LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(top = 62.dp, bottom = 62.dp, start = 22.dp, end = 22.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item {
                Text(s.wordAlerts, look.fg2, 12.sp, Modifier.padding(bottom = 2.dp), FontWeight.Medium, TextAlign.Center)
            }
            itemsIndexed(rows) { i, (p, name, word) ->
                val big = i + 1 == middle
                val key = s.alertKeys[p] ?: "off"
                val on = key != "off"
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 48.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (big) look.rowHighlight else look.rowHighlight.copy(alpha = look.rowHighlight.alpha * 0.55f))
                        .clickable(role = androidx.compose.ui.semantics.Role.Button) {
                            Wearable.getNodeClient(context).connectedNodes.addOnSuccessListener { nodes ->
                                nodes.forEach { Wearable.getMessageClient(context).sendMessage(it.id, "/cycle-alert", p.toByteArray()) }
                            }
                        }
                        .padding(horizontal = 10.dp, vertical = 6.dp)
                        .semantics(mergeDescendants = true) { contentDescription = "$name, $word" },
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        Modifier.size(if (big) 28.dp else 24.dp).clip(androidx.compose.foundation.shape.CircleShape)
                            .background(if (on) look.accent else look.rowHighlight),
                        contentAlignment = Alignment.Center,
                    ) {
                        Canvas(Modifier.size(if (big) 18.dp else 15.dp)) { choiceIcon(key, if (on) WatchBlack else look.fg2) }
                    }
                    // The choice sits under the name, so long words ("Notification") never squeeze the name.
                    Column(Modifier.weight(1f)) {
                        Text(name, if (big) look.fg else look.fg2, if (big) 15.sp else 14.sp, weight = if (big) FontWeight.Bold else FontWeight.Normal, maxLines = 1)
                        Text(word, if (big) look.accent else look.fg2, 12.sp, weight = FontWeight.SemiBold, maxLines = 1)
                    }
                }
            }
        }
        PositionIndicator(lazyListState = listState)
    }
}
