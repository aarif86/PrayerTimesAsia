package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.ZoneId
import java.time.ZonedDateTime

class MoonSightingTest {
    private val zone = ZoneId.of("Asia/Singapore")
    private fun at(s: String) = ZonedDateTime.of(java.time.LocalDateTime.parse(s), zone)

    private fun entry(authority: String, status: CalendarAnnouncement.Status, date: String = "2027-02-08") = CalendarAnnouncement(
        event = HijriEvent.RAMADAN, hijriYear = 1448, authority = authority, country = "SG", date = date,
        status = status, basis = "hisab")

    private fun calendar(vararg e: CalendarAnnouncement) = CalendarDataset(1, "CC-BY-4.0", e.toList())
    private val expected = calendar(entry("MUIS", CalendarAnnouncement.Status.EXPECTED))

    @Test fun offerShowsOnlyOnTheSightingEvening() {
        // first day 8 Feb, so the moon is looked for on the evening of 6 Feb
        assertNull(MoonSighting.invite(expected, "SG", at("2027-02-06T11:59:00")))
        assertNotNull(MoonSighting.invite(expected, "SG", at("2027-02-06T12:00:00")))
        assertNotNull(MoonSighting.invite(expected, "SG", at("2027-02-07T05:59:00")))
        assertNull(MoonSighting.invite(expected, "SG", at("2027-02-07T06:01:00")))
    }

    @Test fun noOfferOnceTheAuthorityHasAnnounced() {
        val done = calendar(entry("MUIS", CalendarAnnouncement.Status.ANNOUNCED))
        assertNull(MoonSighting.invite(done, "SG", at("2027-02-06T20:00:00")))
    }

    @Test fun otherAuthoritiesUseTheMuisExpectedDay() {
        assertEquals("JAKIM", MoonSighting.invite(expected, "MY", at("2027-02-06T20:00:00"))?.authority)
        assertEquals("KEMENAG", MoonSighting.invite(expected, "ID", at("2027-02-06T20:00:00"))?.authority)
    }

    @Test fun otherCountriesGetNoOffer() {
        assertNull(MoonSighting.invite(expected, "GB", at("2027-02-06T20:00:00")))
        assertNull(MoonSighting.invite(expected, null, at("2027-02-06T20:00:00")))
    }

    @Test fun lastYearsAnnouncementDoesNotHideThisYearsOffer() {
        val old = entry("MUIS", CalendarAnnouncement.Status.ANNOUNCED, "2026-02-19").copy(hijriYear = 1447)
        val c = calendar(old, entry("MUIS", CalendarAnnouncement.Status.EXPECTED))
        assertEquals(1448, MoonSighting.invite(c, "SG", at("2027-02-06T20:00:00"))?.hijriYear)
    }

    @Test fun announcedLookup() {
        val c = calendar(entry("MUIS", CalendarAnnouncement.Status.ANNOUNCED, "2027-02-09"))
        assertEquals("2027-02-09", MoonSighting.announced(c, "MUIS", HijriEvent.RAMADAN, 1448)?.date)
        assertNull(MoonSighting.announced(c, "JAKIM", HijriEvent.RAMADAN, 1448))
        assertNull(MoonSighting.announced(c, "MUIS", HijriEvent.RAMADAN, 1447))   // last year never counts
    }
}
