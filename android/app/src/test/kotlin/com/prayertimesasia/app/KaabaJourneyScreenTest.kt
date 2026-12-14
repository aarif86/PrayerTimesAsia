package com.prayertimesasia.app

import android.content.Context
import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.github.takahirom.roborazzi.captureRoboImage
import com.prayertimesasia.app.data.Directories
import com.prayertimesasia.app.data.OfficialRepository
import com.prayertimesasia.app.ui.SkyTheme
import com.prayertimesasia.app.ui.qibla.KaabaArt
import com.prayertimesasia.app.ui.qibla.KaabaJourneySheet
import com.prayertimesasia.app.ui.qibla.KaabaListSheet
import com.prayertimesasia.app.ui.qibla.KaabaStartSheet
import com.prayertimesasia.app.ui.qibla.QiblaScreen
import com.prayertimesasia.app.ui.theme.LivingSkyBackground
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.Kaaba
import com.prayertimesasia.core.TodayStyle
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.Locale

/** Journey to the Kaaba: the card on the Qibla screen, the three sheets and the share card, as JVM screenshots. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class KaabaJourneyScreenTest {
    @get:Rule
    val compose = createComposeRule()

    private val now: Instant = ZonedDateTime.of(2026, 12, 19, 20, 0, 0, 0, ZoneId.of("Asia/Singapore")).toInstant()
    private val ctx get() = ApplicationProvider.getApplicationContext<Context>()

    private fun state(step: String?, appearance: Appearance = Appearance.DARK, style: TodayStyle = TodayStyle.CENTRE): AppState {
        val demo = DemoConfig("home", style, appearance, Tab.QIBLA, now, aligned = true, kaaba = step)
        val s = AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), demo.preferences(now), fixedNow = now,
            sideEffects = false, localeOverride = Locale("en", "AU"))
        Demo.seed(s, demo)
        return s
    }

    private fun shoot(name: String, s: AppState, scrolls: Int = 0, sheet: Boolean = false, content: @Composable () -> Unit) {
        compose.setContent {
            SkyTheme(s) {
                Box(Modifier.fillMaxSize()) {
                    if (sheet) Box(Modifier.fillMaxSize().background(if (s.prefs.appearance == Appearance.LIGHT) Color(0xFFF5F5F9) else Color(0xFF15182E)))
                    else LivingSkyBackground(s.skyNow)
                    content()
                }
            }
        }
        compose.waitForIdle()
        repeat(scrolls) {
            compose.onRoot().performTouchInput { swipeUp(startY = height * 0.9f, endY = height * 0.1f) }
            compose.waitForIdle()
        }
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/$name.png")
    }

    @Test fun qibla_card_to_start() {
        val s = state(null)
        shoot("90-kaaba-qibla-start", s, scrolls = 1) { QiblaScreen(s) }
        assertTrue(compose.onAllNodesWithText("Start my journey").fetchSemanticsNodes().isNotEmpty())
    }

    @Test fun qibla_card_under_way() {
        val s = state("jeddah")
        shoot("91-kaaba-qibla-underway", s, scrolls = 1) { QiblaScreen(s) }
        assertTrue(compose.onAllNodesWithText("Journey to the Kaaba").fetchSemanticsNodes().isNotEmpty())
    }

    @Test fun qibla_card_colour_bands() {
        val s = state("doha", style = TodayStyle.BANDS)
        shoot("92-kaaba-qibla-bands", s, scrolls = 1) { QiblaScreen(s) }
    }

    @Test fun start_sheet() {
        val s = state(null)
        shoot("93-kaaba-start-dark", s, sheet = true) { KaabaStartSheet(s) }
    }

    @Test fun journey_sheet_dark() {
        val s = state("jeddah")
        shoot("94-kaaba-journey-dark", s, sheet = true) { KaabaJourneySheet(s, null) }
    }

    @Test fun journey_sheet_light() {
        val s = state("doha", Appearance.LIGHT)
        shoot("95-kaaba-journey-light", s, sheet = true) { KaabaJourneySheet(s, null) }
    }

    @Test fun journey_sheet_arrived() {
        val s = state("done")
        s.endKaabaJourney()
        shoot("96-kaaba-journey-arrived", s, sheet = true) { KaabaJourneySheet(s, null) }
    }

    @Test fun past_journeys() {
        val s = state("done")
        s.endKaabaJourney()
        shoot("97-kaaba-list", s, sheet = true) { KaabaListSheet(s) }
    }

    @Test fun marking_a_stop_and_taking_it_back() {
        val s = state("start")
        assertEquals(1, s.kaabaJourney!!.stops.size)
        s.undoKaabaStop()
        assertEquals("never takes back the start", 1, s.kaabaJourney!!.stops.size)
        s.endKaabaJourney()
        assertEquals(null, s.kaabaJourney)
        s.deleteKaabaJourney("demo")
        assertTrue(s.prefs.kaabaJourneys.isEmpty())
        s.startKaabaJourney(Kaaba.Kind.HAJJ)
        assertEquals(Kaaba.Kind.HAJJ, s.kaabaJourney!!.kind)
        assertEquals("Pasir Ris", s.kaabaJourney!!.stops.first().name)
    }

    @Test fun share_card() {
        val s = state("done")
        val j = s.prefs.kaabaJourneys.first()
        val bmp = KaabaArt.card(ctx, j, now.toEpochMilli())
        assertEquals(1080, bmp.width)
        assertEquals(1350, bmp.height)
        File("build/outputs/roborazzi").mkdirs()
        File("build/outputs/roborazzi/98-kaaba-share-card.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }
}
