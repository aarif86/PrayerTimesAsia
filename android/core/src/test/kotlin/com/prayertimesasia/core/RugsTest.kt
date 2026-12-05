package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant

class RugsTest {
    @Test fun singaporeStartsWithHeritage() = assertEquals("sg/heritage", Rugs.order("SG").first().id)
    @Test fun malaysiaStartsWithModernMalaysia() = assertEquals("my/modern-malaysia", Rugs.order("MY").first().id)
    @Test fun ramadanRugsStayOutOfTheEverydayOrder() = assertEquals(0, Rugs.order("SG").count { it.ramadan })
    @Test fun orderFollowsCountryThenTheRest() {
        assertEquals(listOf("MY", "SG", "ID", "BN"), Rugs.order("MY").map { it.country }.distinct())
        assertEquals(listOf("SG", "MY", "ID", "BN"), Rugs.order(null).map { it.country }.distinct())
    }
    @Test fun restDayWeavesFive() {
        assertEquals(5, Rugs.dayThreads(0, true))
        assertEquals(3, Rugs.dayThreads(3, false))
        assertEquals(5, Rugs.dayThreads(9, false))
    }
    @Test fun progress() {
        val p = Rugs.progress(155)
        assertEquals(1, p.finished); assertEquals(5, p.woven)
    }
    @Test fun grantOnlyWhenEnded() {
        val base = Rugs.RamadanState("1448", 20, 20, "2027-03-09", true, false, "ramadan/rawdah-green", null)
        assertEquals("ramadan/rawdah-green", Rugs.grant(base))
        assertNull(Rugs.grant(base.copy(ended = false)))
        assertNull(Rugs.grant(base.copy(counted = 19)))
        assertNull(Rugs.grant(base.copy(earned = "ramadan/rawdah-green")))
        assertNull(Rugs.grant(base.copy(pick = null)))
    }
    @Test fun everyRugHasAPictureName() = Rugs.ALL.forEach { assertTrue(it.drawable.matches(Regex("rug_[a-z0-9_]+"))) }

    private val pasirRis = Place(name = "Pasir Ris", countryCode = "SG", countryName = "Singapore",
        timeZoneId = "Asia/Singapore", coordinates = Coordinates(1.3721, 103.9474))
    private val five = Prayer.obligatory.toSet()

    @Test fun threadsCountPrayersAndRestDays() {
        val prefs = Preferences(useGPS = false, manualPlace = pasirRis, trackerEnabled = true, rugArchived = 10,
            prayedLog = mapOf("2026-11-01" to five, "2026-11-02" to setOf(Prayer.FAJR, Prayer.DHUHR)), excusedDays = setOf("2026-11-03"))
        val r = Resolver(prefs)
        assertEquals(10 + 5 + 2 + 5, r.rugThreads(Instant.parse("2026-11-05T05:00:00Z")))
    }

    @Test fun pausedDaysWeaveFiveEach() {
        val prefs = Preferences(useGPS = false, manualPlace = pasirRis, trackerEnabled = true, trackerPausedSince = "2026-11-03")
        assertEquals(15, Resolver(prefs).rugThreads(Instant.parse("2026-11-05T05:00:00Z")))
    }

    @Test fun ramadanRugCountsDaysAndUnlocksOnTheLastDay() {
        val days = (10..19).associate { "2027-02-$it" to five }
        val prefs = Preferences(useGPS = false, manualPlace = pasirRis, trackerEnabled = true, prayedLog = days,
            ramadanPicks = mapOf("1448" to "ramadan/rawdah-green"))
        val mid = Resolver(prefs).ramadanRug(Instant.parse("2027-02-20T03:00:00Z"))!!
        assertEquals("1448", mid.year)
        assertEquals(10, mid.counted)
        assertEquals(false, mid.ended)
        assertEquals(true, mid.canPick)
        assertEquals("ramadan/rawdah-green", mid.pick)
        assertTrue(mid.lastDay in "2027-03-07".."2027-03-10")
        val last = Resolver(prefs).ramadanRug(Instant.parse("${mid.lastDay}T03:00:00Z"))!!
        assertEquals(true, last.ended)
        assertEquals(false, last.canPick)
        assertEquals(false, last.canPick) // the very last day is locked too
        assertNull(Rugs.grant(last)) // 10 days is under the 20 needed
    }

    @Test fun noRamadanRugOutsideTheSeason() = assertNull(Resolver(Preferences(useGPS = false, manualPlace = pasirRis)).ramadanRug(Instant.parse("2026-11-05T05:00:00Z")))

    @Test fun madeUpPrayersAreStillTicked() {
        val prefs = Preferences(useGPS = false, manualPlace = pasirRis, trackerEnabled = true,
            prayedLog = mapOf("2026-11-01" to five), madeUpLog = mapOf("2026-11-01" to setOf(Prayer.ISHA)))
        val r = Resolver(prefs)
        assertEquals(5, r.trackerDay("2026-11-01", "2026-11-05").first)
        assertEquals(true, r.isMadeUp(Prayer.ISHA, Instant.parse("2026-11-01T05:00:00Z")))
        assertEquals(false, r.isMadeUp(Prayer.FAJR, Instant.parse("2026-11-01T05:00:00Z")))
    }
}

