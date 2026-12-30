package com.prayertimesasia.wear

import android.content.Context

/** Keeps the last copy the phone sent, so the watch works with the phone away. */
object SnapshotStore {
    private const val FILE = "snapshot"
    private const val KEY = "json"

    fun save(context: Context, json: String) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
        // A copy from the phone: remember its place and settings for when its days run out.
        WatchSnapshot.parse(json)?.takeIf { !it.fromWatch }?.let { PhoneSettings.remember(context, it) }
    }

    fun clear(context: Context) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }

    fun load(context: Context): WatchSnapshot? =
        WatchSnapshot.parse(context.getSharedPreferences(FILE, Context.MODE_PRIVATE).getString(KEY, null))?.let {
            // Words the copy does not carry (the watch's own times, or an older phone app) in the watch's language.
            it.copy(
                labelTimeLeft = it.labelTimeLeft ?: context.getString(R.string.time_left),
                labelTimeToGo = it.labelTimeToGo ?: context.getString(R.string.time_to_go),
                wordImsak = it.wordImsak ?: context.getString(R.string.word_imsak),
                wordBerbuka = it.wordBerbuka ?: context.getString(R.string.word_berbuka),
            )
        }

    fun listen(context: Context, onChange: (WatchSnapshot?) -> Unit): () -> Unit {
        val prefs = context.getSharedPreferences(FILE, Context.MODE_PRIVATE)
        val l = android.content.SharedPreferences.OnSharedPreferenceChangeListener { _, _ -> onChange(load(context)) }
        prefs.registerOnSharedPreferenceChangeListener(l)
        return { prefs.unregisterOnSharedPreferenceChangeListener(l) }
    }
}
