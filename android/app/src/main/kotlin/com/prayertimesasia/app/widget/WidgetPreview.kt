package com.prayertimesasia.app.widget

import android.widget.FrameLayout
import android.widget.RemoteViews
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.glance.appwidget.ExperimentalGlanceRemoteViewsApi
import androidx.glance.appwidget.GlanceRemoteViews

/**
 * A main widget as the app shows it (Settings and the widget's own settings page). It is the real home
 * screen widget, drawn by the same code, so the picture can never drift from it.
 */
@OptIn(ExperimentalGlanceRemoteViewsApi::class)
@Composable
internal fun MainWidgetPreview(face: WidgetSize, show: WidgetShow, dark: Boolean? = null) {
    val context = LocalContext.current
    val box = when (face) {
        WidgetSize.SMALL -> DpSize(150.dp, 150.dp)
        WidgetSize.LARGE -> DpSize(320.dp, 335.dp)
        else -> DpSize(320.dp, 150.dp)
    }
    val drawn by produceState<RemoteViews?>(null, face, show, dark) {
        value = GlanceRemoteViews().compose(context, box) {
            model(context, show.look, dark)?.let { WidgetFace(context, it, face, box, show) }
        }.remoteViews
    }
    Box(Modifier.size(box.width, box.height).clip(RoundedCornerShape(24.dp))) {
        drawn?.let { rv ->
            AndroidView({ FrameLayout(it) }, Modifier.fillMaxSize()) { host ->
                host.removeAllViews()
                host.addView(rv.apply(host.context.applicationContext, host))
            }
        }
        // A picture, not a button: a tap must not open the app again.
        Box(Modifier.fillMaxSize().clickable(remember { MutableInteractionSource() }, indication = null) {})
    }
}
