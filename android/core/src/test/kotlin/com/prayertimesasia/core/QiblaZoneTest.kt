package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Test

/** Qibla near the Haram: no arrow inside 400 m, an arrow with a note to 2 km, normal beyond. Same cases as web tests/qiblaZone.test.ts. */
class QiblaZoneTest {
    @Test fun zones() {
        assertEquals(Geo.QiblaZone.HARAM, Geo.qiblaZone(0.0))
        assertEquals(Geo.QiblaZone.HARAM, Geo.qiblaZone(0.399))
        assertEquals(Geo.QiblaZone.NEAR, Geo.qiblaZone(0.4))
        assertEquals(Geo.QiblaZone.NEAR, Geo.qiblaZone(1.99))
        assertEquals(Geo.QiblaZone.FAR, Geo.qiblaZone(2.0))
    }

    @Test fun placeThatIsNotLiveIsNeverTheHaram() {
        assertEquals(Geo.QiblaZone.UNSURE, Geo.qiblaZone(0.0, Geo.NOT_LIVE_METRES))
        assertEquals(Geo.QiblaZone.UNSURE, Geo.qiblaZone(1.9, Geo.NOT_LIVE_METRES))
        assertEquals(Geo.QiblaZone.NEAR, Geo.qiblaZone(2.1, Geo.NOT_LIVE_METRES))
        assertEquals(Geo.QiblaZone.FAR, Geo.qiblaZone(8.1, Geo.NOT_LIVE_METRES))
    }

    @Test fun roughFixGivesNoArrow() {
        assertEquals(Geo.QiblaZone.HARAM, Geo.qiblaZone(0.1, 65.0))
        assertEquals(Geo.QiblaZone.UNSURE, Geo.qiblaZone(0.1, 1500.0))
        assertEquals(Geo.QiblaZone.NEAR, Geo.qiblaZone(1.0, 300.0))
        assertEquals(Geo.QiblaZone.UNSURE, Geo.qiblaZone(1.0, 1000.0))
        assertEquals(Geo.QiblaZone.UNSURE, Geo.qiblaZone(3.0, 5000.0))
    }

    @Test fun betterFix() {
        assertEquals(false, Geo.betterFix(10.0, 10.0, 1500.0, 600.0))
        assertEquals(true, Geo.betterFix(10.0, 1500.0, 10.0, 600.0))
        assertEquals(true, Geo.betterFix(10.0, 10.0, 45.0, 5.0))
        assertEquals(true, Geo.betterFix(10.0, 10.0, 1500.0, 1600.0))
        assertEquals(true, Geo.betterFix(121.0, 10.0, 1500.0, 600.0))
    }

    @Test fun metresNeverZero() {
        assertEquals(10, Geo.nearMetres(0.0))
        assertEquals(120, Geo.nearMetres(0.123))
        assertEquals(800, Geo.nearMetres(0.8))
    }
}
