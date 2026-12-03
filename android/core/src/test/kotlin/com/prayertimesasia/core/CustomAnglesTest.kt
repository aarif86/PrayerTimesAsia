package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** My own angles: the method id carries the degrees. Same cases as web tests/customAngles.test.ts. */
class CustomAnglesTest {
    @Test fun roundTrip() {
        assertEquals("custom-12-17.5", CalculationMethod.customId(12.0, 17.5))
        assertEquals(12.0 to 17.5, CalculationMethod.customAngles("custom-12-17.5"))
        val m = CalculationMethod.withId("custom-15-14")!!
        assertEquals(15.0, m.fajrAngle, 0.0)
        assertEquals(14.0, m.ishaAngle!!, 0.0)
    }

    @Test fun oddStartingAnglesSnapToHalfDegrees() {
        assertEquals("custom-18-18", CalculationMethod.customId(18.2, 18.2))
        assertEquals("custom-17.5-14", CalculationMethod.customId(17.7, 14.0))
    }

    @Test fun refusesNonsense() {
        assertNull(CalculationMethod.customAngles("custom-5-17"))
        assertNull(CalculationMethod.customAngles("custom-18-99"))
        assertNull(CalculationMethod.customAngles("custom-18.3-17"))
        assertNull(CalculationMethod.withId("custom-x-y"))
    }
}
