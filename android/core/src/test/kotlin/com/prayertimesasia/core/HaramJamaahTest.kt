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
        val p = HaramJamaah.phase(at(-40), times(), HaramJamaah.Site.MAKKAH, false) as HaramJamaah.Phase.BeforeAzan
        assertEquals(Prayer.FAJR, p.prayer)
        assertTrue(p.firstCall)
        assertNull(HaramJamaah.phase(at(-90), times(), HaramJamaah.Site.MAKKAH, false))
    }

    @Test fun waitingThenNearlyThenPassed() {
        val w = HaramJamaah.phase(at(5), times(), HaramJamaah.Site.MAKKAH, false) as HaramJamaah.Phase.Waiting
        assertEquals(at(14), w.earliest)
        assertEquals(at(20), w.latest)
        assertFalse(w.nearly)
        assertTrue((HaramJamaah.phase(at(18), times(), HaramJamaah.Site.MAKKAH, false) as HaramJamaah.Phase.Waiting).nearly)
        assertNotNull(HaramJamaah.phase(at(30), times(), HaramJamaah.Site.MAKKAH, false) as HaramJamaah.Phase.Passed)
        assertNull(HaramJamaah.phase(at(45), times(), HaramJamaah.Site.MAKKAH, false))
    }

    @Test fun fridayZohorHasNoWait() {
        val z = base.plusSeconds(7 * 3600)
        fun part(seconds: Long) = (HaramJamaah.phase(z.plusSeconds(seconds), times(), HaramJamaah.Site.MAKKAH, true) as HaramJamaah.Phase.Friday).part
        assertEquals(HaramJamaah.FridayPart.BEFORE, part(-600))
        assertEquals(HaramJamaah.FridayPart.AZAN, part(240))
        assertEquals(HaramJamaah.FridayPart.KHUTBAH, part(300))
        val line = HaramJamaah.fridayLine(z, HaramJamaah.Site.MAKKAH)
        assertEquals(0 to 0.0, line.position(z.minusSeconds(600)))
        assertEquals(1, line.position(z.plusSeconds(44 * 60)).first)
    }

    @Test fun maghribIsShort() {
        val m = base.plusSeconds(12 * 3600)
        val w = HaramJamaah.phase(m.plusSeconds(60), times(), HaramJamaah.Site.MAKKAH, false) as HaramJamaah.Phase.Waiting
        assertEquals(m.plusSeconds(480), w.latest)
    }

    @Test fun ramadanIsyakCardStaysForTaraweeh() {
        val isha = base.plusSeconds(810 * 60)
        assertNull(HaramJamaah.phase(isha.plusSeconds(30 * 60), times(), HaramJamaah.Site.MAKKAH, false, ramadan = false))
        val p = HaramJamaah.phase(isha.plusSeconds(30 * 60), times(), HaramJamaah.Site.MAKKAH, false, ramadan = true) as HaramJamaah.Phase.Passed
        assertEquals(Prayer.ISHA, p.prayer)
        assertNull(HaramJamaah.phase(isha.plusSeconds(70 * 60), times(), HaramJamaah.Site.MAKKAH, false, ramadan = true))
    }

    @Test fun qubaHasItsOwnCircleAndTimes() {
        val quba = HaramJamaah.Site.QUBA
        assertEquals(quba, HaramJamaah.site(Coordinates(24.4392, 39.6172)))
        assertEquals(quba, HaramJamaah.site(Coordinates(24.4437, 39.6172))) // 500 m north
        assertEquals(HaramJamaah.Site.MADINAH, HaramJamaah.site(Coordinates(24.4502, 39.6172))) // 1.2 km north
        val prayers = listOf(Prayer.FAJR, Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)
        assertEquals(listOf(25, 20, 20, 10, 20), prayers.map { HaramJamaah.gap(it, quba)!!.low })
        assertEquals(listOf(10, 20, 20, 10, 10), prayers.map { HaramJamaah.gap(it, quba, ramadan = true)!!.low })
        assertTrue(prayers.all { HaramJamaah.gap(it, quba)!!.single })
        assertNull(HaramJamaah.phase(at(-40), times(), quba, false))
        assertFalse((HaramJamaah.phase(at(-15), times(), quba, false) as HaramJamaah.Phase.BeforeAzan).firstCall)
        assertEquals(at(730), (HaramJamaah.phase(at(723), times(), quba, false) as HaramJamaah.Phase.Waiting).latest)
        assertNotNull(HaramJamaah.phase(at(732), times(), quba, false) as HaramJamaah.Phase.Passed)
    }

    @Test fun qubaNeverHasAJanazahPart() {
        val quba = HaramJamaah.Site.QUBA
        val all = Prayer.entries.filter { it != Prayer.SUNRISE }
        for (ramadan in listOf(false, true)) for (p in all) assertFalse(HaramJamaah.Step.JANAZAH in HaramJamaah.line(p, base, quba, ramadan).steps)
        assertFalse(HaramJamaah.Step.JANAZAH in HaramJamaah.fridayLine(base, quba).steps)
    }

    @Test fun theLineMovesThroughEqualParts() {
        val line = HaramJamaah.line(Prayer.MAGHRIB, at(720), HaramJamaah.Site.QUBA)
        assertEquals(0 to 0.0, line.position(at(700)))
        assertEquals(1 to 0.5, line.position(at(725)))
        assertEquals(2 to 1.0, line.position(at(900)))
        for (site in HaramJamaah.Site.entries) for (ramadan in listOf(false, true)) for (p in Prayer.entries.filter { it != Prayer.SUNRISE }) {
            val l = HaramJamaah.line(p, base, site, ramadan)
            assertEquals(l.steps.size + 1, l.marks.size)
            assertEquals(l.marks.sorted(), l.marks)
        }
    }

    @Test fun janazahTextHasAGroupVersion() {
        assertTrue(JanazahText.deceased(JanazahText.Gender.GROUP).ru.contains("lahum"))
        assertTrue(JanazahText.niat(JanazahText.Gender.GROUP).ru.contains("amwat"))
        assertTrue(JanazahText.all(JanazahText.Gender.GROUP).ru.contains("ajrahum"))
    }
}
