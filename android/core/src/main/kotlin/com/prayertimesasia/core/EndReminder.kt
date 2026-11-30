package com.prayertimesasia.core

/**
 * "Before time ends": one quiet reminder shortly before a prayer's time runs out.
 * Optional, Off for every prayer until the person picks a time. Same rules as web
 * core/endReminder.ts and ios Core/EndReminder.swift.
 *
 * It only says when the time ends by the chosen timetable. Isyak runs through the night,
 * so its one choice is 30 minutes before Subuh.
 */
object EndReminder {
    val CHOICES = listOf(10, 15, 20, 30)
    /** What a prayer switches to the first time the person turns this on. */
    const val DEFAULT = 20
    /** Isyak's only choice, in minutes before Subuh. */
    const val ISHA_MINUTES = 30
    val PRAYERS = listOf(Prayer.FAJR, Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)
    val DEFAULT_MINUTES: Map<String, Int> = PRAYERS.associate { it.raw to 0 }

    fun choicesFor(prayer: Prayer): List<Int> = if (prayer == Prayer.ISHA) listOf(ISHA_MINUTES) else CHOICES

    /** Keep only the five prayers, each with Off or one of its own choices. */
    fun clean(raw: Map<String, Int>?): Map<String, Int> {
        val out = DEFAULT_MINUTES.toMutableMap()
        raw?.forEach { (k, v) ->
            val prayer = PRAYERS.firstOrNull { it.raw == k } ?: return@forEach
            if (v in choicesFor(prayer)) out[k] = v
        }
        return out
    }

    /** The prayer whose window ends where this one's does: the name to say in "open until X". */
    fun next(prayer: Prayer): Prayer = when (prayer) {
        Prayer.FAJR -> Prayer.SUNRISE
        Prayer.DHUHR -> Prayer.ASR
        Prayer.ASR -> Prayer.MAGHRIB
        Prayer.MAGHRIB -> Prayer.ISHA
        else -> Prayer.FAJR
    }

    /**
     * Minutes left when the reminder fires, or null for none. A short window (Maghrib can
     * be just over an hour) never gets a reminder earlier than a third of the way through it.
     */
    fun left(w: PrayerWindow, minutes: Int): Int? {
        if (minutes <= 0) return null
        val third = ((w.end.epochSecond - w.start.epochSecond) / 3 / 60).toInt()
        val left = if (w.prayer == Prayer.ISHA) minutes else minOf(minutes, third)
        return left.takeIf { it >= 1 }
    }
}
