package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Journey and musafir: the same rules as the web and iPhone. */
class MusafirTest {
    private val shafii = Musafir.Rules(AsrSchool.STANDARD, 81.0)
    private val hanafi = Musafir.Rules(AsrSchool.HANAFI, 78.0)
    private val sg = Coordinates(1.3521, 103.8198)
    private val kl = Coordinates(3.139, 101.6869)
    /** A point [km] due north of Singapore. */
    private fun north(km: Double) = Coordinates(sg.latitude + km / 111.195, sg.longitude)

    @Test fun nothingWithoutAHome() {
        assertNull(Musafir.status(null, kl, 0, shafii))
    }

    @Test fun homeNearbyAndTraveller() {
        assertEquals(Musafir.Status.Home, Musafir.status(sg, north(1.0), 0, shafii))
        assertTrue(Musafir.status(sg, north(50.0), 0, shafii) is Musafir.Status.Nearby)
        assertTrue(Musafir.status(sg, kl, 0, shafii) is Musafir.Status.Traveller)
    }

    @Test fun switching81To89ChangesAnEightyFiveKmTrip() {
        assertTrue(Musafir.status(sg, north(85.0), 0, shafii) is Musafir.Status.Traveller)
        assertTrue(Musafir.status(sg, north(85.0), 0, shafii.copy(thresholdKm = 89.0)) is Musafir.Status.Nearby)
    }

    @Test fun concessionEndsAfterThreeOrFifteenDays() {
        assertTrue(Musafir.status(sg, kl, 3, shafii) is Musafir.Status.Traveller)
        // The day you arrive (0) and the day you leave (4) are not counted, so day 4 still holds.
        assertTrue(Musafir.status(sg, kl, 4, shafii) is Musafir.Status.Traveller)
        assertTrue(Musafir.status(sg, kl, 5, shafii) is Musafir.Status.Settled)
        assertTrue(Musafir.status(sg, kl, 16, hanafi) is Musafir.Status.Traveller)
        assertTrue(Musafir.status(sg, kl, 17, hanafi) is Musafir.Status.Settled)
        // Saying you will stay longer ends the concession at once.
        assertTrue(Musafir.status(sg, kl, 1, shafii, stayLonger = true) is Musafir.Status.Settled)
    }

    @Test fun neverSaysEightyOneKmIsLessThanEightyOne() {
        val s = Musafir.status(sg, north(80.7), 0, shafii)!!
        assertTrue(s is Musafir.Status.Nearby)
        val (counts, text) = Musafir.distanceCheck(s, shafii)!!
        assertEquals(false, counts)
        assertTrue(text, text.startsWith("You are 80 km from home. That is less than 81 km"))
    }

    @Test fun joinChoiceChangesAlertsOnlyWhenChosen() {
        assertNull(Musafir.joinPlan(Prayer.DHUHR, JoinChoice.NONE, friday = false, ramadan = false))
        assertEquals(Musafir.JoinKind.EARLY, Musafir.joinPlan(Prayer.DHUHR, JoinChoice.EARLY, false, false))
        assertEquals(Musafir.JoinKind.DROP, Musafir.joinPlan(Prayer.ASR, JoinChoice.EARLY, false, false))
        assertEquals(Musafir.JoinKind.EARLY, Musafir.joinPlan(Prayer.MAGHRIB, JoinChoice.EARLY, false, false))
        assertEquals(Musafir.JoinKind.DROP, Musafir.joinPlan(Prayer.ISHA, JoinChoice.EARLY, false, false))
        assertEquals(Musafir.JoinKind.NIAT, Musafir.joinPlan(Prayer.DHUHR, JoinChoice.LATER, false, false))
        assertEquals(Musafir.JoinKind.LATER, Musafir.joinPlan(Prayer.ASR, JoinChoice.LATER, false, false))
        assertEquals(Musafir.JoinKind.NIAT, Musafir.joinPlan(Prayer.MAGHRIB, JoinChoice.LATER, false, false))
        assertEquals(Musafir.JoinKind.LATER, Musafir.joinPlan(Prayer.ISHA, JoinChoice.LATER, false, false))
    }

    @Test fun joinNeverTouchesFajrFridayZohorOrRamadanMaghribAndIsyak() {
        assertNull(Musafir.joinPlan(Prayer.FAJR, JoinChoice.LATER, false, false))
        assertNull(Musafir.joinPlan(Prayer.DHUHR, JoinChoice.LATER, friday = true, ramadan = false))
        assertNull(Musafir.joinPlan(Prayer.MAGHRIB, JoinChoice.LATER, false, ramadan = true))
        assertNull(Musafir.joinPlan(Prayer.ISHA, JoinChoice.EARLY, false, ramadan = true))
    }

    @Test fun aNewTripInsideTheSameCountryStartsANewStay() {
        val makkah = Coordinates(21.4225, 39.8262)
        fun nearMakkah(km: Double) = Coordinates(makkah.latitude + km / 111.195, makkah.longitude)
        assertTrue(Musafir.startsNewStay(sg, makkah, nearMakkah(90.0), shafii))
        assertTrue(!Musafir.startsNewStay(sg, makkah, nearMakkah(60.0), shafii))
        assertTrue(!Musafir.startsNewStay(null, makkah, nearMakkah(90.0), shafii))
        assertTrue(!Musafir.startsNewStay(sg, null, nearMakkah(90.0), shafii))
        assertTrue(!Musafir.startsNewStay(sg, makkah, north(50.0), shafii))
    }
}
