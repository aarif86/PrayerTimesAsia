package com.prayertimesasia.app.widget

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import com.prayertimesasia.core.TodayStyle

/** What one widget shows: its look (null is the same as the app), the place and the dates. */
internal data class WidgetShow(val look: TodayStyle? = null, val place: Boolean = true, val dates: Boolean = true)

/**
 * The widget choices, as in the iPhone's Edit Widget. Each widget can have its own (WidgetChoicesActivity);
 * the switches in our Settings are for all of them, for launchers that have no settings icon on a widget.
 */
internal object WidgetChoices {
    private fun prefs(context: Context) = context.getSharedPreferences("widget_choices", Context.MODE_PRIVATE)

    /** Read while a widget is drawn, so one that is being drawn right now changes at once. */
    private var version by mutableIntStateOf(0)

    fun all(context: Context): WidgetShow {
        version
        val p = prefs(context)
        return WidgetShow(null, p.getBoolean("place", true), p.getBoolean("dates", true))
    }

    fun of(context: Context, id: Int?): WidgetShow {
        val base = all(context)
        if (id == null) return base
        val p = prefs(context)
        return WidgetShow(
            p.getString("look.$id", null)?.let { n -> TodayStyle.looks.firstOrNull { it.name == n } },
            p.getBoolean("place.$id", base.place), p.getBoolean("dates.$id", base.dates),
        )
    }

    fun set(context: Context, id: Int, show: WidgetShow) {
        prefs(context).edit().apply {
            if (show.look == null) remove("look.$id") else putString("look.$id", show.look.name)
            putBoolean("place.$id", show.place)
            putBoolean("dates.$id", show.dates)
        }.apply()
        version++
    }

    /** For every widget, also the ones that had their own choice. */
    fun setAll(context: Context, place: Boolean? = null, dates: Boolean? = null) {
        val p = prefs(context)
        p.edit().apply {
            if (place != null) { p.all.keys.filter { it.startsWith("place.") }.forEach { remove(it) }; putBoolean("place", place) }
            if (dates != null) { p.all.keys.filter { it.startsWith("dates.") }.forEach { remove(it) }; putBoolean("dates", dates) }
        }.apply()
        version++
    }

    fun forget(context: Context, ids: IntArray) {
        prefs(context).edit().apply { ids.forEach { remove("look.$it"); remove("place.$it"); remove("dates.$it") } }.apply()
    }
}
