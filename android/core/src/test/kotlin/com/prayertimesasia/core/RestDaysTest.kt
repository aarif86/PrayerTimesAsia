package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Rest days: alerts stay quiet while resting, never for ever. Fasts to make up never go below zero. */
class RestDaysTest {
    @Test fun notRestingIsNeverQuiet() {
        assertFalse(Preferences().restQuietAt("2026-12-09"))
    }

    @Test fun restingIsQuietForFifteenDaysThenAlertsReturn() {
        val p = Preferences(trackerPausedSince = "2026-12-01")
        assertTrue(p.restQuietAt("2026-12-09"))
        assertTrue(p.restQuietAt("2026-12-16"))
        assertFalse(p.restQuietAt("2026-12-17"))
    }

    @Test fun nifasMayStayQuietForFortyDays() {
        val p = Preferences(trackerPausedSince = "2026-12-01", restReason = "nifas")
        assertTrue(p.restQuietAt("2027-01-10"))
        assertFalse(p.restQuietAt("2027-01-11"))
    }

    @Test fun switchedOffIsNeverQuiet() {
        assertFalse(Preferences(trackerPausedSince = "2026-12-01", restQuiet = false).restQuietAt("2026-12-02"))
    }

    @Test fun fastsToMakeUpAddsRecordAndDaysThenSubtractsMadeUp() {
        val p = Preferences(
            fastLog = mapOf("2026-02-10" to FastMark.PERIOD, "2026-02-11" to FastMark.FASTED, "2026-02-12" to FastMark.SICK, "2026-03-25" to FastMark.QADHA),
            fastOwed = listOf(FastOwed("a", "nursing", 90)), fastMadeUp = 2,
        )
        val s = p.fastsToMakeUp()
        assertEquals(2, s.record)
        assertEquals(90, s.added)
        assertEquals(3, s.madeUp)
        assertEquals(89, s.total)
    }

    @Test fun fastsToMakeUpNeverBelowZero() {
        assertEquals(0, Preferences(fastMadeUp = 5).fastsToMakeUp().total)
    }
}
