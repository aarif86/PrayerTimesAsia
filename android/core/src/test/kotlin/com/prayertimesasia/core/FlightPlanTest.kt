package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Duration
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId

class FlightPlanTest {
    private val sg = Coordinates(1.3521, 103.8198)
    private val london = Coordinates(51.5074, -0.1278)
    private val singapore = Place(name = "Singapore", countryCode = "SG", timeZoneId = "Asia/Singapore", coordinates = sg)
    private val lon = Place(name = "London", countryCode = "GB", timeZoneId = "Europe/London", coordinates = london)
    private val kl = Place(name = "Kuala Lumpur", countryCode = "MY", timeZoneId = "Asia/Kuala_Lumpur", coordinates = Coordinates(3.139, 101.6869))
    private fun at(p: Place, y: Int, m: Int, d: Int, h: Int, min: Int): Instant =
        LocalDateTime.of(y, m, d, h, min).atZone(ZoneId.of(p.timeZoneId)).toInstant()

    @Test fun midpointIsBetweenTheCities() {
        val mid = FlightPlan.intermediate(sg, london, 0.5)
        assertEquals(Geo.distanceKm(sg, mid), Geo.distanceKm(mid, london), 5.0)
    }

    @Test fun estimateOnlyWhileFlying() {
        val t = Instant.ofEpochSecond(1_800_000_000)
        assertNull(FlightPlan.estimate(sg, london, t, t.plus(Duration.ofHours(1)), t.minusSeconds(10)))
        assertNotNull(FlightPlan.estimate(sg, london, t, t.plus(Duration.ofHours(1)), t.plus(Duration.ofMinutes(30))))
    }

    @Test fun clockHourIsTwelveFacingTheQibla() {
        val q = Geo.qiblaBearing(sg)
        assertEquals(12, FlightPlan.clockHour(sg, q))
        assertEquals(3, FlightPlan.clockHour(sg, q - 90))
        assertEquals(9, FlightPlan.clockHour(sg, q + 90))
    }

    @Test fun shortHopHasDhuhrAndRowsInOrder() {
        val rows = FlightPlan.rows(singapore, kl, at(singapore, 2027, 3, 10, 12, 0), at(kl, 2027, 3, 10, 13, 5))
        assertTrue(rows.any { it.prayer == Prayer.DHUHR })
        for (i in 1 until rows.size) assertTrue(!rows[i].start.isBefore(rows[i - 1].start))
    }

    @Test fun nightFlightToLondonMeetsFajr() {
        val rows = FlightPlan.rows(singapore, lon, at(singapore, 2027, 3, 10, 23, 55), at(lon, 2027, 3, 11, 5, 50))
        assertTrue(rows.any { it.prayer == Prayer.FAJR })
    }

    @Test fun landingBeforeTakeOffGivesNothing() {
        val t = Instant.ofEpochSecond(1_800_000_000)
        assertTrue(FlightPlan.rows(singapore, kl, t, t.minusSeconds(60)).isEmpty())
    }
}
