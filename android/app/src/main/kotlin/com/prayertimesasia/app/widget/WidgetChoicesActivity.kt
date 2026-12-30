package com.prayertimesasia.app.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.compose.material3.Text
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.PrayerApp
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.SkyTheme
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.settings.LocalLookForm
import com.prayertimesasia.app.ui.settings.PickerRow
import com.prayertimesasia.app.ui.settings.Section
import com.prayertimesasia.app.ui.settings.SwitchRow
import com.prayertimesasia.app.ui.settings.lookName
import com.prayertimesasia.app.ui.theme.LocalSkyScheme
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.core.TodayStyle

/** One widget's own settings, opened by the launcher from the widget itself. A change shows at once; back or Done keeps it. */
class WidgetChoicesActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID) { finish(); return }
        // Said first, so a launcher that opens this while adding a widget still adds it when the person goes back.
        setResult(Activity.RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        enableEdgeToEdge()
        val state = (application as PrayerApp).state
        val provider = AppWidgetManager.getInstance(this).getAppWidgetInfo(id)?.provider?.className.orEmpty()
        val face = when {
            provider.endsWith("DayStripWidgetReceiver") -> WidgetSize.STRIP
            provider.endsWith("TimetableWidgetReceiver") -> WidgetSize.LARGE
            else -> WidgetSize.MEDIUM
        }
        setContent { SkyTheme(state) { WidgetChoicesContent(state, id, face) { finish() } } }
    }
}

@Composable
internal fun WidgetChoicesContent(state: AppState, id: Int, face: WidgetSize, done: () -> Unit) {
    val context = LocalContext.current
    var show by remember { mutableStateOf(WidgetChoices.of(context, id)) }
    fun pick(new: WidgetShow) {
        show = new
        WidgetChoices.set(context, id, new)
        WidgetUpdater.refresh(context)
    }
    val dark = LocalSkyScheme.current.dark
    CompositionLocalProvider(LocalLookForm provides true) {
        Box(Modifier.fillMaxSize().background(if (dark) Color(0xFF15182E) else Color(0xFFF5F5F9))) {
            Column(Modifier.fillMaxSize().safeDrawingPadding().verticalScroll(rememberScrollState()).padding(bottom = 24.dp)) {
                Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                    Text(tr(R.string.widget_galleryTitle), style = Txt.headline, color = Palette.primary)
                    Text(tr(R.string.common_done), style = Txt.headline, color = Palette.accentText,
                        modifier = Modifier.clickable(role = Role.Button, onClick = done).padding(8.dp))
                }
                Box(Modifier.fillMaxWidth().padding(vertical = 8.dp), Alignment.Center) { MainWidgetPreview(face, show, dark) }
                Section(null, tr(R.string.widget_oneHint) + if (face == WidgetSize.STRIP) "" else " " + tr(R.string.widget_datesWhere)) {
                    PickerRow(tr(R.string.widget_look), show.look?.let { lookName(it) } ?: tr(R.string.widget_sameAsApp),
                        listOf<Pair<String, TodayStyle?>>(tr(R.string.widget_sameAsApp) to null) + TodayStyle.looks.map { lookName(it) to it },
                        show.look) { pick(show.copy(look = it)) }
                    SwitchRow(tr(R.string.widget_showPlace), show.place) { pick(show.copy(place = it)) }
                    SwitchRow(tr(R.string.widget_showDates), show.dates) { pick(show.copy(dates = it)) }
                }
            }
        }
    }
}
