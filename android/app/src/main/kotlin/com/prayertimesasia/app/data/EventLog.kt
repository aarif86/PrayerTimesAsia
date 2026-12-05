package com.prayertimesasia.app.data

import android.content.Context
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * A short plain list of what the app did lately, kept on this phone only, so a person can read it and
 * choose to send it with a problem report. Only the fixed phrases below can ever be written, never free
 * text, a place, a coordinate or a name. The last 50 are kept, for 7 days. Same phrases as the iPhone app.
 */
object EventLog {
    enum class Event(val text: String) {
        APP_OPENED("App opened"),
        SNOOZE_TAPPED("Snooze tapped"),
        TRACKER_TICKED("Tracker day ticked"),
        PRAYER_SCREEN("Prayer screen shown"),
        QIBLA_SCREEN("Qibla screen shown"),
        FALAK_SCREEN("Falak screen shown"),
        MASJID_SCREEN("Masjid screen shown"),
        SETTINGS_SCREEN("Settings screen shown"),
        REPORT_OPENED("Problem report opened"),
    }

    const val MAX = 50
    const val KEEP_MS = 7L * 86_400_000L
    private const val KEY = "log"

    private fun sp(context: Context) = context.applicationContext.getSharedPreferences("prayertimesasia.eventlog", Context.MODE_PRIVATE)

    fun record(context: Context, e: Event, atMs: Long = System.currentTimeMillis()) {
        val rows = trimmed(parse(sp(context).getString(KEY, null)), atMs).toMutableList()
        // The same event twice within half a minute is one line.
        if (rows.lastOrNull()?.let { it.second == e.text && atMs - it.first < 30_000 } == true) return
        rows.add(atMs to e.text)
        sp(context).edit().putString(KEY, trimmed(rows, atMs).joinToString("\n") { "${it.first}|${it.second}" }).apply()
    }

    /** Readable lines, oldest first, such as "5 Dec 16:03 Snooze tapped". */
    fun lines(context: Context, nowMs: Long = System.currentTimeMillis()): List<String> {
        val f = SimpleDateFormat("d MMM HH:mm", Locale.ENGLISH)
        return trimmed(parse(sp(context).getString(KEY, null)), nowMs).map { "${f.format(Date(it.first))} ${it.second}" }
    }

    fun count(context: Context): Int = lines(context).size

    fun clear(context: Context) { sp(context).edit().clear().apply() }

    internal fun parse(raw: String?): List<Pair<Long, String>> =
        raw.orEmpty().lines().mapNotNull { row ->
            val i = row.indexOf('|')
            if (i < 1) null else row.substring(0, i).toLongOrNull()?.let { it to row.substring(i + 1) }
        }

    internal fun trimmed(rows: List<Pair<Long, String>>, nowMs: Long): List<Pair<Long, String>> =
        rows.filter { nowMs - it.first <= KEEP_MS }.takeLast(MAX)
}
