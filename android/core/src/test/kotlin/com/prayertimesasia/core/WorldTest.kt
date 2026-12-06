package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.ZoneId

/** The worldwide country table (data/countries.json): authority first, standard method only as a fallback. */
class WorldTest {
    @Test fun everyCountryHasAKnownMethod() {
        assertTrue(AsiaRegions.profiles.size > 140)
        for (p in AsiaRegions.profiles) assertNotNull(p.code, CalculationMethod.withId(p.methodId))
    }

    @Test fun followsTheAuthority() {
        assertEquals(TimesSource.AUTHORITY, AsiaRegions.profile("SA")?.source)
        assertEquals(AsrSchool.STANDARD, AsiaRegions.profile("TR")?.asr) // Diyanet's Ikindi is one shadow length
        assertEquals("moonsighting", AsiaRegions.profile("GB")?.method?.id)
        assertEquals("icbih", AsiaRegions.profile("BA")?.method?.id)
        assertEquals("kmsh", AsiaRegions.profile("AL")?.method?.id)
        assertEquals("qmdb", AsiaRegions.profile("KZ")?.method?.id)
        assertEquals("muftiyatkg", AsiaRegions.profile("KG")?.method?.id)
        assertEquals("mwl", AsiaRegions.profile("ZA")?.method?.id)
        assertEquals(TimesSource.AUTHORITY, AsiaRegions.profile("ZA")?.source)
        assertEquals(AsrSchool.STANDARD, AsiaRegions.profile("BA")?.asr)
        assertEquals("FR", AsiaRegions.countryCode("Europe/Paris"))
    }

    /** grandemosqueedeparis.fr, "Heures des Prières de Paris et ses Banlieues", December 2026. Never earlier, sunrise never later. */
    @Test fun matchesTheGrandeMosqueeDeParisTable() {
        val table = listOf(
            1 to "06:44 08:22 12:45 14:37 16:59 18:26",
            2 to "06:45 08:24 12:45 14:37 16:59 18:26",
            3 to "06:46 08:25 12:45 14:37 16:58 18:25",
            4 to "06:47 08:26 12:46 14:36 16:58 18:25",
            5 to "06:48 08:27 12:46 14:36 16:58 18:25",
            6 to "06:49 08:28 12:47 14:36 16:57 18:24",
            7 to "06:50 08:30 12:47 14:36 16:57 18:24",
            8 to "06:51 08:31 12:47 14:36 16:57 18:24",
            9 to "06:52 08:32 12:48 14:36 16:57 18:24",
            10 to "06:53 08:33 12:48 14:36 16:57 18:24",
            11 to "06:54 08:34 12:49 14:36 16:57 18:24",
            12 to "06:55 08:35 12:49 14:36 16:57 18:24",
            13 to "06:56 08:36 12:50 14:36 16:57 18:24",
            14 to "06:57 08:36 12:50 14:37 16:57 18:24",
            15 to "06:57 08:37 12:51 14:37 16:57 18:24",
            16 to "06:58 08:38 12:51 14:37 16:57 18:24",
            17 to "06:59 08:39 12:52 14:38 16:58 18:25",
            18 to "06:59 08:39 12:52 14:38 16:58 18:25",
            19 to "07:00 08:40 12:53 14:38 16:58 18:25",
            20 to "07:00 08:41 12:53 14:39 16:59 18:26",
            21 to "07:01 08:41 12:54 14:39 16:59 18:26",
            22 to "07:01 08:42 12:54 14:40 17:00 18:27",
            23 to "07:02 08:42 12:55 14:40 17:00 18:27",
            24 to "07:02 08:43 12:55 14:41 17:01 18:28",
            25 to "07:03 08:43 12:56 14:42 17:01 18:28",
            26 to "07:03 08:43 12:56 14:42 17:02 18:29",
            27 to "07:04 08:43 12:57 14:43 17:03 18:30",
            28 to "07:04 08:44 12:57 14:44 17:04 18:31",
            29 to "07:04 08:44 12:58 14:45 17:05 18:32",
            30 to "07:04 08:44 12:58 14:46 17:05 18:32",
            31 to "07:04 08:44 12:59 14:46 17:06 18:33",
        )
        val paris = ZoneId.of("Europe/Paris")
        val method = AsiaRegions.profile("FR")!!.method
        assertEquals("gmp", method.id)
        for ((d, row) in table) {
            val day = PrayerEngine.compute(2026, 12, d, Coordinates(48.8566, 2.3522), method, AsrSchool.STANDARD)
            for ((prayer, hm) in Prayer.all.zip(row.split(" "))) {
                val z = day.time(prayer).atZone(paris)
                val (h, m) = hm.split(":").map { it.toInt() }
                val diff = z.hour * 60 + z.minute - (h * 60 + m)
                val label = "$d $prayer: $diff min off"
                if (prayer == Prayer.SUNRISE) assertTrue(label, diff in -1..0) else assertTrue(label, diff in 0..1)
            }
        }
    }

