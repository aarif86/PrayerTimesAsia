package com.prayertimesasia.app.widget

import android.annotation.SuppressLint
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.os.Bundle
import android.util.Log
import androidx.glance.ExperimentalGlanceApi
import androidx.glance.GlanceId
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
import java.util.concurrent.ConcurrentHashMap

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

    /** Widgets already in the queue. A new widget is asked for two or three times at once; one drawing is enough. */
    private val waiting: MutableSet<Int> = ConcurrentHashMap.newKeySet()

    /** Drawn at least once since the app started. */
    private val done: MutableSet<Int> = ConcurrentHashMap.newKeySet()
    internal fun drawn(id: Int) = id in done

    suspend fun draw(from: Context, widget: GlanceAppWidget, id: Int) {
        val context = from.applicationContext
        val manager = AppWidgetManager.getInstance(context) ?: return
        // Removed in the meantime.
        if (manager.getAppWidgetInfo(id) == null) return
        val glanceId = runCatching { GlanceAppWidgetManager(context).getGlanceIdBy(id) }.getOrNull() ?: return
        if (!waiting.add(id)) return turn.withLock { }
        val drawn = try {
            turn.withLock {
                // From here on something may change that this drawing misses, so the next one may queue again.
                waiting.remove(id)
                atOnce(context, manager, widget, glanceId, id)
            }
        } finally {
            waiting.remove(id)
        }
        // The other way round is still better than nothing.
        if (drawn) done += id else later(context, widget, listOf(id))
    }

    /** Glance's own way: a background job. */
    internal suspend fun later(from: Context, widget: GlanceAppWidget, ids: List<Int>) {
        val context = from.applicationContext
        for (id in ids) runCatching { widget.update(context, GlanceAppWidgetManager(context).getGlanceIdBy(id)) }
    }

    @OptIn(ExperimentalGlanceApi::class)
    private suspend fun atOnce(context: Context, manager: AppWidgetManager, widget: GlanceAppWidget, glanceId: GlanceId, id: Int): Boolean =
        runCatching {
            withTimeoutOrNull(MOST_MILLIS) {
                manager.updateAppWidget(id, widget.compose(context, glanceId, manager.getAppWidgetOptions(id)))
                true
            }
        }.onFailure { Log.w("WidgetDraw", "Widget $id could not be drawn at once", it) }.getOrNull() == true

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
        now(context, appWidgetIds)

    @SuppressLint("MissingSuperCall")
    override fun onAppWidgetOptionsChanged(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle) =
        now(context, intArrayOf(appWidgetId))

    /**
     * Keeps the app awake while it draws, but never so long that Android calls it stuck (10 seconds, with the
     * app's own start). On a very slow phone, what is still in the queue then also gets Glance's background job,
     * in case Android closes the app before its turn.
     */
    private fun now(context: Context, ids: IntArray) {
        val pending = goAsync()
        val work = WidgetDraw.scope.launch { for (id in ids) WidgetDraw.draw(context, glanceAppWidget, id) }
        WidgetDraw.scope.launch {
            if (withTimeoutOrNull(5_000) { work.join() } == null) WidgetDraw.later(context, glanceAppWidget, ids.filter { !WidgetDraw.drawn(it) })
            runCatching { pending?.finish() }
        }
    }
}
