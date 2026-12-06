package com.prayertimesasia.app.ui.today

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.alarms.MoonArt
import com.prayertimesasia.app.alarms.MoonWatch
import com.prayertimesasia.app.ui.components.CapsuleButton
import com.prayertimesasia.app.ui.components.GlassCard
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.core.HijriEvent
import com.prayertimesasia.core.MoonSighting
import java.time.ZonedDateTime

/**
 * On the evening the moon is looked for: "Tell me when it is announced". One tap, and a single
 * greeting notification arrives when the person's own authority announces. Shown only that evening,
 * only where we know the authority, and only once.
 */
@Composable
fun MoonInviteCard(state: AppState) {
    val context = LocalContext.current
    var gone by remember { mutableStateOf(false) }
    val now = ZonedDateTime.ofInstant(state.now, state.resolver.zone)
    val invite = MoonSighting.invite(state.directories.calendar, state.resolver.activePlace?.countryCode, now) ?: return
    if (gone || MoonWatch.isHandled(context, invite)) return
    GlassCard {
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Canvas(Modifier.size(72.dp)) {
                drawIntoCanvas { MoonArt.moon(it.nativeCanvas, size.width * 0.38f, size.height / 2f, size.width * 0.28f, 3) }
            }
            Text2(tr(R.string.moon_tonight).uppercase(), Palette.goldText, bold = true)
            Text2(tr(R.string.moon_title), Palette.primary, bold = true, big = true)
            Text2(
                tr(if (invite.event == HijriEvent.RAMADAN) R.string.moon_askRamadan else R.string.moon_askRaya,
                    "authority" to MoonSighting.displayName(invite.authority)),
                Palette.secondary)
            CapsuleButton(
                text = tr(R.string.moon_follow),
                modifier = Modifier.padding(top = 6.dp),
                background = Color(0xFFE2B65A),
                contentColor = Color(0xFF151A45),
                onClick = { MoonWatch.follow(context, invite); gone = true })
            CapsuleButton(text = tr(R.string.moon_notNow), onClick = { MoonWatch.markHandled(context, invite); gone = true })
            Text2(tr(R.string.moon_privacy), Palette.secondary)
        }
    }
}

@Composable
private fun Text2(text: String, color: Color, bold: Boolean = false, big: Boolean = false) {
    androidx.compose.material3.Text(
        text,
        style = if (big) Txt.title2 else if (bold) Txt.caption2Heavy else Txt.footnote,
        color = color,
        fontWeight = if (bold) FontWeight.Bold else null,
        textAlign = TextAlign.Center)
}
