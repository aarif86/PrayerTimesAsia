package com.prayertimesasia.app

import com.prayertimesasia.app.ui.today.PhoneMaker
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PhoneMakerTest {
    @Test fun knownMakersAreFound() {
        assertEquals(PhoneMaker.OPPO, PhoneMaker.from("OPPO", "OPPO"))
        assertEquals(PhoneMaker.REALME, PhoneMaker.from("realme", "realme"))
        assertEquals(PhoneMaker.VIVO, PhoneMaker.from("vivo", "iQOO"))
        assertEquals(PhoneMaker.XIAOMI, PhoneMaker.from("Xiaomi", "Redmi"))
        assertEquals(PhoneMaker.XIAOMI, PhoneMaker.from("Xiaomi", "POCO"))
    }

    @Test fun brandWinsWhenTheMakerNameIsGeneric() {
        assertEquals(PhoneMaker.REALME, PhoneMaker.from("OPPO Mobile", "realme"))
    }

    @Test fun otherPhonesNeverSeeTheGuide() {
        assertNull(PhoneMaker.from("samsung", "samsung"))
        assertNull(PhoneMaker.from("Google", "google"))
        assertNull(PhoneMaker.from(null, ""))
    }
}
