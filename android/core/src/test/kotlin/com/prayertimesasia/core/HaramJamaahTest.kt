package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Duration
import java.time.Instant

/** Same cases as web tests/haramJamaah.test.ts and ios HaramJamaahTests.swift. */
class HaramJamaahTest {
    private val base = Instant.ofEpochSecond(1_800_000_000)
    private fun times(): Map<Prayer, Instant> = mapOf(
        Prayer.FAJR to base, Prayer.SUNRISE to base.plusSeconds(4800), Prayer.DHUHR to base.plusSeconds(7 * 3600),
        Prayer.ASR to base.plusSeconds(10 * 3600), Prayer.MAGHRIB to base.plusSeconds(12 * 3600), Prayer.ISHA to base.plusSeconds(13 * 3600 + 1800),
    )
    private fun at(minutes: Long): Instant = base.plus(Duration.ofMinutes(minutes))

    @Test fun findsTheTwoHarams() {
        assertEquals(HaramJamaah.Site.MAKKAH, HaramJamaah.site(Coordinates(21.4225, 39.8262)))
        assertEquals(HaramJamaah.Site.MADINAH, HaramJamaah.site(Coordinates(24.4672, 39.6111)))
        assertNull(HaramJamaah.site(Coordinates(1.3521, 103.8198)))
        assertNull(HaramJamaah.site(Coordinates(21.5433, 39.1728))) // Jeddah
    }

    @Test fun firstCallBeforeSubuh() {
        val p = HaramJamaah.phase(at(-40), times(), false) as HaramJamaah.Phase.BeforeAzan
        assertEquals(Prayer.FAJR, p.prayer)
        assertTrue(p.firstCall)
        assertNull(HaramJamaah.phase(at(-90), times(), false))
    }

    @Test fun waitingThenNearlyThenPassed() {
        val w = HaramJamaah.phase(at(5), times(), false) as HaramJamaah.Phase.Waiting
        assertEquals(at(14), w.earliest)
        assertEquals(at(20), w.latest)
        assertFalse(w.nearly)
        assertTrue((HaramJamaah.phase(at(18), times(), false) as HaramJamaah.Phase.Waiting).nearly)
        assertNotNull(HaramJamaah.phase(at(30), times(), false) as HaramJamaah.Phase.Passed)
        assertNull(HaramJamaah.phase(at(45), times(), false))
    }

    @Test fun fridayZohorHasNoWait() {
        val z = base.plusSeconds(7 * 3600)
        assertFalse((HaramJamaah.phase(z.minusSeconds(600), times(), true) as HaramJamaah.Phase.Friday).started)
        assertTrue((HaramJamaah.phase(z.plusSeconds(600), times(), true) as HaramJamaah.Phase.Friday).started)
    }

    @Test fun maghribIsShort() {
        val m = base.plusSeconds(12 * 3600)
        val w = HaramJamaah.phase(m.plusSeconds(60), times(), false) as HaramJamaah.Phase.Waiting
        assertEquals(m.plusSeconds(480), w.latest)
    }

    @Test fun ramadanIsyakCardStaysForTaraweeh() {
        val isha = base.plusSeconds(810 * 60)
        assertNull(HaramJamaah.phase(isha.plusSeconds(30 * 60), times(), false, ramadan = false))
        val p = HaramJamaah.phase(isha.plusSeconds(30 * 60), times(), false, ramadan = true) as HaramJamaah.Phase.Passed
        assertEquals(Prayer.ISHA, p.prayer)
        assertNull(HaramJamaah.phase(isha.plusSeconds(70 * 60), times(), false, ramadan = true))
    }

    @Test fun janazahTextHasAGroupVersion() {
        assertTrue(JanazahText.deceased(JanazahText.Gender.GROUP).ru.contains("lahum"))
        assertTrue(JanazahText.niat(JanazahText.Gender.GROUP).ru.contains("amwati"))
        assertTrue(JanazahText.all(JanazahText.Gender.GROUP).ru.contains("ajrahum"))
    }
}
