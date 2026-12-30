package com.prayertimesasia.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LookTest {
    @Test fun pageScrollBarRunsFromFirstPageToLast() {
        assertEquals(0f, PagerIndicatorState.fraction(0, 0f, 5), 0.001f)
        assertEquals(0.5f, PagerIndicatorState.fraction(2, 0f, 5), 0.001f)
        assertEquals(1f, PagerIndicatorState.fraction(4, 0f, 5), 0.001f)
        assertEquals(0.375f, PagerIndicatorState.fraction(1, 0.5f, 5), 0.001f)   // half way from page 2 to 3
        assertEquals(0f, PagerIndicatorState.fraction(0, -0.4f, 5), 0.001f)      // never past the ends
        assertEquals(0f, PagerIndicatorState.fraction(0, 0f, 1), 0.001f)         // one page: no divide by zero
    }

    /** Every look sits on black (Google Play Wear rule), so its words must be light enough to read there. */
    @Test fun everyLookReadsOnBlack() {
        for (style in listOf("centre", "sunpath", "bands", "simple", "gold")) {
            val look = lookOf(style)
            for ((what, colour) in listOf("words" to look.fg, "small words" to look.fg2, "accent" to look.accent)) {
                // Relative brightness, 0 black to 1 white. 0.3 gives over 7 to 1 against black.
                val lum = 0.2126f * colour.red + 0.7152f * colour.green + 0.0722f * colour.blue
                assertTrue("$style $what too dark for a black background", lum > 0.3f)
            }
        }
    }
}
