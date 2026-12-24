package com.prayertimesasia.app.ui.qibla

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.HapticFeedbackConstants
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import com.prayertimesasia.app.ui.falak.wideBy
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading as markHeading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.Tab
import com.prayertimesasia.app.ui.components.BandColors
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.LookButton
import com.prayertimesasia.app.ui.components.LookIcons
import com.prayertimesasia.app.ui.components.green
import com.prayertimesasia.app.ui.components.lookCard
import com.prayertimesasia.app.ui.components.lookText
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.makers.TellUsLine
import com.prayertimesasia.app.ui.theme.LocalLook
import com.prayertimesasia.core.Astro
import com.prayertimesasia.core.Geo
import com.prayertimesasia.core.Place
import com.prayertimesasia.core.Reviews
import kotlinx.coroutines.delay
import java.text.NumberFormat
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Qibla compass, in the five looks as on the web app (web/src/ui/Qibla.tsx). The dial turns
 * with the phone so the Ka'bah always sits at the true qibla; line it up with the top marker
 * and the dial shows a green tick and the phone taps.
 */
@Composable
fun QiblaScreen(state: AppState) {
    val place = state.resolver.activePlace
    val look = LocalLook.current
    // The root draws the page behind (Living Sky, or the flat Colour Bands and Calm Gold page).
    Box(Modifier.fillMaxSize()) {
        if (place == null) {
            Text(tr(R.string.qibla_choosePlace), style = lookText(17.sp, FontWeight.SemiBold), color = look.c.tx,
                textAlign = TextAlign.Center, modifier = Modifier.align(Alignment.Center).padding(horizontal = Dims.gutter))
        } else {
            QiblaContent(state, place)
        }
    }
}

