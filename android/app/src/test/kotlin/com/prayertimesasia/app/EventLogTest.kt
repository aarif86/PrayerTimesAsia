package com.prayertimesasia.app

import com.prayertimesasia.app.data.EventLog
import org.junit.Assert.assertEquals
import org.junit.Test

class EventLogTest {
    private val day = 86_400_000L

    @Test fun keepsOnlyTheLast50() {
        val rows = (0 until 80).map { it * 60_000L to "App opened" }
        assertEquals(50, EventLog.trimmed(rows, 80 * 60_000L).size)
    }

    @Test fun dropsLinesOlderThanSevenDays() {
        val rows = listOf(0L to "App opened", 7 * day to "Snooze tapped")
        assertEquals(1, EventLog.trimmed(rows, 8 * day).size)
    }

    @Test fun parsesWhatItWrites() {
        assertEquals(listOf(5L to "Tracker day ticked"), EventLog.parse("5|Tracker day ticked\nbad line"))
    }
}
