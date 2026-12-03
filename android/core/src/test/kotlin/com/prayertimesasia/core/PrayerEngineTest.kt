package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * The expected times shared with the iPhone and web tests
 * (testdata/expected-times.json). Official days: the offline calculation must
 * never be earlier than the official time (prayers 0-2 minutes later, sunrise
 * 0-1 minute earlier). Exact days: what the apps show, to the minute.
 */
class PrayerEngineTest {
    private val singapore = Coordinates(1.3521, 103.8198)
    private val sgt = ZoneId.of("Asia/Singapore")

    private fun minutesOfDay(i: java.time.Instant, zone: ZoneId): Int {
        val z = i.atZone(zone)
        return z.hour * 60 + z.minute
    }

    private fun compute(d: ExpectedTimes.Day) =
        PrayerEngine.compute(d.date.year, d.date.monthValue, d.date.dayOfMonth, d.coordinates, d.method, AsrSchool.STANDARD)

    @Test fun calculationIsNeverEarlierThanOfficialTimetables() {
        val days = ExpectedTimes.official
        assertTrue("no official days in testdata", days.isNotEmpty())
        for (c in days) {
            val day = compute(c)
            for ((prayer, official) in Prayer.all.zip(c.times)) {
                val got = minutesOfDay(day.time(prayer), c.zone)
                val (h, m) = official.split(":").map { it.toInt() }
                val diff = got - (h * 60 + m)
                val label = "${c.method.shortName} ${c.date} $prayer: $diff min off"
                if (prayer == Prayer.SUNRISE) assertTrue(label, diff in -1..0) else assertTrue(label, diff in 0..2)
            }
        }
    }

    @Test fun matchesTheOtherAppsToTheMinute() {
        val days = ExpectedTimes.exact
        assertTrue("no exact days in testdata", days.isNotEmpty())
        for (c in days) {
            val got = compute(c).ordered.map { TimeFormat.formatted(it.second, c.zone, true) }
            assertEquals("${c.method.id} ${c.date} (${c.source})", c.times, got.take(c.times.size))
        }
    }

    /** Every day of 2026 against tools/reference_engine.py, as the web tests do. */
    @Test fun wholeYearMatchesTheReferenceEngine() {
        for (place in ExpectedTimes.wholeYear) {
            var exact = 0
            var total = 0
            for ((date, minutes) in place.days) {
                val day = PrayerEngine.compute(date.year, date.monthValue, date.dayOfMonth, place.coordinates, place.method, AsrSchool.STANDARD)
                val midnight = date.atStartOfDay(java.time.ZoneOffset.ofHours(place.tzHours)).toInstant()
                for ((prayer, expected) in Prayer.all.zip(minutes)) {
                    val local = Math.round(java.time.Duration.between(midnight, day.time(prayer)).seconds / 60.0).toInt()
                    val diff = local - expected
                    assertTrue("${place.name} $date $prayer: $diff min off", kotlin.math.abs(diff) <= 1)
                    if (diff == 0) exact++
                    total++
                }
            }
            // Only float noise at an exact minute boundary may differ.
            assertTrue("${place.name}: only $exact of $total exact", exact.toDouble() / total > 0.995)
        }
    }

    @Test fun timesAreChronological() {
        val tokyo = Coordinates(35.6762, 139.6503)
        for (method in CalculationMethod.all) {
            val day = PrayerEngine.compute(2026, 6, 21, tokyo, method, AsrSchool.HANAFI)
            val times = day.ordered.map { it.second }
            assertEquals("${method.id} out of order", times.sorted(), times)
        }
    }

    @Test fun hanafiAsrIsLater() {
        val standard = PrayerEngine.compute(2026, 3, 1, singapore, CalculationMethod.MUIS, AsrSchool.STANDARD)
        val hanafi = PrayerEngine.compute(2026, 3, 1, singapore, CalculationMethod.MUIS, AsrSchool.HANAFI)
        assertTrue(hanafi.time(Prayer.ASR) > standard.time(Prayer.ASR).plusSeconds(30 * 60))
    }

    @Test fun ummAlQuraRamadanIshaInterval() {
        val makkah = Coordinates(21.4225, 39.8262)
        val normal = PrayerEngine.compute(2026, 5, 1, makkah, CalculationMethod.UMM_AL_QURA, AsrSchool.STANDARD)
        val ramadan = PrayerEngine.compute(2026, 5, 1, makkah, CalculationMethod.UMM_AL_QURA, AsrSchool.STANDARD, isRamadan = true)
        assertEquals(90.0 * 60, normal.time(Prayer.ISHA).secondsSince(normal.time(Prayer.MAGHRIB)), 60.0)
        assertEquals(120.0 * 60, ramadan.time(Prayer.ISHA).secondsSince(ramadan.time(Prayer.MAGHRIB)), 60.0)
    }

