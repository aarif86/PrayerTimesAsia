package com.prayertimesasia.wear

/**
 * What leads the watch screen, by the phone's rule: while a prayer's time is open that prayer
 * leads with the time left; from Syuruk to Zohor the next prayer leads. Minutes only.
 */
data class Lead(
    val name: String,
    val inWindow: Boolean,
    val nextName: String,
    val prayer: String,
    /** "19m" or "1h 9m", rounded up, never seconds. */
    val count: String,
    val kicker: String,
    val label: String,
    /** How far through this stretch we are, 0 to 1, for the ring. */
    val progress: Float,
    /** The moment the count runs to, in seconds. */
    val targetSec: Long = 0,
    /** The next prayer's name, for "Zohor in 57m". */
    val nextPrayerName: String = "",
) {
    companion object {
        fun of(s: WatchSnapshot, nowSec: Long): Lead? {
            val all = s.entries.sortedBy { it.t }
            val next = all.firstOrNull { it.t > nowSec } ?: return null
            val current = all.lastOrNull { it.t <= nowSec } ?: return null
            val inWindow = current.p != "sunrise"
            val target = next.t
            val start = current.t
            val progress = ((nowSec - start).toFloat() / (target - start).coerceAtLeast(1)).coerceIn(0f, 1f)
            val count = minutes(target - nowSec, s.unitH, s.unitM)
            val name = if (inWindow) current.name else next.name
            val prayer = if (inWindow) current.p else next.p
            return Lead(
                name = name, inWindow = inWindow, nextName = next.name, prayer = prayer, count = count,
                kicker = if (inWindow) current.name else s.labelNext,
                label = if (inWindow) s.labelLeft else s.labelUntil.replace("{name}", next.name),
                progress = progress, targetSec = target, nextPrayerName = next.name,
            )
        }

        /** "1h 9m" or "9m", rounded up to the minute. */
        fun minutes(seconds: Long, h: String, m: String): String {
            val total = ((seconds.coerceAtLeast(0) + 59) / 60).toInt().coerceAtLeast(1)
            val hh = total / 60
            val mm = total % 60
            return if (hh > 0) "$hh$h $mm$m" else "$total$m"
        }

        /** Today's list: the six times of the local day that [nowSec] falls in, by the day of the first Subuh at or before it. */
        fun today(s: WatchSnapshot, nowSec: Long): List<WatchSnapshot.Entry> {
            val all = s.entries.sortedBy { it.t }
            val fajrs = all.filter { it.p == "fajr" }
            val startFajr = fajrs.lastOrNull { it.t <= nowSec } ?: fajrs.firstOrNull() ?: return emptyList()
            val nextFajr = fajrs.firstOrNull { it.t > startFajr.t }?.t ?: Long.MAX_VALUE
            return all.filter { it.t >= startFajr.t && it.t < nextFajr }
        }
    }
}
