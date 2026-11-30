package com.prayertimesasia.wear

import org.junit.Assert.assertEquals
import org.junit.Test

class QiblaTest {
    @Test fun turnsTheShortWay() {
        assertEquals(-67.0, turnDelta(293.0, 0.0), 0.001)   // qibla WNW, facing north: turn left 67
        assertEquals(67.0, turnDelta(67.0, 0.0), 0.001)
        assertEquals(20.0, turnDelta(10.0, 350.0), 0.001)   // across north
        assertEquals(-20.0, turnDelta(350.0, 10.0), 0.001)
        assertEquals(0.0, turnDelta(292.0, 292.0), 0.001)
    }

    @Test fun snapshotReadsQiblaAndAlerts() {
        val s = WatchSnapshot.parse(
            """{"qibla":293.4,"qiblaPoint":"WNW","qiblaKm":"7,282 km","alerts":{"fajr":"Alarm","dhuhr":"Azan"},
            "entries":[{"p":"fajr","name":"Subuh","t":1,"time":"5:41"}]}""",
        )!!
        assertEquals(293.4, s.qibla, 0.001)
        assertEquals("Azan", s.alerts["dhuhr"])
    }
}