    @Test fun qiblaFromPasirRis() {
        // prayertime.sg shows 293° for Pasir Ris.
        val pasirRis = Coordinates(1.3721, 103.9474)
        assertEquals(293.0, Geo.qiblaBearing(pasirRis), 0.5)
        assertEquals(7282.0, Geo.distanceKm(pasirRis, Geo.kaaba), 15.0)
        assertEquals("WNW", Geo.compassPoint(Geo.qiblaBearing(pasirRis)))
    }

    @Test fun everyAsianProfileHasAKnownMethod() {
        for (profile in AsiaRegions.profiles) {
            assertTrue(profile.code, CalculationMethod.withId(profile.methodId) != null)
        }
        assertEquals("sea", AsiaRegions.profile("vn")?.method?.id)
        assertEquals("jakim", AsiaRegions.profile("MY")?.method?.id)
        assertEquals("VN", AsiaRegions.countryCode("Asia/Ho_Chi_Minh"))
        assertEquals("🇸🇬", AsiaRegions.profile("SG")?.flag)
    }

    @Test fun musafirStatus() {
        val rules = Musafir.Rules(AsrSchool.STANDARD, 81.0)
        val hanoi = Coordinates(21.0278, 105.8342)
        assertEquals(Musafir.Status.Home, Musafir.status(singapore, singapore, 0, rules))
        assertTrue(Musafir.status(singapore, hanoi, 1, rules)!!.isTraveller)
        assertTrue("a 5-day stay should end the concession under Shafi'i rules",
            Musafir.status(singapore, hanoi, 5, rules) is Musafir.Status.Settled)
        assertNull(Musafir.status(null, hanoi, 0, rules))
    }

    @Test fun musafirDistanceChoiceChangesTheAnswer() {
        val about85km = Coordinates(singapore.latitude + 0.7645, singapore.longitude)
        val r81 = Musafir.Rules(AsrSchool.STANDARD, 81.0)
        val r89 = Musafir.Rules(AsrSchool.STANDARD, 89.0)
        val at81 = Musafir.status(singapore, about85km, 0, r81)!!
        val at89 = Musafir.status(singapore, about85km, 0, r89)!!
        assertTrue(at81.isTraveller)
        assertTrue(at89 is Musafir.Status.Nearby)
        assertTrue(Musafir.distanceCheck(at81, r81)!!.second.contains("more than 81 km"))
        assertTrue(Musafir.distanceCheck(at89, r89)!!.second.contains("less than 89 km"))
    }

    @Test fun musafirPlanKeepsMaghribAtThree() {
        val plan = Musafir.plan(Musafir.Rules(AsrSchool.STANDARD, 81.0), NamingStyle.MALAY)
        assertEquals(listOf("2 rakaat", "2 rakaat", "2 rakaat", "3 rakaat", "2 rakaat"), plan.map { it.rakaat })
        val maghrib = plan.first { it.prayer == Prayer.MAGHRIB }
        assertEquals("No change", maghrib.change)
        assertEquals("Can join with Isyak", maghrib.join)
        assertEquals("Never joined", plan.first { it.prayer == Prayer.FAJR }.join)
    }

    @Test fun hijriMonthNames() {
        // prayertime.sg: 21 Oct 2026 = 10 Jamadilawal 1448.
        val date = ZonedDateTime.of(2026, 10, 21, 12, 0, 0, 0, sgt).toInstant()
        assertEquals("10 Jamadilawal 1448", Hijri.format(date, sgt, NamingStyle.MALAY))
        assertEquals("10 Jumada al-Ula 1448", Hijri.format(date, sgt, NamingStyle.INTERNATIONAL))
        // The ±day adjustment for sighting-based calendars.
        assertEquals("11 Jamadilawal 1448", Hijri.format(date, sgt, NamingStyle.MALAY, adjustment = 1))
    }

    @Test fun hijriAgreesWithJavaUmmAlQuraForAWholeCentury() {
        var d = LocalDate.of(1950, 1, 1)
        while (d.year < 2075) {
            val ours = Hijri.fromLocalDate(d)
            val jh = java.time.chrono.HijrahDate.from(d)
            assertEquals("$d", jh.get(java.time.temporal.ChronoField.YEAR), ours.year)
            assertEquals("$d", jh.get(java.time.temporal.ChronoField.MONTH_OF_YEAR), ours.month)
            assertEquals("$d", jh.get(java.time.temporal.ChronoField.DAY_OF_MONTH), ours.day)
            assertEquals(d, Hijri.toLocalDate(ours.year, ours.month, ours.day))
            d = d.plusDays(1)
        }
    }