    /** fianz.com/prayer-times, 2026 timetables. Fajr and Isha use the angles of the nearest FIANZ city. */
    @Test fun matchesFianzTimetables() {
        val profile = AsiaRegions.profile("NZ")!!
        assertEquals("fianz", profile.method.id)
        val nz = ZoneId.of("Pacific/Auckland")
        val rows = listOf(
            Triple(Coordinates(-36.8485, 174.7633), Triple(2026, 3, 15), "05:51 21:08"),
            Triple(Coordinates(-36.8485, 174.7633), Triple(2026, 6, 15), "05:59 18:44"),
            Triple(Coordinates(-36.8485, 174.7633), Triple(2026, 12, 15), "04:04 22:28"),
            Triple(Coordinates(-41.2865, 174.7762), Triple(2026, 3, 15), "05:55 20:59"),
            Triple(Coordinates(-41.2865, 174.7762), Triple(2026, 6, 15), "06:16 18:21"),
            Triple(Coordinates(-41.2865, 174.7762), Triple(2026, 12, 15), "03:52 22:31"),
        )
        for ((at, date, row) in rows) {
            val day = PrayerEngine.compute(date.first, date.second, date.third, at, profile.method, AsrSchool.STANDARD)
            for ((prayer, hm) in listOf(Prayer.FAJR, Prayer.ISHA).zip(row.split(" "))) {
                val z = day.time(prayer).atZone(nz)
                val (h, m) = hm.split(":").map { it.toInt() }
                val diff = z.hour * 60 + z.minute - (h * 60 + m)
                assertTrue("$at $date $prayer: $diff min off", diff in -1..1)
            }
        }
    }

    @Test fun fianzTimetableForTheNearestCity() {
        val method = AsiaRegions.profile("NZ")!!.method
        fun nz(lat: Double, lng: Double) = Place(name = "x", countryCode = "NZ", timeZoneId = "Pacific/Auckland", coordinates = Coordinates(lat, lng))
        assertEquals(OfficialSource.Fianz("Auckland"), Official.source(nz(-36.85, 174.76), method, null))
        assertEquals(OfficialSource.Fianz("Palmerston North"), Official.source(nz(-40.36, 175.61), method, null))
        assertEquals(null, Official.source(nz(-36.85, 174.76), CalculationMethod.MWL, null))
        assertTrue(Official.fianzFeed("Palmerston North").endsWith("/feeds/nz-palmerston-north.json"))
    }

    @Test fun sourceLinesHaveNoColonsOrDashes() {
        for (p in AsiaRegions.profiles) for (pinned in listOf(false, true)) for (short in listOf(false, true)) {
            val text = p.sourceSummary(p.method, pinned, short)
            assertFalse(p.code, text.contains(":") || text.contains(" - ") || text.contains("—"))
        }
    }

    @Test fun countrySummerNightRule() {
        val norway = AsiaRegions.profile("NO")!!
        assertEquals(HighLatitudeRule.ANGLE, norway.here(CalculationMethod.EGYPTIAN).highLatitude)
        assertEquals(HighLatitudeRule.MOONSIGHTING, norway.here(CalculationMethod.MOONSIGHTING).highLatitude)
        assertEquals(HighLatitudeRule.FALLBACK, AsiaRegions.profile("MY")!!.method.highLatitude)
    }

    @Test fun findsWorldCitiesOffline() {
        val london = Cities.search("London").first()
        assertEquals("GB", london.country)
        assertEquals("Europe/London", london.zone)
        assertEquals("America/Toronto", Cities.search("Toronto").first().zone)
    }

    @Test fun londonUnifiedInLondonOnly() {
        fun gb(lat: Double, lng: Double) = Place(name = "x", countryCode = "GB", timeZoneId = "Europe/London", coordinates = Coordinates(lat, lng))
        assertEquals(OfficialSource.London, Official.source(gb(51.515, -0.072), CalculationMethod.MOONSIGHTING, null))
        assertEquals(null, Official.source(gb(52.4862, -1.8904), CalculationMethod.MOONSIGHTING, null)) // Birmingham
        assertEquals(null, Official.source(gb(51.515, -0.072), CalculationMethod.MWL, null))
        val table = Official.parseLondon(
            """{"times":{"2026-11-11":{"fajr":"05:43","sunrise":"07:13","dhuhr":"11:53","asr":"13:57","maghrib":"16:17","isha":"17:51"},"2026-11-12":{"fajr":"05:45"}}}""")
        assertEquals(setOf("2026-11-11"), table.keys)
        assertEquals("16:17", table["2026-11-11"]?.get("maghrib"))
    }

    @Test fun bruneiMinistryTimetableByZone() {
        fun bn(lat: Double, lng: Double) = Place(name = "x", countryCode = "BN", timeZoneId = "Asia/Brunei", coordinates = Coordinates(lat, lng))
        val sea = CalculationMethod.withId("sea")!!
        assertEquals(OfficialSource.Brunei("BRN01"), Official.source(bn(4.9031, 114.9398), sea, null)) // Bandar Seri Begawan
        assertEquals(OfficialSource.Brunei("BRN02"), Official.source(bn(4.8028, 114.6497), sea, null)) // Tutong
        assertEquals(OfficialSource.Brunei("BRN03"), Official.source(bn(4.5836, 114.2312), sea, null)) // Kuala Belait
        assertEquals(null, Official.source(bn(4.9031, 114.9398), CalculationMethod.MWL, null))
        assertEquals("https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/bn-brn03.json", Official.bruneiFeed("BRN03"))
    }
}
