package com.prayertimesasia.app.ui.today

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.annotation.StringRes
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt

/**
 * Phone makers whose own battery tools stop apps in the background, which can silence the azan when the app is closed.
 * Redmi and Poco are Xiaomi. Samsung, Pixel and the rest never see the guide.
 */
enum class PhoneMaker(val brand: String) {
    OPPO("Oppo"), REALME("Realme"), VIVO("Vivo"), XIAOMI("Xiaomi");

    companion object {
        /** Reads the maker's name as the phone reports it (Build.MANUFACTURER or Build.BRAND). */
        fun from(vararg names: String?): PhoneMaker? {
            for (n in names) when (n?.trim()?.lowercase()) {
                "oppo" -> return OPPO
                "realme" -> return REALME
                "vivo", "iqoo" -> return VIVO
                "xiaomi", "redmi", "poco" -> return XIAOMI
            }
            return null
        }

        fun detect(): PhoneMaker? = from(Build.MANUFACTURER, Build.BRAND)
    }
}

private class MakerStep(@StringRes val title: Int, @StringRes val path: Int, @StringRes val what: Int)

private fun stepsFor(maker: PhoneMaker): List<MakerStep> {
    val lock = MakerStep(R.string.phone_maker_lockTitle,
        if (maker == PhoneMaker.XIAOMI) R.string.phone_maker_lockPathXiaomi else R.string.phone_maker_lockPath, R.string.phone_maker_lockDo)
    return when (maker) {
        PhoneMaker.OPPO, PhoneMaker.REALME -> listOf(
            MakerStep(R.string.phone_maker_bgTitle, R.string.phone_maker_oppoBgPath, R.string.phone_maker_oppoBgDo),
            MakerStep(R.string.phone_maker_autoTitle, R.string.phone_maker_oppoAutoPath, R.string.phone_maker_autoDo), lock)
        PhoneMaker.VIVO -> listOf(
            MakerStep(R.string.phone_maker_bgTitle, R.string.phone_maker_vivoBgPath, R.string.phone_maker_vivoBgDo),
            MakerStep(R.string.phone_maker_autoTitle, R.string.phone_maker_vivoAutoPath, R.string.phone_maker_autoDo), lock)
        PhoneMaker.XIAOMI -> listOf(
            MakerStep(R.string.phone_maker_autoTitle, R.string.phone_maker_xiaomiAutoPath, R.string.phone_maker_xiaomiAutoDo),
            MakerStep(R.string.phone_maker_battTitle, R.string.phone_maker_xiaomiBattPath, R.string.phone_maker_xiaomiBattDo), lock)
    }
}

/** Opens this app's own page in the phone's Settings. The maker's battery and auto start pages are reached from there. */
private fun openAppSettings(context: Context) {
    val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${context.packageName}"))
    runCatching { context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

private enum class MakerPhase { INTRO, STEPS, DONE }

/**
 * "Keep your azan working on this Oppo phone". Shown once, on these phones only, then any time from Check my phone.
 * [firstTime] starts on the short question, otherwise it opens straight on the steps.
 */
@Composable
fun PhoneMakerGuideContent(state: AppState, maker: PhoneMaker, firstTime: Boolean, onClose: () -> Unit) {
    val context = LocalContext.current
    var phase by remember { mutableStateOf(if (firstTime) MakerPhase.INTRO else MakerPhase.STEPS) }
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        when (phase) {
            MakerPhase.INTRO -> {
                Text(tr(R.string.phone_maker_sheetTitle, "brand" to maker.brand), style = Txt.title3, color = Palette.primary)
                Text(tr(R.string.phone_maker_sheetBody, "brand" to maker.brand), style = Txt.body, color = Palette.secondary)
                MakerButton(tr(R.string.phone_maker_show), primary = true) { phase = MakerPhase.STEPS }
                MakerButton(tr(R.string.common_notNow), primary = false, onClick = onClose)
            }
            MakerPhase.STEPS -> {
                Text(tr(R.string.phone_maker_stepsTitle), style = Txt.title3, color = Palette.primary)
                Text(tr(R.string.phone_maker_stepsSub), style = Txt.footnote, color = Palette.secondary)
                stepsFor(maker).forEachIndexed { i, step ->
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.Top) {
                        Box(Modifier.size(30.dp).clip(CircleShape).background(Palette.sunArc.copy(alpha = 0.18f)), contentAlignment = Alignment.Center) {
                            Text("${i + 1}", style = Txt.footnoteSemibold, color = Palette.primary)
                        }
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(tr(step.title), style = Txt.subheadlineSemibold, color = Palette.primary)
                            Text(tr(step.path), style = Txt.footnote, color = Palette.primary,
                                modifier = Modifier.clip(RoundedCornerShape(8.dp)).background(Palette.sunArc.copy(alpha = 0.14f)).padding(horizontal = 8.dp, vertical = 3.dp))
                            Text(tr(step.what), style = Txt.footnote, color = Palette.secondary)
                        }
                    }
                }
                MakerButton(tr(R.string.phone_maker_openSettings), primary = false) { openAppSettings(context) }
                MakerButton(tr(R.string.phone_maker_didThis), primary = true) { state.phoneMakerGuideDone(); phase = MakerPhase.DONE }
                MakerButton(tr(R.string.phone_maker_later), primary = false, onClick = onClose)
            }
            MakerPhase.DONE -> {
                Text(tr(R.string.phone_maker_thanksTitle), style = Txt.title3, color = Palette.primary)
                Text(tr(R.string.phone_maker_thanksBody), style = Txt.body, color = Palette.secondary)
                MakerButton(tr(R.string.phone_maker_seeAgain), primary = false) { phase = MakerPhase.STEPS }
                MakerButton(tr(R.string.common_done), primary = true, onClick = onClose)
            }
        }
    }
}

@Composable
private fun MakerButton(label: String, primary: Boolean, onClick: () -> Unit) {
    Text(label, style = Txt.footnoteSemibold, color = if (primary) Color.Black else Palette.primary, textAlign = TextAlign.Center,
        modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp).clip(CircleShape)
            .background(if (primary) Palette.sunArc else Palette.secondary.copy(alpha = 0.15f))
            .clickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 14.dp))
}