@Composable
private fun QiblaContent(state: AppState, place: Place) {
    val context = LocalContext.current
    val view = LocalView.current
    val look = LocalLook.current
    val compass = remember { hasCompass(context) }
    // Inside the Haram the dial is hidden unless the person asks for it.
    var showDial by remember { mutableStateOf(false) }
    // The live fix when location is on. The saved place only changes after 2 km, which is fine for
    // prayer times but not for a direction this close to the Kaaba.
    val nearKaaba = state.sideEffects && Geo.distanceKm(place.coordinates, Geo.kaaba) < 20
    val following = nearKaaba && (state.prefs.useGPS || state.spotAsk == AppState.SpotAsk.ASKING)
    // Read again after coming back from the phone's settings.
    var resumes by remember { mutableIntStateOf(0) }
    LifecycleResumeEffect(following) {
        resumes++
        if (following) state.startPreciseSpot()
        onPauseOrDispose { state.stopPreciseSpot() }
    }
    LaunchedEffect(following) {
        while (following) {
            delay(15_000)
            state.dropOldSpot()
        }
    }
    val fix = if (nearKaaba && state.prefs.useGPS) state.liveSpot else null
    val spot = fix?.coordinates ?: place.coordinates
    val rawKm = Geo.distanceKm(spot, Geo.kaaba)
    val zone = Geo.qiblaZone(rawKm, fix?.accuracy ?: if (state.sideEffects) Geo.NOT_LIVE_METRES else 0.0)
    val inHaram = zone == Geo.QiblaZone.HARAM && !showDial
    // No arrow on screen, so nothing lines up and the phone does not tap.
    val noArrow = inHaram || zone == Geo.QiblaZone.UNSURE
    val bearing = Geo.qiblaBearing(spot)
    val fixedHeading = state.demoHeading
    val live by rememberHeading(place.coordinates, enabled = !state.demoAligned && fixedHeading == null)
    val heading: Double? = when {
        state.demoAligned -> bearing
        fixedHeading != null -> fixedHeading
        else -> live?.degrees
    }
    val delta = if (noArrow) null else heading?.let { Geo.angleDelta(bearing, it) }
    var aligned by remember { mutableStateOf(state.demoAligned) }
    aligned = state.demoAligned || nextAligned(aligned, delta)
    // Heading accumulated without wrapping, so crossing north turns the dial a few degrees, not the long way round.
    val acc = remember { HeadingSum() }
    if (heading != null) {
        val l = acc.last
        acc.heading = if (l == null) heading else acc.heading + Geo.angleDelta(heading, l)
        acc.last = heading
    }
    val dialHeading = acc.heading
    LaunchedEffect(heading != null) { if (heading != null && !state.demoAligned) state.usageAction("qiblaCompass") }
    LaunchedEffect(aligned) {
        if (aligned && !state.demoAligned) state.usageAction("qiblaFaced")
        if (aligned && !state.demoAligned) {
            view.performHapticFeedback(if (Build.VERSION.SDK_INT >= 30) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.LONG_PRESS)
        }
    }

    val instruction = when {
        delta == null -> tr(R.string.qibla_faceFromNorth, "deg" to bearing.roundToInt())
        aligned -> tr(R.string.qibla_youAreFacing)
        delta > 0 -> tr(R.string.qibla_turnRight, "deg" to abs(delta).roundToInt())
        else -> tr(R.string.qibla_turnLeft, "deg" to abs(delta).roundToInt())
    }
    // Spoken in steps of 10 degrees, so a screen reader is not interrupted at every degree.
    val step = if (delta == null) 0 else max(10, (abs(delta) / 10).roundToInt() * 10)
    val spoken = when {
        delta == null || aligned -> instruction
        delta > 0 -> tr(R.string.qibla_turnRightAbout, "deg" to step)
        else -> tr(R.string.qibla_turnLeftAbout, "deg" to step)
    }
    val km = NumberFormat.getIntegerInstance(Locale.US).format(rawKm.roundToInt())
    val statQibla = "${bearing.roundToInt()}° ${Geo.compassPoint(bearing)}"
    val statFacing = heading?.let { "${Astro.fix(it, 360.0).roundToInt() % 360}°" } ?: "…"
    // Close in, say metres, not "0 km" or "1 km".
    val inKm = rawKm >= Geo.HARAM_NEAR_KM
    val statKm = if (inKm) tr(R.string.common_km, "n" to km)
        else tr(R.string.qibla_metres, "n" to NumberFormat.getIntegerInstance(Locale.US).format(Geo.nearMetres(rawKm)))
    val dial = DialInput(heading = dialHeading.toFloat(), rel = (bearing - (if (heading != null) dialHeading else 0.0)).toFloat(), aligned = aligned)
    val toSun = { state.selectedTab = Tab.FALAK }
    val sayColor = if (aligned) look.green else look.c.tx
    val title = tr(R.string.qibla_title)
    val sunLabel = tr(R.string.qibla_falakMode)

    @Composable
    fun Title(size: Int = 34) = Text(title, style = lookText(size.sp, FontWeight.Bold, 1.1f), color = look.c.tx, textAlign = TextAlign.Center,
        modifier = Modifier.padding(top = 8.dp, bottom = 4.dp).semantics { markHeading() })

    @Composable
    fun Say(size: Int, weight: FontWeight, color: Color = sayColor, modifier: Modifier = Modifier, align: TextAlign = TextAlign.Center, lineHeight: Float = 1.25f) =
        Text(instruction, style = lookText(size.sp, weight, lineHeight), color = color, textAlign = align,
            modifier = modifier.clearAndSetSemantics { contentDescription = spoken; liveRegion = LiveRegionMode.Polite })

    @Composable
    fun Stats() = Row(Modifier.fillMaxWidth().padding(top = 12.dp).lookCard(look).padding(horizontal = 4.dp, vertical = 12.dp)) {
        listOf(tr(R.string.qibla_statQibla) to statQibla, tr(R.string.qibla_statFace) to statFacing, tr(R.string.qibla_statDistance) to statKm).forEach { (a, b) ->
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(a.uppercase(), style = lookText(11.sp, FontWeight.Medium).copy(letterSpacing = 0.9.sp), color = look.c.tx2, maxLines = 1)
                Text(b, style = lookText(17.sp, FontWeight.Bold).copy(fontFeatureSettings = "tnum"), color = look.c.tx, maxLines = 1)
            }
        }
    }

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState())
            .padding(horizontal = if (look.bands) 0.dp else Dims.gutter).padding(bottom = 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        when {
            zone == Geo.QiblaZone.UNSURE -> {
                // This close to the Kaaba the app cannot know the direction until it knows where you are.
                Title()
                UnsureCard(state, place, resumes)
            }
            inHaram -> {
                // No arrow here: face the Kaaba you can see.
                Title()
                NoArrowCard(tr(R.string.qibla_haramShow), { showDial = true }) {
                    Text(tr(R.string.qibla_haramTitle), style = lookText(22.sp, FontWeight.Bold), color = look.c.tx, textAlign = TextAlign.Center)
                    Text(tr(R.string.qibla_haramFace), style = lookText(19.sp, FontWeight.SemiBold), color = look.c.accentText, textAlign = TextAlign.Center)
                    Text(tr(R.string.qibla_haramNote), style = lookText(15.sp), color = look.c.tx2, textAlign = TextAlign.Center)
                    Text(tr(R.string.qibla_veryClose).uppercase(), style = lookText(12.sp, FontWeight.Medium).copy(letterSpacing = 0.9.sp), color = look.c.tx2)
                }
            }
            look.bands -> {
                Box(Modifier.fillMaxWidth().heightIn(min = 80.dp).background(BandColors[0]).padding(horizontal = 24.dp), contentAlignment = Alignment.CenterStart) {
                    Text(title, style = lookText(34.sp, FontWeight.Bold, 1f), color = Color.White, modifier = Modifier.semantics { markHeading() })
                }
                Say(20, FontWeight.Bold, align = TextAlign.Start, modifier = Modifier.fillMaxWidth().padding(start = 24.dp, end = 24.dp, top = 14.dp, bottom = 4.dp))
                Box(Modifier.padding(top = 18.dp)) { BandsCompass(dial) }
                Column(Modifier.fillMaxWidth().padding(top = 14.dp)) {
                    listOf(tr(R.string.qibla_statQibla) to statQibla, tr(R.string.qibla_statFace) to statFacing, tr(R.string.qibla_statDistance) to statKm)
                        .forEachIndexed { i, (a, b) ->
                            Row(Modifier.fillMaxWidth().heightIn(min = 54.dp).background(BandColors[i + 1]).padding(horizontal = 24.dp),
                                verticalAlignment = Alignment.CenterVertically) {
                                Text(a, style = lookText(19.sp, FontWeight.Bold), color = Color.White, modifier = Modifier.weight(1f))
                                Text(b, style = lookText(19.sp, FontWeight.Bold).copy(fontFeatureSettings = "tnum"), color = Color.White)
                            }
                        }
                }
            }
            look.simple -> {
                Title(38)
                if (delta != null && !aligned) {
                    Column(Modifier.clearAndSetSemantics { contentDescription = spoken; liveRegion = LiveRegionMode.Polite },
                        horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(tr(if (delta > 0) R.string.qibla_turnRightWord else R.string.qibla_turnLeftWord), style = lookText(26.sp, FontWeight.Bold, 1f), color = look.c.tx)
                        Text("${abs(delta).roundToInt()}°", style = lookText(60.sp, FontWeight.ExtraBold, 1f).copy(fontFeatureSettings = "tnum"), color = look.c.tx,
                            modifier = Modifier.padding(top = 2.dp))
                    }
                } else {
                    Say(28, FontWeight.Bold, lineHeight = 1.15f, modifier = Modifier.padding(bottom = 8.dp))
                }
                Box(Modifier.padding(top = 28.dp)) { SimpleCompass(dial) }
                Text(if (inKm) tr(R.string.qibla_kmToMakkah, "km" to km) else statKm, style = lookText(23.sp, FontWeight.SemiBold), color = look.c.tx2,
                    textAlign = TextAlign.Center, modifier = Modifier.padding(top = 12.dp))
                LookButton(tr(R.string.qibla_checkSun), LookIcons.get("sun"), Modifier.padding(top = 14.dp), big = true, onClickLabel = sunLabel, onClick = toSun)
            }
            look.sunPath -> {
                Title()
                SunCurve(if (delta != null) delta.toFloat() else Geo.angleDelta(bearing, 0.0).toFloat(), aligned, heading != null,
                    Modifier.padding(top = 18.dp, bottom = 6.dp).fillMaxWidth().wideBy(Dims.gutter))
                Column(Modifier.padding(top = 4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Say(if (heading == null || aligned) 28 else 38, FontWeight.Bold, lineHeight = 1.05f)
                    if (heading != null && !aligned) {
                        Text(tr(R.string.qibla_sunHint), style = lookText(15.sp), color = look.c.tx2, textAlign = TextAlign.Center,
                            modifier = Modifier.padding(top = 6.dp, bottom = 4.dp))
                    }
                }
                Stats()
                LookButton(tr(R.string.qibla_checkSun), LookIcons.get("sun"), Modifier.padding(top = 12.dp), onClickLabel = sunLabel, onClick = toSun)
            }
            else -> {
                Title()
                if (look.gold) Say(17, FontWeight.SemiBold, color = if (aligned) look.green else look.c.accentText, modifier = Modifier.padding(bottom = 6.dp))
                else Say(19, FontWeight.SemiBold, modifier = Modifier.padding(bottom = 8.dp))
                Box(Modifier.padding(top = 18.dp)) { if (look.gold) GoldCompass(dial) else BezelCompass(dial) }
                Stats()
                LookButton(tr(R.string.qibla_checkSun), LookIcons.get("sun"), Modifier.padding(top = 12.dp), onClickLabel = sunLabel, onClick = toSun)
            }
        }
        if (zone == Geo.QiblaZone.NEAR) {
            Text(tr(R.string.qibla_nearNote), style = lookText(15.sp), color = look.c.tx2, textAlign = TextAlign.Center,
                modifier = Modifier.padding(top = 14.dp, start = 24.dp, end = 24.dp))
        }
        if (zone == Geo.QiblaZone.HARAM && showDial) {
            LookButton(tr(R.string.qibla_haramHide), null, Modifier.padding(top = 12.dp).padding(horizontal = if (look.bands) 24.dp else 0.dp)) { showDial = false }
        }
        // Little surprise: once the qibla is found, one quiet line fades in (off with the Settings switch).
        val lockShown = aligned && !noArrow && state.prefs.littleSurprises
        val lockAlpha by animateFloatAsState(if (lockShown) 1f else 0f, tween(1200), label = "lock")
        if (lockShown) {
            Text(tr(R.string.qibla_lockedLine), style = lookText(15.sp), color = look.c.accentText, textAlign = TextAlign.Center,
                modifier = Modifier.padding(top = 12.dp, start = 24.dp, end = 24.dp).alpha(lockAlpha))
        }
        // Journey to the Kaaba: the question in a new country, then the quiet card (KaabaJourney.kt).
        val side = Modifier.padding(horizontal = if (look.bands) 24.dp else 0.dp)
        KaabaAskCard(state, Modifier.padding(top = 16.dp).then(side))
        KaabaEntry(state, Modifier.padding(top = 22.dp).then(side))
        if (!noArrow) {
            Steps(compass || state.demoAligned || fixedHeading != null, live, sunPath = look.sunPath, bearing = bearing,
                modifier = Modifier.padding(top = 22.dp).padding(horizontal = if (look.bands) 24.dp else 0.dp))
        }
        TellUsLine(state, Reviews.NoteKind.BROKE, look.c.tx2)
    }
}

