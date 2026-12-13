package com.prayertimesasia.wear

import android.content.Context

/** Keeps the last copy the phone sent, so the watch works with the phone away. */
object SnapshotStore {
    private const val FILE = "snapshot"
    private const val KEY = "json"

    fun save(context: Context, json: String) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
    }

    fun clear(context: Context) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }

    fun load(context: Context): WatchSnapshot? =
        WatchSnapshot.parse(context.getSharedPreferences(FILE, Context.MODE_PRIVATE).getString(KEY, null))

    fun listen(context: Context, onChange: (WatchSnapshot?) -> Unit): () -> Unit {
        val prefs = context.getSharedPreferences(FILE, Context.MODE_PRIVATE)
        val l = android.content.SharedPreferences.OnSharedPreferenceChangeListener { _, _ -> onChange(load(context)) }
        prefs.registerOnSharedPreferenceChangeListener(l)
        return { prefs.unregisterOnSharedPreferenceChangeListener(l) }
    }
}
