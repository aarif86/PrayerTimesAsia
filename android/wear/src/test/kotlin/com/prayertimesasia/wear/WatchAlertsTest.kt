package com.prayertimesasia.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class WatchAlertsTest {
    private fun e(p: String, name: String, h: Int, m: Int, day: Int = 0) =
        WatchSnapshot.Entry(p, name, day * 86400L + h * 3600L + m * 60L, "$h:$m")

    private val day = listOf(
        e("fajr", "Subuh", 5, 41), e("sunrise", "Syuruk", 6, 58), e("dhuhr", "Zohor", 13, 6),
        e("asr", "Asar", 16, 28), e("maghrib", "Maghrib", 19, 12), e("isha", "Isyak", 20, 22),
        e("fajr", "Subuh", 5, 42, 1),
    )

    private fun at(h: Int, m: Int, day: Int = 0) = day * 86400L + h * 3600L + m * 60L

    @Test fun withNoPhoneChoicesTheFiveDailyPrayersAlertButNotSunrise() {
        val s = WatchSnapshot(entries = day, fromWatch = true)
        assertEquals("Zohor", WatchAlerts.next(s, at(6, 0))!!.name)
    }

    @Test fun followsThePhonesChoicesAndSkipsPrayersSetToOff() {
        val s = WatchSnapshot(
            entries = day,
            alertKeys = mapOf("fajr" to "azan", "sunrise" to "off", "dhuhr" to "off", "asr" to "notify", "maghrib" to "alarm", "isha" to "off"),
        )
        assertEquals("Asar", WatchAlerts.next(s, at(6, 0))!!.name)
        assertEquals("Subuh", WatchAlerts.next(s, at(19, 30))!!.name)
    }

    @Test fun thePrayerThatJustAlertedIsNotPickedAgain() {
        val s = WatchSnapshot(entries = day, fromWatch = true)
        assertEquals("Asar", WatchAlerts.next(s, at(13, 6))!!.name)
    }

    @Test fun noTimesLeftMeansNoAlert() {
        val s = WatchSnapshot(entries = day, fromWatch = true)
        assertNull(WatchAlerts.next(s, at(6, 0, 1)))
    }
}