    @Test fun sunAltitudeAtKeyMoments() {
        val day = PrayerEngine.compute(2026, 10, 21, singapore, CalculationMethod.MUIS, AsrSchool.STANDARD)
        // Sunrise is when the sun's upper limb clears the horizon (about -0.83°).
        assertEquals(-0.83, Astro.sunAltitude(day.time(Prayer.SUNRISE).minusSeconds(60), singapore), 0.6)
        assertTrue(Astro.sunAltitude(day.time(Prayer.DHUHR), singapore) > 70)
        // Subuh begins with the sun 20° below the horizon (MUIS).
        assertEquals(-20.0, Astro.sunAltitude(day.time(Prayer.FAJR), singapore), 0.5)
    }

    @Test fun wakeUpTimings() {
        val day = PrayerEngine.compute(2026, 10, 21, singapore, CalculationMethod.MUIS, AsrSchool.STANDARD)
        assertEquals(day.time(Prayer.FAJR), WakeUpTiming.AT_FAJR.date(day))
        assertEquals(day.time(Prayer.SUNRISE).minusSeconds(1800), WakeUpTiming.SUNRISE_MINUS_30.date(day))
        assertEquals("15 min before Syuruk", WakeUpTiming.SUNRISE_MINUS_15.label(NamingStyle.MALAY))
        assertEquals(day.time(Prayer.FAJR).minusSeconds(1800), WakeUpTiming.FAJR_MINUS_30.date(day))
        assertEquals("30 min before Subuh for tahajjud", WakeUpTiming.FAJR_MINUS_30.label(NamingStyle.MALAY))
        assertEquals(day.time(Prayer.FAJR).plusSeconds(300), WakeUpTiming.FAJR_PLUS_5.date(day))
        assertEquals("5 min after Subuh begins", WakeUpTiming.FAJR_PLUS_5.label(NamingStyle.MALAY))
        assertEquals("1 hour before Syuruk", WakeUpTiming.SUNRISE_MINUS_60.label(NamingStyle.MALAY))
        assertEquals(day.time(Prayer.SUNRISE).minusSeconds(2700), WakeUpTiming.SUNRISE_MINUS_45.date(day))
        assertTrue(WakeUpTiming.SUNRISE_MINUS_60.date(day) >= day.time(Prayer.FAJR))
        assertEquals(day.time(Prayer.FAJR).minusSeconds(5400), SahurTiming.FAJR_MINUS_90.date(day))
        assertEquals("2 hours before Subuh", SahurTiming.FAJR_MINUS_120.label(NamingStyle.MALAY))
    }

    @Test fun prayerAlarmTimings() {
        val day = PrayerEngine.compute(2026, 10, 21, singapore, CalculationMethod.MUIS, AsrSchool.STANDARD)
        val asr = day.time(Prayer.ASR)
        val maghrib = day.time(Prayer.MAGHRIB)
        assertEquals(asr, PrayerAlarmTiming.AT_START.date(asr, maghrib))
        assertEquals(asr.plusSeconds(600), PrayerAlarmTiming.PLUS_10.date(asr, maghrib))
        assertEquals(maghrib.minusSeconds(1800), PrayerAlarmTiming.END_MINUS_30.date(asr, maghrib))
        // A very short window never rings before the prayer begins.
        assertEquals(maghrib, PrayerAlarmTiming.END_MINUS_30.date(maghrib, maghrib.plusSeconds(1200)))
        assertEquals(day.time(Prayer.ASR), PrayerAlarmTiming.end(Prayer.DHUHR, day))
        assertEquals("5 min after", PrayerAlarmTiming.PLUS_5.label)
        assertEquals("30 min before it ends", PrayerAlarmTiming.END_MINUS_30.label)
        // Isyak is open until Subuh, so it has no "before it ends".
        assertTrue(PrayerAlarmTiming.END_MINUS_30 !in PrayerAlarmTiming.choices(Prayer.ISHA))
        assertTrue(PrayerAlarmTiming.END_MINUS_30 in PrayerAlarmTiming.choices(Prayer.ASR))
        val p = Preferences().withAlarm(Prayer.ASR, PrayerAlarmTiming.AT_START).withAlarm(Prayer.ISHA, PrayerAlarmTiming.END_MINUS_30)
        assertTrue(p.anyAlarm)
        assertTrue(p.alarmAtStart(Prayer.ASR))
        assertEquals(null, p.ishaAlarm)
        assertTrue(!Preferences().anyAlarm)
        // Saved and read back; an unknown value falls back.
        val back = Preferences.decode(p.copy(alarmSound = AlarmSound.BELLS).encode())
        assertEquals(PrayerAlarmTiming.AT_START, back.asrAlarm)
        assertEquals(AlarmSound.BELLS, back.alarmSound)
        assertEquals(AlarmSound.CLASSIC, Preferences.decode("""{"alarmSound":"trumpet"}""").alarmSound)
        assertEquals(null, Preferences.decode("""{"ishaAlarm":"endMinus30"}""").ishaAlarm)
    }

