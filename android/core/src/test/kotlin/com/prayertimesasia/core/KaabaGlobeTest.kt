package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class KaabaGlobeTest {
    private val singapore = Coordinates(1.3521, 103.8198)
    private val doha = Coordinates(25.2731, 51.6081)

    @Test fun turnsTheRouteToTheFront() {
        val v = KaabaGlobe.viewFor(listOf(singapore, doha), 300.0)
        for (c in listOf(singapore, doha, Geo.kaaba)) {
            val p = KaabaGlobe.project(v, c)
            assertTrue("$c on the near side", p.front > 0.5)
            assertTrue(p.x in 0.0..300.0 && p.y in 0.0..300.0)
        }
        // Singapore is east of Makkah, so it draws to the right of it.
        assertTrue(KaabaGlobe.project(v, singapore).x > KaabaGlobe.project(v, Geo.kaaba).x)
    }

    @Test fun followsTheGreatCircleEndToEnd() {
        val pts = KaabaGlobe.greatCircle(singapore, Geo.kaaba, 10)
        assertEquals(11, pts.size)
        assertEquals(103.8198, pts.first().first, 1e-6)
        assertEquals(21.422487, pts.last().second, 1e-6)
    }

    @Test fun drawsBeenSolidAndToGoDashed() {
        val v = KaabaGlobe.viewFor(listOf(singapore, doha), 300.0)
        val r = KaabaGlobe.route(v, listOf(singapore, doha), arrived = false)
        assertEquals(1, r.been.size)
        assertEquals(1, r.toGo.size)
        assertEquals(2, KaabaGlobe.route(v, listOf(singapore, doha), arrived = true).been.size)
        assertTrue(KaabaGlobe.grid(v).isNotEmpty())
    }

    @Test fun keepsNamesApart() {
        val v = KaabaGlobe.viewFor(listOf(singapore), 300.0)
        val labels = KaabaGlobe.Labels(v, 300.0)
        assertTrue(labels.fits(140.0, 150.0, 40.0, 10.0))
        assertTrue(!labels.fits(145.0, 152.0, 40.0, 10.0))
        assertTrue(!labels.fits(0.0, 10.0, 40.0, 10.0))
    }
}
