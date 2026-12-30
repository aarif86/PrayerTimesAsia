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
    internal val themeOrder = listOf("rhyme", "bulletin", "sun", "barakah", "arabic")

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

    // ---- Mix and match (30 Dec 2026): voices, styles and pet names. Same rule as web funLines.ts and iPhone FunLines.swift ----

    val voices = listOf("classic", "gentle", "encouraging", "mindful", "loving", "caring")
    val styles: List<String> get() = themeOrder
    const val MAX_PET_NAMES = 3
    const val MAX_PET_LENGTH = 20
    private val prayerIndex = mapOf("fajr" to 0, "dhuhr" to 1, "asr" to 2, "maghrib" to 3, "isha" to 4)

    /** Carry the older single choice over to the new settings. */
    fun mixFrom(mode: FunMode): ReminderMix = when (mode) {
        FunMode.SURPRISE -> ReminderMix(mixOn = true, picks = styles)
        FunMode.PLAIN -> ReminderMix()
        else -> ReminderMix(picks = listOf(mode.raw))
    }

    /** Only known picks, no repeats. Mix off keeps one. Never empty. */
    fun cleanPicks(picks: List<String>, mixOn: Boolean): List<String> {
        val known = (voices + styles).toSet()
        val out = picks.filter { it in known }.distinct()
        if (out.isEmpty()) return listOf("classic")
        return if (mixOn) out else listOf(out[0])
    }

    /** Up to 3 names, trimmed, 20 characters at most, no repeats (any case). */
    fun cleanPets(pets: List<String>): List<String> {
        val out = mutableListOf<String>()
        for (raw in pets) {
            val flat = raw.replace(Regex("[\\r\\n\\t]+"), " ").trim()
            val end = if (flat.codePointCount(0, flat.length) > MAX_PET_LENGTH) flat.offsetByCodePoints(0, MAX_PET_LENGTH) else flat.length
            val t = flat.substring(0, end).trim()
            if (t.isNotEmpty() && out.none { it.lowercase() == t.lowercase() }) out.add(t)
            if (out.size == MAX_PET_NAMES) break
        }
        return out
    }

    /** Today's pick: one of the ticks, a different one each day. */
    fun dayPick(picks: List<String>, day: Int): String = picks[Math.floorMod(day, picks.size)]

    /** The name goes first, so the first letter drops to lower case, except for the prayer name and "I". */
    fun withPetName(pet: String, line: String, prayerName: String): String {
        val keep = line.startsWith(prayerName) || line.startsWith("I ") || line.startsWith("I'")
        if (keep || line.isEmpty()) return "$pet, $line"
        val first = line.codePointAt(0)
        val n = Character.charCount(first)
        return "$pet, " + line.substring(0, n).lowercase() + line.substring(n)
    }

    /** Does the mix include at least one style (rhyme, bulletin, sun, barakah, arabic)? */
    fun mixHasStyle(mix: ReminderMix): Boolean = mix.mixOn && cleanPicks(mix.picks, true).any { it in styles }

    /** The text of one reminder. classic() gives the older plain line. */
    fun reminderLine(mix: ReminderMix, lang: RamadanContent.Lang, prayer: Prayer, friday: Boolean, ramadan: Boolean, hijriDay: Int,
                     year: Int, month: Int, day: Int, name: String, iftar: Boolean = false, classic: () -> String): String {
        val picks = cleanPicks(mix.picks, mix.mixOn)
        val d = AlertLines.dayNumber(year, month, day)
        val pick = dayPick(picks, d)
        val key = prayer.raw
        val idx = prayerIndex[key]
        var line: String? = null
        var styled = false
        if (lang == RamadanContent.Lang.EN && idx != null) {
            val slot = Math.floorDiv(d, picks.size)
            if (pick in styles && iftar && !(mix.mixOn && ramadan)) {
                // The Iftar alert keeps its own words unless the Ramadan set applies.
            } else if (pick in styles) {
                styled = true
                line = when {
                    mix.mixOn && prayer == Prayer.DHUHR && friday -> FunLinesData.friday.let { it[Math.floorMod(Math.floorDiv(d, 7), it.size)] }
                    mix.mixOn && ramadan && FunLinesData.ramadan[key] != null -> FunLinesData.ramadan.getValue(key).let { it[Math.floorMod(hijriDay - 1, it.size)] }
                    else -> FunLinesData.themes[pick]?.get(key)?.let { it[Math.floorMod(slot, it.size)] }
                }
            } else if (pick != "classic") {
                line = ToneLinesData.tones[pick]?.get(key)?.let { it[Math.floorMod(slot, it.size)] }
            }
        }
        val text = line?.replace("{p}", name) ?: classic()
        if ((styled && line != null) || !mix.petOn || idx == null) return text
        val pets = cleanPets(mix.pets)
        if (pets.isEmpty()) return text
        return withPetName(pets[Math.floorMod(d * 5 + idx, pets.size)], text, name)
    }
}

/** How should we remind you: a voice or style for each day, with optional pet names. */
data class ReminderMix(
    val mixOn: Boolean = false,
    val picks: List<String> = listOf("classic"),
    val petOn: Boolean = false,
    val pets: List<String> = emptyList(),
)
