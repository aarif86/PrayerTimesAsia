package com.prayertimesasia.app

import com.prayertimesasia.app.alarms.Azan
import androidx.test.ext.junit.runners.AndroidJUnit4
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

/** The voice slots are the same list, in the same order, on every app (testdata/azan-voices.json). */
@RunWith(AndroidJUnit4::class)
class AzanVoicesTest {
    @Test
    fun matchesTheSharedList() {
        val dir = File(System.getProperty("testdata.dir") ?: "../../testdata")
        val text = File(dir, "azan-voices.json").readText()
        val ids = Regex("\"id\"\\s*:\\s*\"(\\w+)\"").findAll(text).map { it.groupValues[1] }.toList()
        val default = Regex("\"default\"\\s*:\\s*\"(\\w+)\"").find(text)!!.groupValues[1]
        assertEquals(ids, Azan.VOICES)
        assertEquals(default, Azan.DEFAULT)
    }
}