class SunnahTest {
    @Test fun isOnlyTheTenStressedRakaat() {
        assertEquals(listOf("fajr-before", "dhuhr-before", "dhuhr-after", "maghrib-after", "isha-after"), Sunnah.ALL.map { it.key })
        assertEquals(10, Sunnah.ALL.sumOf { it.rakaat })
        assertTrue(Sunnah.forPrayer(Prayer.ASR).isEmpty())
        assertEquals(listOf(true, false), Sunnah.forPrayer(Prayer.DHUHR).map { it.before })
    }
    @Test fun halfAThreadEachDoubledInRamadan() {
        assertEquals(0.0, Sunnah.dayThreads(0, false), 0.0)
        assertEquals(2.5, Sunnah.dayThreads(5, false), 0.0)
        assertEquals(5.0, Sunnah.dayThreads(5, true), 0.0)
        assertEquals(2.5, Sunnah.dayThreads(9, false), 0.0)
        assertEquals(0.0, Sunnah.dayThreads(-1, true), 0.0)
    }
    @Test fun usesCheckedSources() {
        assertEquals("Sahih Muslim 725a", Sunnah.hadithFor(Prayer.FAJR).ref)
        for (p in listOf(Prayer.DHUHR, Prayer.MAGHRIB, Prayer.ISHA)) assertTrue(Sunnah.hadithFor(p).ref.startsWith("Sahih al-Bukhari 1180"))
    }

    private val pasirRis = Place(name = "Pasir Ris", countryCode = "SG", countryName = "Singapore",
        timeZoneId = "Asia/Singapore", coordinates = Coordinates(1.3721, 103.9474))

    @Test fun sunnahWeavesButNeverTouchesStreakOrTheFive() {
        val five = Prayer.obligatory.toSet()
        val prefs = Preferences(useGPS = false, manualPlace = pasirRis, trackerEnabled = true,
            prayedLog = mapOf("2026-11-05" to five),
            sunnahLog = mapOf("2026-11-05" to setOf("fajr-before", "dhuhr-before", "dhuhr-after", "maghrib-after")))
        val r = Resolver(prefs)
        val now = Instant.parse("2026-11-05T05:00:00Z")
        // 5 prayers + 4 x half a thread = 7 whole threads. A missed sunnah (isha-after) is simply absent.
        assertEquals(7, r.rugThreads(now))
        assertEquals(1, r.streak(now))
        assertEquals(5, r.trackerDay("2026-11-05", "2026-11-05").first)
    }

    // Fair calendar and choosing the next rug

    @Test fun dayStates() {
        val start = "2026-11-28"; val today = "2026-12-05"
        assertEquals(Rugs.DayState.FUTURE, Rugs.dayState("2026-12-06", today, start))
        listOf("2026-12-05", "2026-12-04", "2026-12-03").forEach { assertEquals(Rugs.DayState.OPEN, Rugs.dayState(it, today, start)) }
        assertEquals(Rugs.DayState.CLOSED, Rugs.dayState("2026-12-02", today, start))
        assertEquals(Rugs.DayState.CLOSED, Rugs.dayState("2026-11-28", today, start))
        assertEquals(Rugs.DayState.BEFORE_START, Rugs.dayState("2026-11-27", today, start))
        assertEquals(Rugs.DayState.BEFORE_START, Rugs.dayState("2026-12-04", today, today))
        assertEquals(Rugs.DayState.OPEN, Rugs.dayState("2026-11-29", "2026-12-01", "2026-11-01"))
        assertEquals(Rugs.DayState.CLOSED, Rugs.dayState("2026-11-28", "2026-12-01", "2026-11-01"))
    }

    @Test fun oneWrongClockCannotLockRealDays() {
        assertEquals("2026-12-05", Rugs.effectiveToday("2026-12-04", "2026-12-05"))
        assertEquals("2026-12-05", Rugs.effectiveToday("2026-12-05", "2027-01-05"))
        assertEquals("2027-01-05", Rugs.nextLastSeen("2027-01-05", "2026-12-05"))
    }

    @Test fun startAndCap() {
        assertEquals("2026-11-20", Rugs.startDay(listOf("2026-11-25", "2026-11-20"), "2026-12-05"))
        assertEquals("2026-12-05", Rugs.startDay(emptyList(), "2026-12-05"))
        assertEquals(5.0, Rugs.cappedThreads(7.5, "2026-12-05", "2026-12-05"), 0.0)
        assertEquals(7.5, Rugs.cappedThreads(7.5, "2026-12-01", "2026-12-05"), 0.0)
        assertEquals(7.5, Rugs.cappedThreads(7.5, "2026-12-06", null), 0.0)
    }

    @Test fun choosingFreezesWhatWasWoven() {
        val order = Rugs.order("SG")
        val chosen = Rugs.choosing("bn/abode-of-peace", 1, order, emptyList())
        assertEquals(listOf("sg/heritage", "bn/abode-of-peace"), chosen)
        assertEquals("bn/abode-of-peace", Rugs.atChosen(1, order, chosen)?.id)
        assertEquals("sg/marina-bay", Rugs.atChosen(2, order, chosen)?.id)
        assertEquals(order[3 % order.size].id, Rugs.atChosen(3, order, emptyList())?.id)
    }

    @Test fun everyCountryOpensAfterAHomeRug() {
        val order = Rugs.order("SG")
        val brunei = Rugs.byId("bn/abode-of-peace")!!
        val heritage = Rugs.byId("sg/heritage")!!
        assertEquals(false, Rugs.isOpen(brunei, "SG", emptyList(), order))
        assertEquals(true, Rugs.isOpen(brunei, "SG", listOf(heritage), order))
        assertEquals(true, Rugs.isOpen(brunei, "JP", emptyList(), order))
    }

    @Test fun surpriseSkipsFinishedAndCurrent() {
        val open = Rugs.order("SG").take(3)
        assertEquals(open[2].id, Rugs.surprise(open, listOf(open[0]), open[1]) { 0 }?.id)
        assertNull(Rugs.surprise(open.take(2), listOf(open[0]), open[1]) { 0 })
    }
}
