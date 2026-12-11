package com.prayertimesasia.core

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** The choice in Settings, Fun reminders. Surprise me is the default. */
@Serializable
enum class FunMode(val raw: String) {
    @SerialName("surprise") SURPRISE("surprise"),
    @SerialName("plain") PLAIN("plain"),
    @SerialName("rhyme") RHYME("rhyme"),
    @SerialName("bulletin") BULLETIN("bulletin"),
    @SerialName("sun") SUN("sun"),
    @SerialName("barakah") BARAKAH("barakah"),
    @SerialName("arabic") ARABIC("arabic");

    companion object {
        fun of(raw: String?): FunMode? = entries.firstOrNull { it.raw == raw }
    }
}

/**
 * Fun prayer reminders, approved by Ustaz Aarif Raziff on 5 Dec 2026. Lines live
 * in data/fun-reminder-lines.json (English only for now, Malay and Indonesian
 * keep the plain lines until native writers have done their own).
 *
 * One theme for the whole day, picked from the date alone so it works offline
 * and every platform agrees. In Surprise me the day rotates Rhyme, Daily bulletin,
 * Sun talks, Barakah day and Arabic and English, never the same theme two days
 * running, and a line comes back only after about 120 days. Fridays use the Friday set at Jumaat, and Ramadan
 * uses the Ramadan rhyme set, one line per day of the month. A chosen favourite
 * theme is used every day. Plain classic gives back the older lines.
 * Same rule as web/src/core/funLines.ts and ios Core/FunLines.swift.
 */
object FunLines {
    private val themeOrder = listOf("rhyme", "bulletin", "sun", "barakah", "arabic")

    /** The theme in Surprise me on this day (1970-01-01 is day 0). Never the same on two days in a row. */
    fun surpriseTheme(day: Int): String = themeOrder[Math.floorMod(day + Math.floorDiv(day, themeOrder.size), themeOrder.size)]

    /** The fun line for this prayer on this date, or null when the plain line should be used (Plain classic, sunrise, or any language but English). */
    fun line(mode: FunMode, lang: RamadanContent.Lang, prayer: Prayer, friday: Boolean, ramadan: Boolean, hijriDay: Int,
             year: Int, month: Int, day: Int, name: String): String? {
        if (mode == FunMode.PLAIN || lang != RamadanContent.Lang.EN || prayer == Prayer.SUNRISE) return null
        val d = AlertLines.dayNumber(year, month, day)
        val key = prayer.raw
        val line = if (mode == FunMode.SURPRISE) {
            when {
                prayer == Prayer.DHUHR && friday -> FunLinesData.friday.let { it[Math.floorMod(Math.floorDiv(d, 7), it.size)] }
                ramadan && FunLinesData.ramadan[key] != null -> FunLinesData.ramadan.getValue(key).let { it[Math.floorMod(hijriDay - 1, it.size)] }
                else -> (FunLinesData.themes[surpriseTheme(d)]?.get(key) ?: return null).let { it[Math.floorMod(Math.floorDiv(d, themeOrder.size), it.size)] }
            }
        } else {
            (FunLinesData.themes[mode.raw]?.get(key) ?: return null).let { it[Math.floorMod(d, it.size)] }
        }
        return line.replace("{p}", name)
    }
}
