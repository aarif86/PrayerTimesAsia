package com.prayertimesasia.core

import org.junit.Test
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue

class NiatTest {
    @Test fun earlyZohorAndAsarUseJamTaqdim() {
        val (z, a) = Niat.prayers(Niat.Duo.ZUHR, JoinChoice.EARLY)
        assertEquals("أُصَلِّي فَرْضَ الظُّهْرِ رَكْعَتَيْنِ جَمْعَ تَقْدِيمٍ لِلّٰهِ تَعَالَى", z.arabic)
        assertEquals("Usolli fardhal 'asri rak'ataini jam'a taqdimin lillahi ta'ala", a.rumi)
    }

    @Test fun laterUsesJamTakhirAndMaghribIsThreeRakaat() {
        val (m, i) = Niat.prayers(Niat.Duo.MAGHRIB, JoinChoice.LATER)
        assertEquals(3, m.rakaat)
        assertEquals(2, i.rakaat)
        assertTrue(m.arabic.contains("جَمْعَ تَأْخِيرٍ"))
    }
}
