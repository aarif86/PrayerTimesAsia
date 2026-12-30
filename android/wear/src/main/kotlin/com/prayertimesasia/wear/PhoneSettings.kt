package com.prayertimesasia.wear

import android.content.Context
import com.prayertimesasia.core.Place
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/**
 * What the watch keeps from the phone's last copy, so its own times match the phone once the
 * phone's seven days run out: the place, Match my masjid minutes, the method, the Asr choice
 * and which prayers alert.
 */
@Serializable
data class PhoneSettings(
    val place: Place? = null,
    val nudge: Map<String, Int> = emptyMap(),
    val methodId: String? = null,
    val asr: String? = null,
    val alertKeys: Map<String, String> = emptyMap(),
    val hijriAdjustment: Int = 0,
) {
    companion object {
        private const val FILE = "phone_settings"
        private const val KEY = "json"
        private val json = Json { ignoreUnknownKeys = true }

        fun of(s: WatchSnapshot) = PhoneSettings(s.phonePlace, s.nudge, s.methodId, s.asr, s.alertKeys, s.hijriAdjustment)

        fun remember(context: Context, s: WatchSnapshot) {
            context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putString(KEY, json.encodeToString(of(s))).apply()
        }

        /** Drops the phone's place (the person picks another on the watch); the next copy from the phone brings it back. */
        fun forgetPlace(context: Context) {
            val s = load(context).copy(place = null)
            context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putString(KEY, json.encodeToString(s)).apply()
        }

        fun load(context: Context): PhoneSettings =
            context.getSharedPreferences(FILE, Context.MODE_PRIVATE).getString(KEY, null)
                ?.let { runCatching { json.decodeFromString<PhoneSettings>(it) }.getOrNull() } ?: PhoneSettings()
    }
}
