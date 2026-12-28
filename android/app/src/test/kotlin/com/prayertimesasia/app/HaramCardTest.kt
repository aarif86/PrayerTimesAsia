package com.prayertimesasia.app

import android.content.Context
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.github.takahirom.roborazzi.captureRoboImage
import com.prayertimesasia.app.alarms.AlarmScheduler
import com.prayertimesasia.app.data.Directories
import com.prayertimesasia.app.data.OfficialRepository
import com.prayertimesasia.app.ui.PrayerTimesRoot
import com.prayertimesasia.app.ui.SkyTheme
import com.prayertimesasia.app.ui.today.JanazahGuideContent
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.Coordinates
import com.prayertimesasia.core.Place
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.Resolver
import com.prayertimesasia.core.TodayStyle
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.Locale

/** The jamaah card for Masjidil Haram, Masjid Nabawi and Masjid Quba: pictures of each state, the X button and the two alerts. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class HaramCardTest {
    @get:Rule
    val compose = createComposeRule()

    /** Saturday 19 December 2026 in Makkah. */
    private fun at(h: Int, m: Int): Instant = ZonedDateTime.of(2026, 12, 19, h, m, 0, 0, ZoneId.of("Asia/Riyadh")).toInstant()
    /** Friday 25 December 2026. */
    private fun friday(h: Int, m: Int): Instant = ZonedDateTime.of(2026, 12, 25, h, m, 0, 0, ZoneId.of("Asia/Riyadh")).toInstant()
    private fun demo(now: Instant, a: Appearance, style: TodayStyle = TodayStyle.CENTRE) =
        DemoConfig(variant = "makkah", style = style, appearance = a, now = now)

    /** Hadith cards off, so the pictures show only the card (owner, 24 Dec 2026). */
    private fun state(d: DemoConfig): AppState {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        return AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), d.preferences().copy(showHadith = false), fixedNow = d.now, sideEffects = false,
            localeOverride = Locale("en", "AU")).also { Demo.seed(it, d) }
    }

    private val madinah = Place(id = "demo-madinah", name = "Madinah", countryCode = "SA", countryName = "Saudi Arabia",
        timeZoneId = "Asia/Riyadh", coordinates = Coordinates(24.46727, 39.61098))

    private val quba = madinah.copy(id = "demo-quba", coordinates = Coordinates(24.4392, 39.6172))

    private fun shoot(name: String, d: DemoConfig, place: Place? = null, title: String = "Masjidil Haram Jamaah") {
        val s = state(d)
        if (place != null) s.update { it.copy(manualPlace = place) }
        compose.setContent { PrayerTimesRoot(s) }
        compose.waitForIdle()
        compose.onNodeWithText(title).performScrollTo().assertIsDisplayed()
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/haram-$name.png")
    }

    private fun guide(name: String, a: Appearance, open: Boolean) {
        val s = state(demo(at(5, 40), a))
        compose.setContent {
            SkyTheme(s) {
                // The bottom sheet's own colours (AppSheet).
                val dark = a == Appearance.DARK
                Surface(Modifier.fillMaxSize(), color = if (dark) Color(0xFF15182E) else Color(0xFFF5F5F9),
                    contentColor = if (dark) Color.White else Color(0xFF111114)) { JanazahGuideContent(open) }
            }
        }
        compose.waitForIdle()
        if (open) compose.onNodeWithText("Group").performScrollTo()
        compose.waitForIdle()
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/haram-$name.png")
    }

    @Test fun tahajjud_dark() = shoot("tahajjud-dark", demo(at(4, 50), Appearance.DARK))
    @Test fun waiting_dark() = shoot("waiting-dark", demo(at(5, 36), Appearance.DARK))
    @Test fun waiting_light() = shoot("waiting-light", demo(at(12, 22), Appearance.LIGHT))
    @Test fun waiting_bands() = shoot("waiting-bands-light", demo(at(12, 22), Appearance.LIGHT, TodayStyle.BANDS))
    @Test fun waiting_simple() = shoot("waiting-simple-light", demo(at(12, 22), Appearance.LIGHT, TodayStyle.SIMPLE))
    @Test fun waiting_sunpath() = shoot("waiting-sunpath-dark", demo(at(5, 36), Appearance.DARK, TodayStyle.SUN_PATH))
    @Test fun waiting_gold() = shoot("waiting-gold-dark", demo(at(5, 36), Appearance.DARK, TodayStyle.GOLD))
    @Test fun madinah_light() = shoot("madinah-light", demo(at(17, 42), Appearance.LIGHT), madinah, "Masjid Nabawi Jamaah")
    @Test fun madinah_dark() = shoot("madinah-dark", demo(at(17, 42), Appearance.DARK), madinah, "Masjid Nabawi Jamaah")
    @Test fun quba_before_dark() = shoot("quba-before-dark", demo(friday(17, 29), Appearance.DARK), quba, "Masjid Quba Jamaah")
    @Test fun quba_waiting_dark() = shoot("quba-waiting-dark", demo(friday(17, 44), Appearance.DARK), quba, "Masjid Quba Jamaah")
    @Test fun quba_waiting_light() = shoot("quba-waiting-light", demo(friday(17, 44), Appearance.LIGHT), quba, "Masjid Quba Jamaah")
    @Test fun friday_before_light() = shoot("friday-before-light", demo(friday(12, 10), Appearance.LIGHT), madinah, "Masjid Nabawi Jamaah")
    @Test fun friday_azan_dark() = shoot("friday-azan-dark", demo(friday(12, 23), Appearance.DARK), madinah, "Masjid Nabawi Jamaah")
    @Test fun friday_khutbah_light() = shoot("friday-khutbah-light", demo(friday(12, 35), Appearance.LIGHT), madinah, "Masjid Nabawi Jamaah")
    @Test fun friday_quba_dark() = shoot("friday-quba-dark", demo(friday(12, 35), Appearance.DARK), quba, "Masjid Quba Jamaah")

    @Test fun qubaHasNoJanazah() {
        val s = state(demo(friday(17, 44), Appearance.DARK))
        s.update { it.copy(manualPlace = quba) }
        compose.setContent { PrayerTimesRoot(s) }
        compose.waitForIdle()
        compose.onNodeWithText("Masjid Quba Jamaah").assertExists()
        compose.onNodeWithText("The reward is like an Umrah", substring = true).assertExists()
        compose.onNodeWithText("Janazah", substring = true).assertDoesNotExist()
        compose.onNodeWithText("How to pray Janazah").assertDoesNotExist()
    }

    @Test fun guide_short_light() = guide("guide-short-light", Appearance.LIGHT, false)
    @Test fun guide_full_dark() = guide("guide-full-dark", Appearance.DARK, true)
    @Test fun guide_full_light() = guide("guide-full-light", Appearance.LIGHT, true)

    @Test fun stepOneShowsTheNiat() {
        val s = state(demo(at(5, 40), Appearance.LIGHT))
        compose.setContent { SkyTheme(s) { Surface(Modifier.fillMaxSize(), color = Color(0xFFF5F5F9), contentColor = Color(0xFF111114)) { JanazahGuideContent(true) } } }
        compose.waitForIdle()
        // Once in the short version and once in the full version.
        compose.onAllNodesWithText("Niat with the takbir", substring = true).assertCountEquals(2)
        compose.onNodeWithText("ha'ula'il amwat", substring = true).performScrollTo().assertIsDisplayed()
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/haram-guide-step1-niat-light.png")
    }

    @Test fun stepThreeOpensOnTheShortDua() {
        val s = state(demo(at(5, 40), Appearance.LIGHT))
        compose.setContent { SkyTheme(s) { Surface(Modifier.fillMaxSize(), color = Color(0xFFF5F5F9), contentColor = Color(0xFF111114)) { JanazahGuideContent(true) } } }
        compose.waitForIdle()
        compose.onNodeWithText("wa akrim nuzulahum", substring = true).assertDoesNotExist()
        compose.onNodeWithText("Full").performScrollTo().performClick()
        compose.waitForIdle()
        compose.onNodeWithText("wa akrim nuzulahum", substring = true).assertExists()
    }

    @Test fun stepFourHasTwoChoicesBeforeTheSalam() {
        val s = state(demo(at(5, 40), Appearance.LIGHT))
        compose.setContent { SkyTheme(s) { Surface(Modifier.fillMaxSize(), color = Color(0xFFF5F5F9), contentColor = Color(0xFF111114)) { JanazahGuideContent(true) } } }
        compose.waitForIdle()
        compose.onNodeWithText("Rabbana atina", substring = true).assertDoesNotExist()
        compose.onNodeWithText("Simple").performScrollTo().performClick()
        compose.waitForIdle()
        compose.onNodeWithText("Rabbana atina", substring = true).performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("Allahumma la tahrimna", substring = true).assertDoesNotExist()
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/haram-guide-step4-simple-light.png")
    }

    @Test fun xHidesTheCard() {
        val s = state(demo(at(5, 36), Appearance.DARK))
        compose.setContent { PrayerTimesRoot(s) }
        compose.waitForIdle()
        compose.onNodeWithContentDescription("Hide this card").performScrollTo().performClick()
        compose.waitForIdle()
        assertFalse(s.prefs.haramCard)
        compose.onNodeWithText("Masjidil Haram Jamaah").assertDoesNotExist()
    }

    @Test fun alertsFollowTheirSwitchesAndThePlace() {
        val now = at(3, 0)
        val prefs = demo(now, Appearance.DARK).preferences()
        fun plan(p: com.prayertimesasia.core.Preferences) = AlarmScheduler.plan(Resolver(p, locale = Locale("en", "SG")), now)
        val on = plan(prefs)
        val fajr = Resolver(prefs, locale = Locale("en", "SG")).day(now)!!.time(Prayer.FAJR)
        assertEquals(fajr.minusSeconds(3000), on.first { it.id.endsWith("-haramfirst") }.at)
        assertEquals(fajr.plusSeconds(540), on.first { it.id.endsWith("-haramsoon") }.at)
        assertTrue(plan(prefs.copy(notificationsEnabled = false)).any { it.id.endsWith("-haramsoon") })
        assertTrue(plan(prefs.copy(haramFirstCallAlert = false, haramSoonAlert = false)).none { "-haram" in it.id })
        assertTrue(plan(prefs.copy(manualPlace = DemoConfig().pasirRis)).none { "-haram" in it.id })
    }

    @Test fun qubaAlertsHaveNoFirstCallAndOneTime() {
        val now = at(3, 0)
        val prefs = demo(now, Appearance.DARK).preferences().copy(manualPlace = quba)
        val r = Resolver(prefs, locale = Locale("en", "SG"))
        val plan = AlarmScheduler.plan(r, now)
        assertTrue(plan.none { it.id.endsWith("-haramfirst") })
        val soon = plan.first { it.id.endsWith("-haramsoon") }
        val fajr = r.day(now)!!.time(Prayer.FAJR)
        assertEquals(fajr.plusSeconds(20 * 60), soon.at)
        assertTrue(soon.body.contains("iqamah is usually about ${r.formatted(fajr.plusSeconds(25 * 60))}"))
    }
}
