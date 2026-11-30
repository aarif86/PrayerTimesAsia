package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant

/** Same cases as web/tests/endReminder.test.ts. */
class EndReminderTest {
    private val H = 3600L
    private fun win(p: Prayer, hours: Double) = PrayerWindow(p, Instant.ofEpochSecond(0), Instant.ofEpochSecond((hours * H).toLong()))

    @Test fun offForEveryPrayerToStartWith() {
        assertTrue(EndReminder.DEFAULT_MINUTES.values.all { it == 0 })
        assertEquals(EndReminder.DEFAULT_MINUTES, EndReminder.clean(null))
    }

    @Test fun keepsOnlyValidChoicesAndIsyakGetsOnly30() {
        val c = EndReminder.clean(mapOf("asr" to 20, "dhuhr" to 7, "isha" to 20, "fajr" to 30, "bogus" to 10))
        assertEquals(mapOf("fajr" to 30, "dhuhr" to 0, "asr" to 20, "maghrib" to 0, "isha" to 0), c)
        assertEquals(30, EndReminder.clean(mapOf("isha" to 30))["isha"])
    }

    @Test fun firesChosenMinutesBeforeTheEnd() {
        assertEquals(20, EndReminder.left(win(Prayer.ASR, 2.5), 20))
    }

    @Test fun shortWindowNeverFiresEarlierThanAThird() {
        assertEquals(21, EndReminder.left(win(Prayer.MAGHRIB, 1 + 5.0 / 60), 30))
    }

    @Test fun offAndIsya() {
        assertNull(EndReminder.left(win(Prayer.ASR, 2.0), 0))
        assertEquals(30, EndReminder.left(win(Prayer.ISHA, 9.0), 30))
    }
}