    @Test fun sahurDays() {
        val zone = java.time.ZoneId.of("Asia/Singapore")
        fun day(d: java.time.LocalDate) = PrayerEngine.compute(d.year, d.monthValue, d.dayOfMonth, singapore, CalculationMethod.MUIS, AsrSchool.STANDARD)
        val monday = day(java.time.LocalDate.of(2026, 11, 9))
        val tuesday = day(java.time.LocalDate.of(2026, 11, 10))
        val thursday = day(java.time.LocalDate.of(2026, 11, 12))
        val monThu = setOf(SahurDay.MON_THU)
        assertTrue(SahurDay.rings(monday, monThu, zone, 0))
        assertTrue(SahurDay.rings(thursday, monThu, zone, 0))
        assertTrue(!SahurDay.rings(tuesday, monThu, zone, 0))
        assertTrue(SahurDay.rings(tuesday, setOf(SahurDay.EVERY_DAY), zone, 0))
        // Ramadan follows the Hijri date (and the user's adjustment).
        val ramadan10 = Hijri.toLocalDate(1448, 9, 10)!!
        val inRamadan = day(ramadan10)
        assertTrue(SahurDay.rings(inRamadan, setOf(SahurDay.RAMADAN), zone, 0))
        val shaban = day(Hijri.toLocalDate(1448, 8, 20)!!)
        assertTrue(!SahurDay.rings(shaban, setOf(SahurDay.RAMADAN), zone, 0))
        // White days: 13, 14, 15 of the month, but not 13 Zulhijjah (Tashreeq).
        assertTrue(SahurDay.rings(day(Hijri.toLocalDate(1448, 6, 14)!!), setOf(SahurDay.WHITE_DAYS), zone, 0))
        assertTrue(!SahurDay.rings(day(Hijri.toLocalDate(1448, 6, 16)!!), setOf(SahurDay.WHITE_DAYS), zone, 0))
        assertTrue(!SahurDay.rings(day(Hijri.toLocalDate(1448, 12, 13)!!), setOf(SahurDay.WHITE_DAYS), zone, 0))
        assertTrue(SahurDay.rings(day(Hijri.toLocalDate(1448, 12, 14)!!), setOf(SahurDay.WHITE_DAYS), zone, 0))
    }

    @Test fun oldPreferencesStillDecode() {
        // A blob saved before newer fields existed must keep its values.
        val prefs = Preferences.decode("""{"hasOnboarded":true,"use24Hour":true,"musafirThresholdKm":89,"someFutureField":1}""")
        assertTrue(prefs.hasOnboarded)
        assertTrue(prefs.use24Hour)
        assertEquals(89.0, prefs.musafirThresholdKm, 0.0)
        assertTrue(!prefs.trackerEnabled)
        assertNull(prefs.wakeUp)
        assertNull(prefs.sahurAlarm)
        assertEquals(SahurDay.DEFAULT, prefs.sahurDays)
        // Round trip.
        assertEquals(prefs, Preferences.decode(prefs.encode()))
        // Garbage gives defaults rather than a crash.
        assertEquals(Preferences(), Preferences.decode("not json"))
    }

    @Test fun formats() {
        assertEquals("9h 22m", TimeFormat.short(9 * 3600 + 21 * 60 + 5.0))
        assertEquals("22m", TimeFormat.short(21 * 60 + 1.0))
        assertEquals("0:45", TimeFormat.short(45.0))
        assertEquals("4:59", TimeFormat.short(299.0))
        assertEquals("6m", TimeFormat.short(301.0))
        assertEquals("1:05:09", TimeFormat.countdown(3909.0))
        val t = ZonedDateTime.of(2026, 10, 21, 17, 5, 0, 0, sgt).toInstant()
        assertEquals("5:05" to "PM", TimeFormat.parts(t, sgt, false))
        assertEquals("17:05" to null, TimeFormat.parts(t, sgt, true))
    }
}
