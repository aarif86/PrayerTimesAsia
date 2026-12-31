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
        zone = "UTC",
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
        assertEquals(false, l.isNext)
        assertEquals("19m", l.count)
        assertEquals("19m left", l.line)
        assertEquals("left", l.word)
    }

    @Test fun betweenSyurukAndZohorTheNextPrayerLeadsNeverSunrise() {
        val l = Lead.of(snap, at(12, 9))!!
        assertEquals("Zohor", l.name)
        assertEquals("dhuhr", l.prayer)
        assertTrue(l.isNext)
        assertEquals("57m to go", l.line)
    }

    @Test fun afterIsyakCountsToTomorrowsSubuh() {
        val l = Lead.of(snap, at(22, 0))!!
        assertEquals("Isyak", l.name)
        assertEquals("7h 42m", l.count)
    }

    /** An older phone app sends no yesterday: Isyak is still open between midnight and Subuh. */
    @Test fun beforeSubuhIsyakIsStillOpen() {
        val l = Lead.of(snap, at(1, 30))!!
        assertEquals("Isyak", l.name)
        assertEquals("4h 11m left", l.line)
        assertEquals(6, Lead.today(snap, at(1, 30)).size)
        assertEquals(0L, Lead.today(snap, at(1, 30)).first().t / 86400)
    }

    @Test fun wordsThatComeBeforeTheTimeStayInFront() {
        val l = Lead.of(snap.copy(labelTimeToGo = "dalam {time}"), at(12, 9))!!
        assertEquals("dalam 57m", l.line)
        assertEquals("dalam", l.word)
    }

    @Test fun ramadanCountsToBerbukaByDayAndImsakAtNight() {
        fun fast(day: Int) = WatchSnapshot.Fast(day * 86400L + 5 * 3600 + 31 * 60, day * 86400L + 19 * 3600 + 12 * 60)
        val r = snap.copy(fasts = listOf(fast(0), fast(1)), wordImsak = "Imsak", wordBerbuka = "Berbuka")
        val day = Lead.of(r, at(16, 37))!!
        assertEquals("Berbuka", day.name)
        assertEquals("maghrib", day.prayer)
        assertEquals("2h 35m to go", day.line)
        val night = Lead.of(r, at(22, 0))!!
        assertEquals("Imsak", night.name)
        assertEquals("7h 31m to go", night.line)
        val beforeDawn = Lead.of(r, at(4, 18))!!
        assertEquals("1h 13m", beforeDawn.count)
        // Between Imsak and Subuh the fast has begun.
        assertEquals("Berbuka", Lead.of(r, at(5, 35))!!.name)
        // The last fast is over: back to the prayers.
        assertEquals("Maghrib", Lead.of(snap.copy(fasts = listOf(fast(0))), at(19, 30))!!.name)
        // The day before Ramadan: the prayers as always, and Imsak only once Isyak has begun.
        val eve = r.copy(fasts = listOf(fast(1)))
        assertEquals("3h 41m", Lead.of(eve, at(2, 0))!!.count)
        assertEquals("Zohor", Lead.of(eve, at(14, 0))!!.name)
        assertEquals("Maghrib", Lead.of(eve, at(19, 30))!!.name)
        assertEquals("Imsak", Lead.of(eve, at(21, 0))!!.name)
        // Ramadan is days away: nothing changes yet.
        assertEquals("Asar", Lead.of(snap.copy(fasts = listOf(fast(3))), at(17, 0))!!.name)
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
