package com.prayertimesasia.core

import java.time.LocalDate
import java.time.ZonedDateTime

/**
 * The moon sighting card: on the evening the moon is looked for, the Prayer screen offers
 * "Tell me when it is announced". The server side (tools/moon_watch.py) writes the official date into
 * data/calendar.json the moment the person's own authority announces it. Same rules as iPhone
 * (MoonFollow.swift), so the three platforms agree on when the offer shows.
 */
object MoonSighting {
    data class Invite(val event: HijriEvent, val authority: String, val hijriYear: Int, val firstDay: LocalDate) {
        val key: String get() = "moon.${event.raw}.$hijriYear"
    }

    fun authorityFor(country: String?): String? = when (country?.uppercase()) {
        "SG" -> "MUIS"
        "MY" -> "JAKIM"
        "ID" -> "KEMENAG"
        "BN" -> "KHEU"
        else -> null
    }

    /** How the authority is written on the card (a name, not a translated word). */
    fun displayName(authority: String): String = when (authority) {
        "KEMENAG" -> "Kemenag"
        "KHEU" -> "Brunei Religious Affairs"
        else -> authority
    }

    /**
     * The offer to show now, if any: from noon two days before the first day (the evening the moon is looked
     * for) until 6 am the day before it. Other authorities are compared with MUIS's expected day.
     */
    fun invite(calendar: CalendarDataset, country: String?, now: ZonedDateTime): Invite? {
        val authority = authorityFor(country) ?: return null
        for (event in listOf(HijriEvent.RAMADAN, HijriEvent.SYAWAL)) {
            val mine = calendar.announcements.filter { it.event == event && it.authority == authority }
            if (mine.any { it.status == CalendarAnnouncement.Status.ANNOUNCED }) continue
            val ref = mine.firstOrNull()
                ?: calendar.announcements.firstOrNull { it.event == event && it.authority == "MUIS" } ?: continue
            val first = runCatching { LocalDate.parse(ref.date) }.getOrNull() ?: continue
            val start = first.minusDays(2).atTime(12, 0).atZone(now.zone)
            val end = first.minusDays(1).atTime(6, 0).atZone(now.zone)
            if (!now.isBefore(start) && !now.isAfter(end)) return Invite(event, authority, ref.hijriYear, first)
        }
        return null
    }

    /** The authority's own announced date for this event, if it has announced. */
    fun announced(calendar: CalendarDataset, authority: String, event: HijriEvent): CalendarAnnouncement? =
        calendar.announcements.firstOrNull {
            it.event == event && it.authority == authority && it.status == CalendarAnnouncement.Status.ANNOUNCED
        }
}
