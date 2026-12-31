package com.prayertimesasia.app.widget

import android.app.Activity
import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetHostView
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.os.Bundle
import android.os.SystemClock
import android.util.Log
import android.util.SizeF
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Chronometer
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.RemoteViews
import android.widget.TextView
import com.prayertimesasia.app.DemoConfig
import com.prayertimesasia.app.PrayerApp
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.TodayStyle

/**
 * Test builds only: a pretend Home Screen that holds every widget through Android's own widget service, the
 * way a launcher does, and writes to the log (tag WIDGETCHECK) when each one shows its real content, or fails.
 * Extras: page (0 to 2), look, dark. Used by app/ci/widget_check.sh.
 */
class WidgetHostActivity : Activity() {
    private data class Slot(val receiver: Class<*>, val w: Int, val h: Int)

    private val pages = listOf(
        listOf(
            listOf(Slot(NextPrayerWidgetReceiver::class.java, 170, 170), Slot(CurrentPrayerWidgetReceiver::class.java, 170, 170)),
            listOf(Slot(DayStripWidgetReceiver::class.java, 360, 170)),
            listOf(Slot(NextPrayerWidgetReceiver::class.java, 360, 170)),
            listOf(Slot(DayBarWidgetReceiver::class.java, 360, 150)),
        ),
        listOf(
            listOf(Slot(NextPrayerWidgetReceiver::class.java, 360, 370)),
            listOf(Slot(HijriCalendarWidgetReceiver::class.java, 360, 340)),
        ),
        listOf(
            listOf(Slot(TimetableWidgetReceiver::class.java, 360, 370)),
            listOf(Slot(NowNextWidgetReceiver::class.java, 360, 170)),
        ),
    )

    private lateinit var host: Host

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val look = TodayStyle.looks.firstOrNull { it.name.equals(intent.getStringExtra("look"), true) } ?: TodayStyle.CENTRE
        val dark = intent.getBooleanExtra("dark", false)
        val singapore = DemoConfig(place = "singapore").preferences().manualPlace
        (application as PrayerApp).state.update {
            it.copy(hasOnboarded = true, useGPS = false, manualPlace = singapore, todayStyle = look,
                appearance = if (dark) Appearance.DARK else Appearance.LIGHT)
        }
        host = Host(this)
        host.deleteHost()
        host.startListening()
        val manager = AppWidgetManager.getInstance(this)
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER; setBackgroundColor(if (dark) 0xFF1E2A2A.toInt() else 0xFF9DB5B0.toInt())
        }
        val d = resources.displayMetrics.density
        for (row in pages[intent.getIntExtra("page", 0).coerceIn(pages.indices)]) {
            val line = LinearLayout(this).apply { gravity = Gravity.CENTER }
            for (slot in row) {
                val id = host.allocateAppWidgetId()
                val size = Bundle().apply {
                    putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, slot.w); putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, slot.w)
                    putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, slot.h); putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, slot.h)
                    putParcelableArrayList(AppWidgetManager.OPTION_APPWIDGET_SIZES, arrayListOf(SizeF(slot.w.toFloat(), slot.h.toFloat())))
                }
                val name = "${slot.receiver.simpleName.removeSuffix("WidgetReceiver")}-${slot.w}x${slot.h}"
                if (!manager.bindAppWidgetIdIfAllowed(id, ComponentName(this, slot.receiver), size)) {
                    Log.e(TAG, "FAIL $name not allowed to bind")
                    continue
                }
                val view = host.createView(this, id, manager.getAppWidgetInfo(id)) as Holder
                view.name = name
                view.updateAppWidgetOptions(size)
                line.addView(view, LinearLayout.LayoutParams((slot.w * d).toInt(), (slot.h * d).toInt()).apply { setMargins((8 * d).toInt(), (6 * d).toInt(), (8 * d).toInt(), (6 * d).toInt()) })
            }
            column.addView(line)
        }
        setContentView(column)
    }

    override fun onDestroy() {
        host.stopListening()
        super.onDestroy()
    }

    private class Host(context: Context) : AppWidgetHost(context, 4711) {
        override fun onCreateView(context: Context, id: Int, info: AppWidgetProviderInfo?): AppWidgetHostView = Holder(context)
    }

    /** Says when real words are there, and when Android shows its "can't load" box instead. */
    private class Holder(context: Context) : AppWidgetHostView(context) {
        var name = ""
        private val start = SystemClock.elapsedRealtime()
        private var ready = false

        override fun getErrorView(): View {
            Log.e(TAG, "FAIL $name could not be drawn")
            return super.getErrorView()
        }

        override fun updateAppWidget(views: RemoteViews?) {
            super.updateAppWidget(views)
            post {
                val words = words(this)
                if (words.isEmpty() || ready) return@post
                ready = true
                Log.i(TAG, "READY $name after ${SystemClock.elapsedRealtime() - start} ms: ${words.take(12).joinToString(" | ")}")
            }
        }

        private fun words(v: View): List<String> = when (v) {
            is Chronometer -> listOf("[${v.text}]")
            is TextView -> listOfNotNull(v.text?.toString()?.takeIf { it.isNotBlank() })
            is ViewGroup -> (0 until v.childCount).flatMap { words(v.getChildAt(it)) }
            else -> emptyList()
        }
    }

    private companion object { const val TAG = "WIDGETCHECK" }
}
