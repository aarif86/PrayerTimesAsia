package com.prayertimesasia.core

import com.prayertimesasia.core.Kaaba.Action
import com.prayertimesasia.core.Kaaba.Here
import com.prayertimesasia.core.Kaaba.StopKind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

/** Journey to the Kaaba: the same cases as web/tests/kaabaJourney.test.ts. */
class KaabaJourneyTest {
    private val sg = Here("Singapore", "SG", Coordinates(1.3521, 103.8198))
    private val doha = Here("Doha", "QA", Coordinates(25.2731, 51.6081))
    private val jeddah = Here("Jeddah", "SA", Coordinates(21.6796, 39.1565))
    private val makkah = Here("Makkah", "SA", Coordinates(21.4229, 39.8262))
    private val hotel = Here("Makkah", "SA", Coordinates(21.43, 39.85))
    private val day = 86_400_000L

    @Test fun runsFromHomeToTheKaaba() {
        var j = Kaaba.start(Kaaba.Kind.UMRAH, sg, 0)
        assertTrue(j.isActive)
        assertTrue(j.stops[0].km > 7000)
        assertEquals(Action.SAME, Kaaba.hereAction(j, sg))
        j = Kaaba.markHere(j, doha, day / 2)
        j = Kaaba.markHere(j, jeddah, day)
        assertEquals(listOf(StopKind.START, StopKind.STOP, StopKind.STOP), j.stops.map { it.kind })
        assertEquals(Action.STOP, Kaaba.hereAction(j, hotel))
        j = Kaaba.markHere(j, hotel, day * 12 / 10)
        assertEquals(Action.HARAM, Kaaba.hereAction(j, makkah))
        j = Kaaba.markHere(j, makkah, day * 13 / 10)
        assertEquals(Action.KAABA, Kaaba.hereAction(j, makkah))
        j = Kaaba.markHere(j, makkah, day * 14 / 10)
        assertEquals(day * 14 / 10, j.doneAt)
        assertEquals(StopKind.KAABA, j.last.kind)
        assertEquals(0.0, j.last.km, 0.0)
        assertEquals(Geo.kaaba, j.last.coordinates)
        assertTrue(j.arrived)
        assertEquals(1.0, Kaaba.progress(j), 0.0)
        val sum = Kaaba.summary(j, day * 2)
        assertEquals(5, sum.stops)
        assertEquals(3, sum.countries)
        assertEquals(2, sum.days)
        assertTrue(sum.qiblaTurned > 100)
        assertTrue(sum.travelledKm > j.stops[0].km)
    }

    @Test fun takesBackTheLastStopButNeverTheStart() {
        var j = Kaaba.markHere(Kaaba.start(Kaaba.Kind.HAJJ, sg, 0), doha, 1)
        j = Kaaba.undoLast(j)
        assertEquals(1, j.stops.size)
        assertSame(j, Kaaba.undoLast(j))
    }

    @Test fun asksOncePerNewCountryAndOnceOnReachingMakkah() {
        var j = Kaaba.start(Kaaba.Kind.UMRAH, sg, 0)
        assertFalse(Kaaba.shouldAsk(j, sg))
        assertTrue(Kaaba.shouldAsk(j, doha))
        j = Kaaba.markAsked(j, "QA")
        assertFalse(Kaaba.shouldAsk(j, doha))
        j = Kaaba.markHere(j, jeddah, 1)
        assertTrue(Kaaba.shouldAsk(j, hotel))
        assertFalse(Kaaba.shouldAsk(null, doha))
    }

    @Test fun roundsDistancesHonestly() {
        assertEquals(Kaaba.Rounded(km = 7230.0), Kaaba.rounded(7234.4))
        assertEquals(Kaaba.Rounded(km = 74.0), Kaaba.rounded(73.6))
        assertEquals(Kaaba.Rounded(km = 1.3), Kaaba.rounded(1.26))
        assertEquals(Kaaba.Rounded(m = 200), Kaaba.rounded(0.213))
        assertEquals(Kaaba.Rounded(m = 50), Kaaba.rounded(0.001))
    }

    @Test fun keepsTheSameJsonAsTheWebApp() {
        val j = Kaaba.markHere(Kaaba.start(Kaaba.Kind.UMRAH, sg, 0, "j1"), doha, 5)
        val text = CoreJson.encodeToString(Kaaba.Journey.serializer(), j)
        assertTrue(text, text.contains("\"kind\":\"umrah\"") && text.contains("\"kind\":\"start\""))
        assertEquals(j, CoreJson.decodeFromString(Kaaba.Journey.serializer(), text))
    }

    @Test fun demoStepsStopWhereAsked() {
        assertEquals(emptyList<Kaaba.Journey>(), Kaaba.demo(null, day * 3))
        assertEquals(3, Kaaba.demo("jeddah", day * 3).single().stops.size)
        assertTrue(Kaaba.demo("done", day * 3).single().arrived)
    }
}
