package com.prayertimesasia.app.widget

import android.content.Context
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.prayertimesasia.app.PrayerApp
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.Resolver
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import java.time.Instant

/**
 * Sends the next 7 days of times, already merged with the official tables, to a paired
 * Wear OS watch, as the iPhone does for the Apple Watch. The watch needs no location or
 * network of its own. The words are sent too, so the watch speaks the phone's language.
 * The format is read by wear/.../WatchSnapshot.kt, keep the two in step.
 */
object WatchSender {
    const val PATH = "/prayer-snapshot"

    private var lastSent: String? = null

    /** Builds the snapshot for [r] from [now]; null when no place is set yet. Pure, so it is testable. */
    fun snapshotJson(r: Resolver, now: Instant, words: Words): String? {
        val place = r.activePlace ?: return null
        val entries = ArrayList<JsonObject>()
        for (offset in 0..6) {
            val day = r.day(now, offset) ?: continue
            for (p in Prayer.all) {
                val t = day.times[p] ?: continue
                entries += JsonObject(
                    mapOf(
                        "p" to JsonPrimitive(p.raw),
                        "name" to JsonPrimitive(r.prayerName(p, t)),
                        "t" to JsonPrimitive(t.epochSecond),
                        "time" to JsonPrimitive(r.formatted(t)),
                    ),
                )
            }
        }
        if (entries.isEmpty()) return null
        return JsonObject(
            mapOf(
                "v" to JsonPrimitive(1),
                "place" to JsonPrimitive(place.name),
                "style" to JsonPrimitive(r.prefs.todayStyle.look.name.lowercase()),
                "labelNext" to JsonPrimitive(words.next),
                "labelLeft" to JsonPrimitive(words.left),
                "labelUntil" to JsonPrimitive(words.until),
                "unitH" to JsonPrimitive(words.h),
                "unitM" to JsonPrimitive(words.m),
                "entries" to JsonArray(entries),
            ),
        ).toString()
    }

    class Words(val next: String, val left: String, val until: String, val h: String, val m: String)

    /** Sends the snapshot when it changed. Safe to call often, and with no watch paired. */
    fun send(context: Context) {
        val app = context.applicationContext as? PrayerApp ?: return
        val r = app.state.widgetResolver()
        val words = Words(
            next = context.getString(com.prayertimesasia.app.R.string.today_nextPrayer),
            left = context.getString(com.prayertimesasia.app.R.string.today_leftLabel),
            until = context.getString(com.prayertimesasia.app.R.string.today_untilName),
            h = context.getString(com.prayertimesasia.app.R.string.phone_unit_h),
            m = context.getString(com.prayertimesasia.app.R.string.phone_unit_m),
        )
        val json = snapshotJson(r, Instant.now(), words) ?: return
        // The snapshot starts "now"; compare only what the watch would show differently.
        if (json == lastSent) return
        lastSent = json
        val request = PutDataMapRequest.create(PATH).apply { dataMap.putString("json", json) }
            .asPutDataRequest().setUrgent()
        Wearable.getDataClient(context).putDataItem(request)
    }
}
