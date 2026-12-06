package com.prayertimesasia.app

import android.content.Context
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.github.takahirom.roborazzi.captureRoboImage
import com.prayertimesasia.app.data.Directories
import com.prayertimesasia.app.data.OfficialRepository
import com.prayertimesasia.app.ui.SkyTheme
import com.prayertimesasia.app.ui.theme.LivingSkyBackground
import com.prayertimesasia.app.ui.today.TrackerSheetContent
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.Preferences
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.TodayStyle
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.Locale

/** The tracker with its ring, month, prayer rugs and the Ramadan edition, as JVM screenshots. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class TrackerRugTest {
    @get:Rule
    val compose = createComposeRule()

    private val sgt = ZoneId.of("Asia/Singapore")
    private val five = Prayer.obligatory.toSet()

    /** About 100 days of use: almost all five, a few made up (qada), a few missed, one rest day. */
    private fun history(now: Instant, days: Int, today: Set<Prayer>): Preferences.() -> Preferences = {
        val end = now.atZone(sgt).toLocalDate()
        val log = mutableMapOf<String, Set<Prayer>>()
        val made = mutableMapOf<String, Set<Prayer>>()
        for (back in 1..days) {
            val key = end.minusDays(back.toLong()).toString()
            log[key] = when {
                back % 9 == 0 -> Prayer.obligatory.take(3).toSet()
                back % 13 == 0 -> Prayer.obligatory.take(4).toSet()
                else -> five
            }
            if (back % 5 == 0) made[key] = setOf(Prayer.obligatory.last())
        }
        log[end.toString()] = today
        copy(prayedLog = log, madeUpLog = made, excusedDays = setOf(end.minusDays(7).toString()))
    }

    private fun shoot(name: String, demo: DemoConfig, scrolls: Int = 0, short: Boolean = false, edit: (Preferences) -> Preferences = { it }) {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        val now = demo.now!!
        val prefs = edit(demo.preferences(now).let { history(now, 100, Prayer.obligatory.take(2).toSet())(it) })
        val s = AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), prefs, fixedNow = now, sideEffects = false, localeOverride = Locale("en", "AU"))
        Demo.seed(s, demo)
        compose.setContent {
            SkyTheme(s) {
                Box(Modifier.fillMaxSize()) {
                    LivingSkyBackground(s.skyNow)
                    TrackerSheetContent(s)
                }
            }
        }
        compose.waitForIdle()
        repeat(scrolls) {
            compose.onRoot().performTouchInput { if (short) swipeUp(startY = height * 0.8f, endY = height * 0.2f) else swipeUp(startY = height * 0.9f, endY = height * 0.1f) }
            compose.waitForIdle()
        }
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/$name.png")
    }

    private fun d(appearance: Appearance, now: Instant) = DemoConfig("home", TodayStyle.CENTRE, appearance, Tab.PRAYER, now)

    private val morning = DemoConfig.morning
    private val ramadan: Instant = ZonedDateTime.of(2027, 2, 22, 10, 20, 0, 0, sgt).toInstant()

    @Test fun tracker_top_dark() = shoot("20-tracker-dark", d(Appearance.DARK, morning))
    @Test fun tracker_top_light() = shoot("20b-tracker-light", d(Appearance.LIGHT, morning))
    @Test fun tracker_rugs_dark() = shoot("21-tracker-rugs-dark", d(Appearance.DARK, morning), scrolls = 1)
    @Test fun tracker_rugs_light() = shoot("21b-tracker-rugs-light", d(Appearance.LIGHT, morning), scrolls = 1)
    @Test fun tracker_month_dark() = shoot("22-tracker-month-dark", d(Appearance.DARK, morning), scrolls = 2)
    @Test fun tracker_paused() = shoot("23-tracker-rest-days", d(Appearance.DARK, morning)) { it.copy(trackerPausedSince = LocalDate.of(2026, 10, 24).toString()) }
    @Test fun tracker_ramadan_pick() = shoot("24-tracker-ramadan-pick", d(Appearance.DARK, ramadan), scrolls = 0)
    @Test fun tracker_ramadan_card() = shoot("24b-tracker-ramadan-card", d(Appearance.LIGHT, ramadan), scrolls = 2, short = true) { p ->
        p.copy(ramadanPicks = mapOf("1448" to "ramadan/city-of-light"))
    }
}
