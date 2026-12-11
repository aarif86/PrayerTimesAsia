package com.prayertimesasia.core

import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Fun prayer reminders: one theme a day, the same on every platform, short and plain. */
class FunLinesTest {
    private val prayers = listOf(Prayer.FAJR, Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)
    private val names = mapOf(Prayer.FAJR to "Subuh", Prayer.DHUHR to "Zohor", Prayer.ASR to "Ashar", Prayer.MAGHRIB to "Maghrib", Prayer.ISHA to "Isyak")
    private fun civil(offset: Int): LocalDate = LocalDate.of(2026, 12, 1).plusDays(offset.toLong())
    private fun line(mode: FunMode, p: Prayer, fri: Boolean, ram: Boolean, hd: Int, y: Int, m: Int, d: Int, n: String, lang: RamadanContent.Lang = RamadanContent.Lang.EN) =
        FunLines.line(mode, lang, p, fri, ram, hd, y, m, d, n)

    @Test
    fun neverTheSameThemeTwoDaysInARow() {
        for (n in 0 until 5000) assertNotEquals(FunLines.surpriseTheme(n), FunLines.surpriseTheme(n + 1))
    }

    @Test
    fun noRepeatWithin40DaysInSurpriseMe() {
        for (p in prayers) {
            val last = HashMap<String, Int>()
            for (i in 0 until 400) {
                val c = civil(i)
                val text = line(FunMode.SURPRISE, p, false, false, 1, c.year, c.monthValue, c.dayOfMonth, "{p}")!!
                last[text]?.let { assertTrue(text, i - it >= 40) }
                last[text] = i
            }
        }
    }

    @Test
    fun plainAndOtherLanguagesGetNoFunLine() {
        assertNull(line(FunMode.PLAIN, Prayer.FAJR, false, false, 1, 2026, 12, 5, "Subuh"))
        assertNull(line(FunMode.SURPRISE, Prayer.FAJR, false, false, 1, 2026, 12, 5, "Subuh", RamadanContent.Lang.MS))
        assertNull(line(FunMode.SURPRISE, Prayer.ISHA, false, false, 1, 2026, 12, 5, "Isya", RamadanContent.Lang.ID))
        assertNull(line(FunMode.SURPRISE, Prayer.SUNRISE, false, false, 1, 2026, 12, 5, "Syuruk"))
    }

    @Test
    fun fridayRamadanAndFavouriteSets() {
        val fri = line(FunMode.SURPRISE, Prayer.DHUHR, true, false, 1, 2026, 12, 4, "{p}")!!
        assertTrue(FunLinesData.friday.contains(fri))
        val ram = line(FunMode.SURPRISE, Prayer.ASR, false, true, 3, 2027, 2, 10, "{p}")!!
        assertTrue(FunLinesData.ramadan.getValue("asr").contains(ram))
        for (mode in listOf(FunMode.RHYME, FunMode.BULLETIN, FunMode.SUN, FunMode.BARAKAH, FunMode.ARABIC)) {
            val text = line(mode, Prayer.DHUHR, true, false, 1, 2026, 12, 4, "{p}")!!
            assertTrue(FunLinesData.themes.getValue(mode.raw).getValue("dhuhr").contains(text))
        }
    }

    @Test
    fun everyRamadanDayHasItsOwnLine() {
        for (p in prayers) {
            val seen = HashSet<String>()
            for (h in 1..30) seen.add(line(FunMode.SURPRISE, p, false, true, h, 2027, 3, h, "{p}")!!)
            assertEquals(30, seen.size)
        }
    }

    @Test
    fun shortAndPlain() {
        for (i in 0 until 120) {
            val c = civil(i)
            for (p in prayers) for (mode in listOf(FunMode.SURPRISE, FunMode.RHYME, FunMode.BULLETIN, FunMode.SUN, FunMode.BARAKAH, FunMode.ARABIC)) {
                val text = line(mode, p, i % 7 == 4, i > 60 && i % 40 < 30, (i % 30) + 1, c.year, c.monthValue, c.dayOfMonth, names.getValue(p))!!
                assertTrue(!text.contains("{p}"))
                assertTrue(text, !text.contains(":") && !text.contains("—") && !text.contains("–"))
                assertTrue(text, text.length <= 70)
            }
        }
    }

    /** The same expected lines as the web and iPhone tests, so all three agree. */
    @Test
    fun sameLinesAsWebAndIphone() {
        assertEquals("Early bird and early light. Subuh time, a start that is bright.", line(FunMode.SURPRISE, Prayer.FAJR, false, false, 1, 2026, 12, 5, "Subuh"))
        assertEquals("Weather bulletin. A mild evening and Maghrib time.", line(FunMode.SURPRISE, Prayer.MAGHRIB, false, false, 1, 2026, 12, 6, "Maghrib"))
        assertEquals("Friday news. The whole week deserves a pause, Jumaat time.", line(FunMode.SURPRISE, Prayer.DHUHR, true, false, 1, 2026, 12, 11, "Jumaat"))
        assertEquals("Warm hearts and a full plate. Isyak time, it is not late.", line(FunMode.SURPRISE, Prayer.ISHA, false, true, 9, 2027, 2, 16, "Isyak"))
        assertEquals("Light is leaving, day is thin. Asar time, a calm within.", line(FunMode.RHYME, Prayer.ASR, false, false, 1, 2026, 12, 7, "Asar"))
        assertEquals("Moon here. Sweet dreams soon. Isyak is open.", line(FunMode.SUN, Prayer.ISHA, false, false, 1, 2027, 1, 1, "Isyak"))
        assertEquals("\u200eأهلا · Hello, golden light. Asar is open.", line(FunMode.SURPRISE, Prayer.ASR, false, false, 1, 2026, 12, 8, "Asar"))
        assertEquals("Quiet hour and a dimming light. Isyak time, then say goodnight.", line(FunMode.SURPRISE, Prayer.ISHA, false, false, 1, 2026, 12, 9, "Isyak"))
    }

    @Test
    fun onByDefaultAndOldSettingsKeepIt() {
        assertEquals(FunMode.SURPRISE, Preferences.decode("{}").funReminders)
        assertEquals(FunMode.RHYME, Preferences.decode("""{"funReminders":"rhyme"}""").funReminders)
    }
}
