package com.prayertimesasia.core

import java.time.Instant
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

/** "Match my masjid". Same cases as web tests/nudge.test.ts. */
class NudgeTest {
    private val base = Instant.ofEpochSecond(1_800_000_000)
    private fun day() = PrayerDay(2026, 11, 30, Prayer.all.mapIndexed { i, p -> p to base.plusSeconds(i * 3600L) }.toMap())

    @Test fun onlyTimesWorkedOutOnThePhoneMayBeNudged() {
        assertTrue(Nudge.allowed(TimeKind.CALCULATED))
        assertTrue(Nudge.allowed(TimeKind.FORMULA))
        assertFalse(Nudge.allowed(TimeKind.PUBLISHED))
        assertFalse(Nudge.allowed(TimeKind.MASJID))
    }

    @Test fun keepsTenMinutesAndDropsZerosAndSunrise() {
        assertEquals(mapOf("maghrib" to 10, "isha" to -10), Nudge.clean(mapOf("maghrib" to 99, "asr" to 0, "sunrise" to 5, "isha" to -99)))
    }

    @Test fun movesOnlyTheChosenPrayerAndNeverSunrise() {
        val d = day()
        val moved = Nudge.apply(d, mapOf("maghrib" to 2, "fajr" to -3, "sunrise" to 5))
        assertEquals(120L, moved.time(Prayer.MAGHRIB).epochSecond - d.time(Prayer.MAGHRIB).epochSecond)
        assertEquals(-180L, moved.time(Prayer.FAJR).epochSecond - d.time(Prayer.FAJR).epochSecond)
        assertEquals(d.time(Prayer.SUNRISE), moved.time(Prayer.SUNRISE))
        assertEquals(d.time(Prayer.DHUHR), moved.time(Prayer.DHUHR))
        assertEquals(mapOf(Prayer.MAGHRIB to 2, Prayer.FAJR to -3), moved.nudged)
    }

    @Test fun imsakStaysWhereItWasWhenSubuhMoves() {
        val d = day()
        assertEquals(d.time(Prayer.FAJR), Nudge.apply(d, mapOf("fajr" to 4)).fajrAsCalculated)
    }

    @Test fun nothingNudgedGivesTheSameDay() {
        val d = day()
        assertSame(d, Nudge.apply(d, emptyMap()))
    }
}
