package com.prayertimesasia.app.widget

import android.annotation.SuppressLint
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.os.Bundle
import android.util.Log
import androidx.glance.ExperimentalGlanceApi
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.compose
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeoutOrNull

/**
 * Draws the widgets at once, here, instead of asking Android to do it later as a background job (what Glance
 * does by itself). Android may delay such a job, or stop it, and Glance never starts a stopped one again, so
 * the widget kept its loading picture until the next half-hourly update.
 */
object WidgetDraw {
    /** Not the caller's: a drawing that has started is finished, whoever asked for it. */
    internal val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    /** One at a time: two drawings of the same widget would stop each other. */
    private val turn = Mutex()

    @OptIn(ExperimentalGlanceApi::class)
    suspend fun draw(from: Context, widget: GlanceAppWidget, id: Int, options: Bundle? = null) {
        val context = from.applicationContext
        val manager = AppWidgetManager.getInstance(context) ?: return
        // Removed in the meantime.
        if (manager.getAppWidgetInfo(id) == null) return
        val glanceId = runCatching { GlanceAppWidgetManager(context).getGlanceIdBy(id) }.getOrNull() ?: return
        val drawn = turn.withLock {
            runCatching {
                withTimeoutOrNull(MOST_MILLIS) {
                    manager.updateAppWidget(id, widget.compose(context, glanceId, options ?: manager.getAppWidgetOptions(id)))
                    true
                }
            }.onFailure { Log.w("WidgetDraw", "Widget $id could not be drawn at once", it) }.getOrNull()
        }
        // The other way round is still better than nothing.
        if (drawn != true) runCatching { widget.update(context, glanceId) }
    }

    /** Every widget of one kind that is on a Home Screen. */
    suspend fun drawAll(context: Context, receiver: Class<out WidgetReceiver>) {
        val ids = runCatching { AppWidgetManager.getInstance(context)?.getAppWidgetIds(ComponentName(context, receiver)) }.getOrNull()
        if (ids == null || ids.isEmpty()) return
        val widget = receiver.getDeclaredConstructor().newInstance().glanceAppWidget
        for (id in ids) draw(context, widget, id)
    }

    private const val MOST_MILLIS = 20_000L
}

/** What every widget's receiver shares. */
abstract class WidgetReceiver : GlanceAppWidgetReceiver() {
    @SuppressLint("MissingSuperCall") // Glance's own would start the background job, see WidgetDraw.
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) =
        now { for (id in appWidgetIds) WidgetDraw.draw(context, glanceAppWidget, id) }

    @SuppressLint("MissingSuperCall")
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle) =
        now { WidgetDraw.draw(context, glanceAppWidget, appWidgetId, newOptions) }

    /** Keeps the app awake while it draws, but never so long that Android calls it stuck (10 seconds). */
    private fun now(draw: suspend () -> Unit) {
        val pending = goAsync()
        val work = WidgetDraw.scope.launch { draw() }
        WidgetDraw.scope.launch {
            withTimeoutOrNull(8_000) { work.join() }
            runCatching { pending?.finish() }
        }
    }
}
