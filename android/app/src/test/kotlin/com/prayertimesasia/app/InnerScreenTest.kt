package com.prayertimesasia.app

import android.content.Context
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.widthIn
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.github.takahirom.roborazzi.captureRoboImage
import com.prayertimesasia.app.data.Directories
import com.prayertimesasia.app.data.OfficialRepository
import com.prayertimesasia.app.ui.PrayerTimesRoot
import com.prayertimesasia.app.ui.SkyTheme
import com.prayertimesasia.app.ui.theme.LivingSkyBackground
import com.prayertimesasia.app.ui.today.TrackerSheetContent
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.TodayStyle
import org.junit.After
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.util.Locale

/**
 * Pictures only (no pass or fail on looks) of the INNER screen of a Galaxy Z Fold (673 x 841 dp) and a Pixel Fold
 * (841 x 701 dp): every tab, the five looks in light and dark, the tracker, and big text. Files are named
 * inner-<screen>-<what>.png and land with the other Roborazzi pictures. The tracker sheet is drawn the way the
 * bottom sheet shows it on a wide screen (centred, at most 640dp wide).
 */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
abstract class InnerScreenBase(private val screen: String, private val fontScale: Float = 1f) {
    @get:Rule
    val compose = createComposeRule()

    @After fun normalFont() = RuntimeEnvironment.setFontScale(1f)

    private fun state(demo: DemoConfig): AppState {
        if (fontScale != 1f) RuntimeEnvironment.setFontScale(fontScale)
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        val s = AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), demo.preferences(demo.now ?: DemoConfig.night),
            fixedNow = demo.now, sideEffects = false, localeOverride = Locale("en", "AU"))
        Demo.seed(s, demo)
        return s
    }

    private fun shoot(name: String, demo: DemoConfig) {
        val s = state(demo)
        compose.setContent { PrayerTimesRoot(s) }
        compose.waitForIdle()
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/inner-$screen-$name.png")
    }

    private fun tracker(name: String, appearance: Appearance) {
        val s = state(DemoConfig(style = TodayStyle.CENTRE, appearance = appearance, tab = Tab.PRAYER, now = DemoConfig.morning))
        compose.setContent {
            SkyTheme(s) {
                Box(Modifier.fillMaxSize()) {
                    LivingSkyBackground(s.skyNow)
                    Box(Modifier.align(Alignment.BottomCenter).widthIn(max = 640.dp)) { TrackerSheetContent(s) }
                }
            }
        }
        compose.waitForIdle()
        compose.onRoot().captureRoboImage("build/outputs/roborazzi/inner-$screen-$name.png")
    }

    private fun look(style: TodayStyle, a: Appearance, tab: Tab = Tab.PRAYER) =
        DemoConfig(style = style, appearance = a, tab = tab, now = if (a == Appearance.DARK) DemoConfig.night else DemoConfig.morning)

    // the five looks, Prayer tab
    @Test fun centre_dark() = shoot("look-centre-dark", look(TodayStyle.CENTRE, Appearance.DARK))
    @Test fun centre_light() = shoot("look-centre-light", look(TodayStyle.CENTRE, Appearance.LIGHT))
    @Test fun sunpath_dark() = shoot("look-sunpath-dark", look(TodayStyle.SUN_PATH, Appearance.DARK))
    @Test fun sunpath_light() = shoot("look-sunpath-light", look(TodayStyle.SUN_PATH, Appearance.LIGHT))
    @Test fun bands_dark() = shoot("look-bands-dark", look(TodayStyle.BANDS, Appearance.DARK))
    @Test fun bands_light() = shoot("look-bands-light", look(TodayStyle.BANDS, Appearance.LIGHT))
    @Test fun simple_dark() = shoot("look-simple-dark", look(TodayStyle.SIMPLE, Appearance.DARK))
    @Test fun simple_light() = shoot("look-simple-light", look(TodayStyle.SIMPLE, Appearance.LIGHT))
    @Test fun gold_dark() = shoot("look-gold-dark", look(TodayStyle.GOLD, Appearance.DARK))
    @Test fun gold_light() = shoot("look-gold-light", look(TodayStyle.GOLD, Appearance.LIGHT))

    // the other tabs, in the default look and in Colour Bands (a flat page)
    @Test fun falak_dark() = shoot("falak-dark", look(TodayStyle.CENTRE, Appearance.DARK, Tab.FALAK))
    @Test fun falak_light() = shoot("falak-light", look(TodayStyle.CENTRE, Appearance.LIGHT, Tab.FALAK))
    @Test fun falak_bands() = shoot("falak-bands-light", look(TodayStyle.BANDS, Appearance.LIGHT, Tab.FALAK))
    @Test fun masjid_dark() = shoot("masjid-dark", look(TodayStyle.CENTRE, Appearance.DARK, Tab.MASJID))
    @Test fun masjid_light() = shoot("masjid-light", look(TodayStyle.CENTRE, Appearance.LIGHT, Tab.MASJID))
    @Test fun masjid_bands() = shoot("masjid-bands-light", look(TodayStyle.BANDS, Appearance.LIGHT, Tab.MASJID))
    @Test fun qibla_light() = shoot("qibla-light", look(TodayStyle.CENTRE, Appearance.LIGHT, Tab.QIBLA))
    @Test fun settings_light() = shoot("settings-light", look(TodayStyle.CENTRE, Appearance.LIGHT, Tab.SETTINGS))

    @Test fun tracker_dark() = tracker("tracker-dark", Appearance.DARK)
    @Test fun tracker_light() = tracker("tracker-light", Appearance.LIGHT)
}

// Galaxy Z Fold inner screen, Pixel Fold inner screen, and the Fold with the biggest text.
@Config(sdk = [34], qualifiers = "w673dp-h841dp-xxhdpi") class InnerFold : InnerScreenBase("fold")
@Config(sdk = [34], qualifiers = "w841dp-h701dp-xxhdpi") class InnerPixelFold : InnerScreenBase("pixelfold")
@Config(sdk = [34], qualifiers = "w673dp-h841dp-xxhdpi") class InnerFoldBigText : InnerScreenBase("fold-bigtext", 2f)