/** The heading added up without wrapping (the web keeps this in a ref, not in state). */
private class HeadingSum { var heading = 0.0; var last: Double? = null }

/** No arrow until the phone says where it is. [resumes] changes when the person comes back to the app, to read the phone's settings again. */
@Composable
private fun UnsureCard(state: AppState, place: Place, resumes: Int) {
    val look = LocalLook.current
    val context = LocalContext.current
    val picked = !state.prefs.useGPS
    val ask = state.spotAsk
    val allowed = remember(resumes, ask) { state.location.hasPermission }
    val phoneOn = remember(resumes, ask) { state.location.isPhoneLocationOn }
    val refused = ask == AppState.SpotAsk.REFUSED && !allowed
    val button = when {
        ask == AppState.SpotAsk.ASKING -> tr(R.string.places_checking)
        picked || !allowed -> tr(R.string.welcome_useLocation)
        else -> tr(R.string.places_checkAgain)
    }
    NoArrowCard(button, {
        when {
            !phoneOn -> context.startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
            // The phone stops asking after a few refusals, so the settings are the only way left.
            refused -> context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)))
            else -> state.useExactSpot()
        }
    }) {
        Text(tr(if (picked || !allowed || !phoneOn) R.string.qibla_pickedTitle else R.string.qibla_unsureTitle), style = lookText(22.sp, FontWeight.Bold),
            color = look.c.tx, textAlign = TextAlign.Center)
        Text(if (picked) tr(R.string.qibla_pickedNote, "place" to place.name) else tr(R.string.qibla_unsureNote), style = lookText(15.sp),
            color = look.c.tx2, textAlign = TextAlign.Center)
        val problem = when {
            !phoneOn || refused -> tr(R.string.qibla_pickedBlocked)
            ask == AppState.SpotAsk.FAILED -> tr(R.string.qibla_noFix)
            else -> null
        }
        if (problem != null) Text(problem, style = lookText(15.sp, FontWeight.SemiBold), color = look.c.tx, textAlign = TextAlign.Center)
    }
}

