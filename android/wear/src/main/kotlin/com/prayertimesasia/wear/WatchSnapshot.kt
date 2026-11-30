package com.prayertimesasia.wear

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * What the phone sends (app/.../widget/WatchSender.kt): the next 7 days of times, the look,
 * and the phone's own words, so the watch needs no location, network or word list.
 */
@Serializable
data class WatchSnapshot(
    val v: Int = 1,
    val place: String = "",
    /** centre, sunpath, bands, simple or gold. */
    val style: String = "centre",
    val labelNext: String = "Next prayer",
    val labelLeft: String = "left to pray",
    /** Has a {name} hole, like "until {name}". */
    val labelUntil: String = "until {name}",
    val unitH: String = "h",
    val unitM: String = "m",
    val entries: List<Entry> = emptyList(),
) {
    @Serializable
    data class Entry(val p: String, val name: String, val t: Long, val time: String)

    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun parse(text: String?): WatchSnapshot? =
            runCatching { json.decodeFromString<WatchSnapshot>(text ?: return null) }.getOrNull()?.takeIf { it.entries.isNotEmpty() }
    }
}
