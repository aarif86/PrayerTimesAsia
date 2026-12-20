package com.prayertimesasia.wear

import com.prayertimesasia.core.Cities
import com.prayertimesasia.core.Coordinates
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

/** The watch on its own, with no phone (Google Play's standalone check). */
class LocalTimesTest {
    private val now = Instant.parse("2026-12-14T02:00:00Z") // 10 AM in Singapore

    @Test fun picked_city_gives_a_week_of_times_and_a_lead() {
        val sg = Cities.all.first { it.name == "Singapore" }.place()
        val s = WatchSnapshot.parse(LocalTimes.snapshotJson(sg, now, use24Hour = false))
        assertNotNull(s)
        s!!
        assertTrue(s.fromWatch)
        assertEquals("Singapore", s.place)
        // A day before today, today and 7 more, six times each.
        assertTrue(s.entries.size >= 8 * 6)
        assertNotNull(Lead.of(s, now.epochSecond))
        assertEquals(6, Lead.today(s, now.epochSecond).size)
        // Qibla from Singapore is about 293 degrees, west north west.
        assertEquals(293.0, s.qibla, 2.0)
    }

    @Test fun before_dawn_still_has_a_lead() {
        val kl = Cities.all.first { it.name == "Kuala Lumpur" }.place()
        val early = Instant.parse("2026-12-13T19:00:00Z") // 3 AM in Kuala Lumpur
        val s = WatchSnapshot.parse(LocalTimes.snapshotJson(kl, early, use24Hour = true))!!
        assertNotNull(Lead.of(s, early.epochSecond))
    }

    @Test fun the_phones_masjid_minutes_and_alert_choices_carry_to_the_watch() {
        val tokyo = Cities.all.first { it.name == "Tokyo" }.place()
        val plain = WatchSnapshot.parse(LocalTimes.snapshotJson(tokyo, now, use24Hour = true))!!
        val keys = mapOf("fajr" to "azan", "isha" to "off")
        val moved = WatchSnapshot.parse(
            LocalTimes.snapshotJson(tokyo, now, use24Hour = true, PhoneSettings(nudge = mapOf("fajr" to 3), alertKeys = keys)),
        )!!
        val f0 = plain.entries.first { it.p == "fajr" }.t
        val f1 = moved.entries.first { it.p == "fajr" }.t
        assertEquals(180L, f1 - f0)
        // Prayers with no minutes set stay where they were.
        assertEquals(plain.entries.first { it.p == "dhuhr" }.t, moved.entries.first { it.p == "dhuhr" }.t)
        assertEquals(keys, moved.alertKeys)
    }

    @Test fun a_point_is_named_after_the_nearest_city() {
        val zone = ZoneId.of("Asia/Singapore")
        assertEquals("Pasir Ris", LocalTimes.placeFor(Coordinates(1.373, 103.949), "Near {city}", zone).name)
        val far = LocalTimes.placeFor(Coordinates(1.0, 104.6), "Near {city}", zone)
        assertTrue(far.name.startsWith("Near "))
        assertEquals("Asia/Singapore", far.timeZoneId)
    }

    @Test fun cities_in_the_watch_time_zone_come_first() {
        val first = LocalTimes.cityChoices(ZoneId.of("Asia/Kuala_Lumpur")).first()
        assertEquals("Asia/Kuala_Lumpur", first.zone)
    }
}
