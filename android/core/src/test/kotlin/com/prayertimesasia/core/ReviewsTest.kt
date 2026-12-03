package com.prayertimesasia.core

import java.time.Instant
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReviewsTest {
    @Test fun playButtonOnlyOnceLive() {
        assertEquals(listOf("google"), Reviews.links(onGooglePlay = false).map { it.id })
        assertEquals(listOf("play", "google"), Reviews.links(onGooglePlay = true).map { it.id })
        assertEquals("https://g.page/r/CSq5hZxhRs1BEBM/review", Reviews.links().last().url)
    }

    @Test fun noteEmail() {
        val (subject, body) = Reviews.noteEmail(Reviews.NoteKind.KIND, " Thank you ", "Version 1, Android", mayShare = true)
        assertEquals("A kind word | Prayer Times Asia", subject)
        assertEquals("Thank you\n\nYou may share these words on the website, without my name.\n\nVersion 1, Android\n", body)
        assertEquals("(no words)\n", Reviews.noteEmail(Reviews.NoteKind.IDEA, "", null, true).second)
    }

    @Test fun noteUrlFillsTheForm() {
        assertEquals("A prayer time looks wrong", Reviews.about(Reviews.NoteKind.TIME))
        assertEquals("An idea", Reviews.about(Reviews.NoteKind.IDEA))
        assertEquals("https://prayertimes.asia/note.html?note_is_about=An+idea&note_to_the_makers=Hi+there", Reviews.noteUrl("An idea", " Hi there "))
        assertEquals("https://prayertimes.asia/note.html?note_is_about=Suggest+a+prayer+room&note_to_the_makers=Place%3A+X&note_masjid_or_place=X", Reviews.noteUrl("Suggest a prayer room", "Place: X", "X"))
    }

    @Test fun calmMoments() {
        val now = Instant.parse("2026-11-19T04:00:00Z")
        assertFalse(Reviews.isCalm(9, 10, now, null, null))
        assertTrue(Reviews.isCalm(10, 10, now, now.minusSeconds(3600), now.plusSeconds(3600)))
        assertFalse(Reviews.isCalm(10, 10, now, now.minusSeconds(3600), now.plusSeconds(600)))
        assertFalse(Reviews.isCalm(10, 10, now, now.minusSeconds(300), now.plusSeconds(3600)))
    }

    @Test fun starsOnlyAfterOurLineAndRarely() {
        val now = Instant.parse("2026-11-19T04:00:00Z")
        val p = Preferences(hasOnboarded = true, openDayCount = 20)
        assertFalse(Reviews.mayAskForStars(p, now, null, null))
        assertTrue(Reviews.mayAskForStars(p.copy(noteCardDone = true), now, null, null))
        assertFalse(Reviews.mayAskForStars(p.copy(noteCardDone = true, starBoxAskedAt = now.toEpochMilli() - 86_400_000), now, null, null))
    }

    @Test fun oldSettingsKeepDefaults() {
        val p = Preferences.decode("""{"hasOnboarded":true}""")
        assertEquals(0, p.openDayCount)
        assertEquals("", p.reviewDraft)
    }
}

class DeviceDetailsTest {
    private fun input(city: String? = null, problem: String? = null) = DeviceDetails.Input(
        product = "Android app", version = "1.2.0", system = "Android 15", language = "en-SG", screen = "1080 by 2400",
        alerts = "Yes", look = "centre", theme = "system", largeText = false, countryCode = "sg", city = city, lastProblem = problem,
        more = listOf(DetailLine("device_tracker", "Prayer tracker", "No")))

    @Test fun sameKeysAsTheWebApp() {
        assertEquals(listOf("device_product", "device_version", "device_system", "device_language", "device_look", "device_text_size",
            "device_screen", "device_alerts", "device_country", "device_city", "device_tracker", "device_last_problem"),
            DeviceDetails.lines(input("Singapore", "App closed unexpectedly on 3 Dec")).map { it.key })
    }

    @Test fun cityAndProblemOnlyWhenGiven() {
        val lines = DeviceDetails.lines(input())
        assertFalse(lines.any { it.key == "device_city" || it.key == "device_last_problem" })
        assertEquals("SG", lines.first { it.key == "device_country" }.value)
    }

    @Test fun textAndLinkCarryTheLines() {
        assertTrue(DeviceDetails.text(DeviceDetails.lines(input())).startsWith("Device details\nProduct: Android app\nVersion: 1.2.0"))
        assertEquals("https://prayertimes.asia/note.html?note_is_about=An+idea&note_to_the_makers=Hi&device_product=Android+app&note_reply_wanted=No",
            Reviews.noteUrl("An idea", "Hi", fields = mapOf("note_reply_wanted" to "No", "device_product" to "Android app")))
    }

    @Test fun replyLineInTheNote() {
        assertTrue(Reviews.noteEmail(Reviews.NoteKind.BROKE, "x", null, false, reply = true).second.contains("Please reply to me."))
        assertTrue(Reviews.noteEmail(Reviews.NoteKind.BROKE, "x", null, false, reply = false).second.contains("No reply needed."))
    }
}
