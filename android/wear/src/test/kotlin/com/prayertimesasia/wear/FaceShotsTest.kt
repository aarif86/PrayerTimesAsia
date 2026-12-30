package com.prayertimesasia.wear

import android.content.Context
import android.graphics.Bitmap
import android.widget.FrameLayout
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.wear.protolayout.DeviceParametersBuilders
import androidx.wear.tiles.renderer.TileRenderer
import com.github.takahirom.roborazzi.captureRoboImage
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.util.concurrent.TimeUnit

/** Pictures of the watch's main page, times list and Tile. Run :wear:recordRoborazziDebug, then look in build/watch-shots. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w227dp-h400dp-round-xhdpi")
class FaceShotsTest {
    @get:Rule val rule = createComposeRule()
    private val ctx get() = ApplicationProvider.getApplicationContext<Context>()
    private val looks = listOf("centre", "sunpath", "bands", "simple", "gold")

    private fun e(p: String, name: String, h: Int, m: Int, day: Int) =
        WatchSnapshot.Entry(p, name, day * 86400L + h * 3600L + m * 60L, "${(h + 11) % 12 + 1}:%02d ${if (h < 12) "AM" else "PM"}".format(m))

    private fun snap(style: String, names: List<String> = listOf("Subuh", "Syuruk", "Zohor", "Asar", "Maghrib", "Isyak")) = WatchSnapshot(
        place = "Singapore", style = style, zone = "UTC",
        entries = (0..2).flatMap { d ->
            listOf(
                e("fajr", names[0], 5, 43, d), e("sunrise", names[1], 7, 6, d), e("dhuhr", names[2], 13, 9, d),
                e("asr", names[3], 16, 33, d), e("maghrib", names[4], 19, 10, d), e("isha", names[5], 20, 24, d),
            )
        },
    )

    private fun at(h: Int, m: Int) = 86400L + h * 3600L + m * 60L

    private var page = androidx.compose.runtime.mutableStateOf<@Composable () -> Unit>({})
    private var started = false

    private fun shot(name: String, rtl: Boolean = false, font: Float = 1f, content: @Composable () -> Unit) {
        page.value = {
            val d = LocalDensity.current
            CompositionLocalProvider(
                LocalLayoutDirection provides if (rtl) LayoutDirection.Rtl else LayoutDirection.Ltr,
                LocalDensity provides Density(d.density, font),
            ) { Box(Modifier.requiredSize(LocalConfiguration.current.screenWidthDp.dp).testTag("watch")) { content() } }
        }
        if (!started) { started = true; rule.setContent { page.value() } }
        rule.waitForIdle()
        rule.onNodeWithTag("watch").captureRoboImage("build/watch-shots/$name.png")
    }

    private fun main(name: String, s: WatchSnapshot, now: Long, rtl: Boolean = false, font: Float = 1f) =
        shot(name, rtl, font) { RingPage(s, Lead.of(s, now)!!, lookOf(s.style), now) }

    private fun cases(prefix: String) {
        val fast = listOf(1, 2).map { WatchSnapshot.Fast(it * 86400L + 5 * 3600 + 33 * 60, it * 86400L + 19 * 3600 + 10 * 60) }
        for (l in looks) {
            main("$prefix-main-$l", snap(l), at(17, 36))
            main("$prefix-midnight-$l", snap(l), at(1, 30))
            main("$prefix-next-$l", snap(l), at(10, 53))
            main("$prefix-iftar-$l", snap(l).copy(fasts = fast, wordBerbuka = "Iftar"), at(16, 35))
            main("$prefix-imsak-$l", snap(l).copy(fasts = fast, wordImsak = "Imsak"), at(21, 5))
            main("$prefix-bigtext-$l", snap(l), at(19, 40), font = 1.3f)
            main(
                "$prefix-arabic-$l",
                snap(l, listOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")).copy(labelTimeLeft = "بقي {time}", unitH = "س", unitM = "د"),
                at(17, 36), rtl = true,
            )
            shot("$prefix-list-$l") { ListPage(snap(l), Lead.of(snap(l), at(17, 36))!!, lookOf(l), at(17, 36)) {} }
        }
    }

    @Test fun largeWatch() {
        cases("large")
        // London in midsummer, 16 and a half hours of sun, and London in December.
        fun day(vararg t: Pair<Int, Int>) = snap("sunpath").copy(entries = (0..2).flatMap { d ->
            t.mapIndexed { i, (h, m) -> e(listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")[i], "Zuhr", h, m, d) } })
        main("large-summer", day(2 to 45, 4 to 45, 13 to 5, 17 to 25, 21 to 20, 22 to 50), at(14, 0))
        main("large-winter", day(6 to 5, 8 to 4, 12 to 0, 13 to 40, 15 to 53, 17 to 40), at(13, 0))
    }

    /** The words come from the phone, so the phone app's language sets the direction, not the watch's. */
    @Test fun directionFollowsThePhoneApp() {
        assertTrue(snap("bands").copy(rtl = true).runsRightToLeft(ctx))
        assertEquals(false, snap("bands").runsRightToLeft(ctx))
    }

    @Config(sdk = [34], qualifiers = "w192dp-h400dp-round-xhdpi")
    @Test fun smallWatch() = cases("small")

    @Test fun tile() {
        val device = DeviceParametersBuilders.DeviceParameters.Builder().setScreenWidthDp(227).setScreenHeightDp(227).setScreenDensity(2f)
            .setFontScale(1f).setScreenShape(DeviceParametersBuilders.SCREEN_SHAPE_ROUND).setDevicePlatform(DeviceParametersBuilders.DEVICE_PLATFORM_WEAR_OS).build()
        for (l in looks) {
            val s = snap(l)
            val now = at(17, 36)
            val parent = FrameLayout(ctx)
            val res = NextPrayerTile.resources(ctx, s, now, "1", device)
            assertEquals("1", res.version)
            val renderer = TileRenderer(ctx, { it.run() }) { }
            val done = renderer.inflateAsync(NextPrayerTile.layout(ctx, s, now, device).let { androidx.wear.protolayout.LayoutElementBuilders.Layout.fromLayoutElement(it) }, res, parent)
            org.robolectric.shadows.ShadowLooper.idleMainLooper()
            done.get(10, TimeUnit.SECONDS)
            assertTrue(parent.childCount > 0)
            val spec = android.view.View.MeasureSpec.makeMeasureSpec(454, android.view.View.MeasureSpec.EXACTLY)
            parent.measure(spec, spec); parent.layout(0, 0, 454, 454)
            val bmp = Bitmap.createBitmap(454, 454, Bitmap.Config.ARGB_8888)
            parent.draw(android.graphics.Canvas(bmp))
            bmp.captureRoboImage("build/watch-shots/tile-$l.png")
        }
        // Nothing yet: words only, no crash.
        NextPrayerTile.layout(ctx, null, 0, device)
        NextPrayerTile.resources(ctx, null, 0, "2", device)
    }
}
