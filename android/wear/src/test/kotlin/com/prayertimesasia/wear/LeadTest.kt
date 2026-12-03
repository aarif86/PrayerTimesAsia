package com.prayertimesasia.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LeadTest {
    // Two days of times, in seconds from a made-up midnight 0.
    private fun e(p: String, name: String, h: Int, m: Int, day: Int = 0) =
        WatchSnapshot.Entry(p, name, day * 86400L + h * 3600L + m * 60L, "$h:$m")

    private val snap = WatchSnapshot(
        entries = listOf(
            e("fajr", "Subuh", 5, 41), e("sunrise", "Syuruk", 6, 58), e("dhuhr", "Zohor", 13, 6),
            e("asr", "Asar", 16, 28), e("maghrib", "Maghrib", 19, 12), e("isha", "Isyak", 20, 22),
            e("fajr", "Subuh", 5, 42, 1), e("sunrise", "Syuruk", 6, 59, 1), e("dhuhr", "Zohor", 13, 6, 1),
            e("asr", "Asar", 16, 28, 1), e("maghrib", "Maghrib", 19, 12, 1), e("isha", "Isyak", 20, 22, 1),
        ),
    )

    private fun at(h: Int, m: Int, s: Int = 0, day: Int = 0) = day * 86400L + h * 3600L + m * 60L + s

    @Test fun insidePrayerShowsTimeLeftToPrayIt() {
        val l = Lead.of(snap, at(18, 53))!!
        assertEquals("Asar", l.name)
        assertTrue(l.inWindow)
        assertEquals("Asar", l.kicker)
        assertEquals("19m", l.count)
        assertEquals("left to pray", l.label)
    }

    @Test fun betweenSyurukAndZohorTheNextPrayerLeadsNeverSunrise() {
        val l = Lead.of(snap, at(12, 9))!!
        assertEquals("Zohor", l.name)
        assertEquals("Next prayer", l.kicker)
        assertEquals("57m", l.count)
        assertEquals("until Zohor", l.label)
    }

    @Test fun afterIsyakCountsToTomorrowsSubuh() {
        val l = Lead.of(snap, at(22, 0))!!
        assertEquals("Isyak", l.name)
        assertEquals("7h 42m", l.count)
    }

    @Test fun minutesRoundUpAndNeverShowSeconds() {
        assertEquals("1m", Lead.minutes(1, "h", "m"))
        assertEquals("1m", Lead.minutes(60, "h", "m"))
        assertEquals("2m", Lead.minutes(61, "h", "m"))
        assertEquals("1h 0m", Lead.minutes(3600, "h", "m"))
        assertEquals("1h 9m", Lead.minutes(3600 + 8 * 60 + 5, "h", "m"))
    }

    @Test fun noMoreTimesMeansNothingToShow() {
        assertNull(Lead.of(snap, at(23, 0, day = 1)))
    }

    @Test fun todaysListIsTheSixTimesOfThatDay() {
        val rows = Lead.today(snap, at(22, 0))
        assertEquals(listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"), rows.map { it.p })
        assertEquals(0L, rows.first().t / 86400)
    }

    @Test fun snapshotParsesWhatThePhoneSends() {
        val json = """{"v":1,"place":"Singapore","style":"gold","labelNext":"Next prayer","labelLeft":"left to pray",
            "labelUntil":"until {name}","unitH":"h","unitM":"m","future":1,
            "entries":[{"p":"fajr","name":"Subuh","t":1000,"time":"5:41 AM"}]}"""
        val s = WatchSnapshot.parse(json)
        assertNotNull(s)
        assertEquals("gold", s!!.style)
        assertEquals(1, s.entries.size)
        assertNull(WatchSnapshot.parse("not json"))
        assertNull(WatchSnapshot.parse(null))
    }
}
