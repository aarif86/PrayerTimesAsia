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

    @Test fun pickedPlaceIsNeverTheHaram() {
        assertEquals(Geo.QiblaZone.PICKED, Geo.qiblaZone(0.0, picked = true))
        assertEquals(Geo.QiblaZone.PICKED, Geo.qiblaZone(1.9, picked = true))
        assertEquals(Geo.QiblaZone.FAR, Geo.qiblaZone(2.0, picked = true))
    }

    @Test fun roughFixIsNotInsideTheHaram() {
        assertEquals(Geo.QiblaZone.HARAM, Geo.qiblaZone(0.1, accuracyMetres = 65.0))
        assertEquals(Geo.QiblaZone.NEAR, Geo.qiblaZone(0.1, accuracyMetres = 1500.0))
    }

    @Test fun metresNeverZero() {
        assertEquals(10, Geo.nearMetres(0.0))
        assertEquals(120, Geo.nearMetres(0.123))
        assertEquals(800, Geo.nearMetres(0.8))
    }
}