/** The Kaaba, a few lines and one button, in place of the dial. */
@Composable
private fun NoArrowCard(button: String, onClick: () -> Unit, lines: @Composable ColumnScope.() -> Unit) {
    val look = LocalLook.current
    val side = Modifier.padding(horizontal = if (look.bands) 24.dp else 0.dp)
    Column(Modifier.fillMaxWidth().padding(top = 18.dp).then(side).lookCard(look).padding(horizontal = 18.dp, vertical = 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Box(Modifier.size(72.dp).clip(RoundedCornerShape(12.dp)).background(Color(0xFF111111)).clearAndSetSemantics { }, contentAlignment = Alignment.TopCenter) {
            Box(Modifier.padding(top = 16.dp).fillMaxWidth().height(9.dp).background(Color(0xFFC9A24A)))
        }
        lines()
    }
    LookButton(button, null, Modifier.padding(top = 12.dp).then(side), onClick = onClick)
}

/** How to use it, step by step, plus a calibration note only when needed. */
@Composable
private fun Steps(hasCompass: Boolean, heading: Heading?, sunPath: Boolean, bearing: Double, modifier: Modifier) {
    val look = LocalLook.current
    Column(modifier.fillMaxWidth().lookCard(look).padding(16.dp)) {
        Text(tr(R.string.qibla_howTo), style = lookText(17.sp, FontWeight.SemiBold), color = look.c.tx,
            modifier = Modifier.padding(bottom = 12.dp).semantics { markHeading() })
        if (!hasCompass) {
            Step(icon = LookIcons.get("map"), tint = look.c.accentText,
                text = tr(R.string.qibla_noCompass) + " " + tr(R.string.qibla_noCompassHelp, "deg" to bearing.roundToInt(), "point" to Geo.compassPoint(bearing)))
        } else {
            Step(1, text = tr(R.string.qibla_step1))
            Step(2, text = tr(if (sunPath) R.string.qibla_sunStep2 else R.string.qibla_step2))
            Step(3, text = tr(if (sunPath) R.string.qibla_sunStep3 else R.string.qibla_step3))
            if (heading != null && (heading.unreliable || heading.accuracy > 25)) {
                Step(icon = LookIcons.get("warn"), tint = Color(0xFFB8800A), text = tr(R.string.qibla_calibrate))
            }
        }
    }
}

@Composable
private fun ColumnScope.Step(n: Int? = null, icon: ImageVector? = null, tint: Color = Color.Unspecified, text: String) {
    val look = LocalLook.current
    Row(Modifier.padding(bottom = 12.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Box(Modifier.size(22.dp).padding(top = 1.dp), contentAlignment = Alignment.TopCenter) {
            if (n != null) {
                Box(Modifier.size(19.dp).clip(CircleShape).background(look.c.accent), contentAlignment = Alignment.Center) {
                    Text("$n", style = lookText(12.sp, FontWeight.ExtraBold, 1f), color = look.c.onButton)
                }
            } else if (icon != null) {
                Icon(icon, null, Modifier.size(20.dp), tint = tint)
            }
        }
        Text(text, style = lookText(15.sp), color = look.c.tx2, modifier = Modifier.weight(1f))
    }
}
