package com.prayertimesasia.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.FrameLayout
import androidx.compose.runtime.Composable
import androidx.glance.GlanceId
import androidx.glance.appwidget.AppWidgetId
import androidx.glance.ExperimentalGlanceApi
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.runComposition
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.prayertimesasia.app.data.Directories
import com.prayertimesasia.app.data.OfficialRepository
import com.prayertimesasia.app.widget.NextPrayerContent
import com.prayertimesasia.app.widget.TimetableContent
import com.prayertimesasia.app.widget.DayStripContent
import com.prayertimesasia.app.widget.WidgetChoices
import com.prayertimesasia.app.widget.WidgetFace
import com.prayertimesasia.app.widget.WidgetModel
import com.prayertimesasia.app.widget.WidgetNow
import com.prayertimesasia.app.widget.WidgetShow
import com.prayertimesasia.app.widget.WidgetSize
import com.prayertimesasia.app.widget.widgetTestState
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.Preferences
import com.prayertimesasia.core.SeasonPreview
import com.prayertimesasia.core.TodayStyle
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import com.prayertimesasia.app.widget.DayStripWidget
import com.prayertimesasia.app.widget.NextPrayerWidget
import com.prayertimesasia.app.widget.TimetableWidget
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.Instant
import java.util.Locale

/**
 * The real home screen widgets (not the in-app preview), drawn by Glance and inflated
 * from their RemoteViews, in each look, by night and by day, at the sizes a phone offers.
 * Images land in app/build/outputs/roborazzi (names start with "w-").
 */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class WidgetTest {
    private val night = DemoConfig.night

    @After fun clear() { widgetTestState = null }

    private fun state(demo: DemoConfig): AppState {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        return AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), demo.preferences(demo.now ?: night),
            fixedNow = demo.now, sideEffects = false, localeOverride = Locale("en", "AU"))
    }

    @OptIn(ExperimentalGlanceApi::class)
    private fun shoot(name: String, demo: DemoConfig, w: Int, h: Int, content: @Composable (Context) -> Unit) {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        widgetTestState = state(demo)
        val widget = object : GlanceAppWidget() {
            override val sizeMode = SizeMode.Exact
            override suspend fun provideGlance(context: Context, id: GlanceId) {
                provideContent { content(context) }
            }
        }
        val options = Bundle().apply {
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, w)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, w)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, h)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, h)
        }
        val rv = runBlocking { widget.runComposition(ctx, AppWidgetId(1), options).first() }
        val d = ctx.resources.displayMetrics.density
        val pad = (16 * d).toInt()
        val host = FrameLayout(ctx).apply { layoutDirection = ctx.resources.configuration.layoutDirection; setBackgroundColor(Color.rgb(0x1F, 0x8A, 0x8F)); setPadding(pad, pad, pad, pad) }
        val view = rv.apply(ctx, host)
        showCountdowns(view)
        host.addView(view)
        host.measure(View.MeasureSpec.makeMeasureSpec((w * d).toInt() + 2 * pad, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec((h * d).toInt() + 2 * pad, View.MeasureSpec.EXACTLY))
        host.layout(0, 0, host.measuredWidth, host.measuredHeight)
        val bmp = android.graphics.Bitmap.createBitmap(host.measuredWidth, host.measuredHeight, android.graphics.Bitmap.Config.ARGB_8888)
        // The phone rounds a widget's corners itself; a plain drawing does not, so cut them here.
        val canvas = android.graphics.Canvas(bmp)
        canvas.drawColor(Color.rgb(0x1F, 0x8A, 0x8F))
        canvas.clipPath(android.graphics.Path().apply {
            addRoundRect(pad.toFloat(), pad.toFloat(), pad + w * d, pad + h * d, 24 * d, 24 * d, android.graphics.Path.Direction.CW)
        })
        host.draw(canvas)
        val file = java.io.File("build/outputs/roborazzi/w-$name.png").also { it.parentFile?.mkdirs() }
        file.outputStream().use { bmp.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
    }

    /** A Chronometer only ticks once it is on screen; write what it would show so the pictures are true to life. */
    private fun showCountdowns(v: View) {
        if (v is android.widget.Chronometer) {
            v.text = "0:41:12"
        } else if (v is android.view.ViewGroup) {
            for (i in 0 until v.childCount) showCountdowns(v.getChildAt(i))
        }
    }

    private fun d(style: TodayStyle, now: java.time.Instant, appearance: Appearance = Appearance.DARK) =
        DemoConfig("home", style, appearance, Tab.PRAYER, now)

    private val afternoon = Instant.parse("2026-12-30T09:36:00Z") // 5:36 pm in Singapore, Asar open

    /** One widget in the five looks, by day in light and by night in dark. */
    private fun looks(name: String, w: Int, h: Int, show: WidgetShow = WidgetShow(), content: @Composable (Context) -> Unit) {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        WidgetChoices.setAll(ctx, show.place, show.dates)
        TodayStyle.looks.forEach { st ->
            val n = st.name.lowercase()
            shoot("$name-$n-day", d(st, afternoon, Appearance.LIGHT), w, h, content)
            shoot("$name-$n-night", d(st, night), w, h, content)
        }
        WidgetChoices.setAll(ctx, place = true, dates = true)
    }

    @Test fun next_small() = looks("small", 158, 158) { NextPrayerContent(it) }
    @Test fun next_small_no_place() = looks("small-clean", 158, 158, WidgetShow(place = false)) { NextPrayerContent(it) }
    @Test fun next_small_tiny() = looks("small-tiny", 110, 110) { NextPrayerContent(it) }
    @Test fun next_medium() = looks("medium", 338, 158) { NextPrayerContent(it) }
    @Test fun next_medium_no_place() = looks("medium-clean", 338, 158, WidgetShow(place = false)) { NextPrayerContent(it) }
    @Test fun next_medium_tiny() = looks("medium-tiny", 250, 110) { NextPrayerContent(it) }
    @Test fun next_large() = looks("large", 338, 354) { NextPrayerContent(it) }
    @Test fun next_large_no_dates() = looks("large-clean", 338, 354, WidgetShow(dates = false)) { NextPrayerContent(it) }
    @Test fun strip() = looks("strip", 338, 158) { DayStripContent(it) }
    @Test fun strip_no_dates() = looks("strip-nodates", 338, 158, WidgetShow(dates = false)) { DayStripContent(it) }
    @Test fun strip_clean() = looks("strip-clean", 338, 158, WidgetShow(place = false, dates = false)) { DayStripContent(it) }
    @Test fun strip_tiny() = looks("strip-tiny", 250, 110) { DayStripContent(it) }
    @Test fun timetable_normal() = looks("timetable-normal", 280, 280) { TimetableContent(it) }
    @Test fun timetable_narrow() = looks("timetable-narrow", 180, 180) { TimetableContent(it) }

    // Arabic: the times run from the right, and the sun with them.
    @Test @Config(qualifiers = "ar-ldrtl-w393dp-h852dp-xxhdpi")
    fun strip_arabic() = looks("strip-arabic", 338, 158) { DayStripContent(it) }

    // A long place name, and a long wait.
    @Test fun long_place() {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        TodayStyle.looks.forEach { st ->
            for (dates in listOf(true, false)) {
                WidgetChoices.setAll(ctx, dates = dates)
                val m = WidgetModel.from(state(d(st, night)).resolver, night, st)!!.copy(placeName = "Bandar Seri Iskandar, Perak Tengah")
                shoot("long-${st.name.lowercase()}-${if (dates) "day" else "night"}", d(st, night), 338, 158) {
                    WidgetFace(it, m, WidgetSize.STRIP, androidx.glance.LocalSize.current, WidgetShow(st, dates = dates))
                }
            }
        }
        WidgetChoices.setAll(ctx, place = true, dates = true)
    }

    // Ramadan counts to Berbuka by day; after midnight Isyak is still open.
    @Test fun ramadan_and_midnight() {
        TodayStyle.looks.forEach { st ->
            val n = st.name.lowercase()
            shoot("ramadan-$n", d(st, afternoon).copy(season = SeasonPreview.RAMADAN), 338, 158) { DayStripContent(it) }
            shoot("midnight-$n", d(st, Instant.parse("2026-12-29T17:00:00Z")), 338, 158) { DayStripContent(it) }
        }
    }

    // The pictures the launcher's widget picker shows (copied into res/drawable-nodpi).
    @Test fun picker_previews() {
        shoot("preview-next", d(TodayStyle.CENTRE, night), 160, 160) { NextPrayerContent(it) }
        shoot("preview-day-strip", d(TodayStyle.CENTRE, night), 338, 158) { DayStripContent(it) }
        shoot("preview-timetable", d(TodayStyle.BANDS, night), 320, 320) { TimetableContent(it) }
    }

    // Android refuses a widget whose pictures take more than one and a half screens of memory, all its sizes together.
    @OptIn(ExperimentalGlanceApi::class)
    @Test fun allSizesTogetherStayWellUnderTheMemoryLimit() {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        val screen = ctx.resources.displayMetrics
        val limit = 1.5 * screen.widthPixels * screen.heightPixels * 4
        TodayStyle.looks.forEach { st ->
            widgetTestState = state(d(st, night))
            listOf(NextPrayerWidget(), DayStripWidget(), TimetableWidget()).forEach { widget ->
                val rv = runBlocking { widget.runComposition(ctx, AppWidgetId(1), Bundle()).first() }
                val used = android.widget.RemoteViews::class.java.getMethod("estimateMemoryUsage").invoke(rv) as Int
                println("MEMORY ${st.name} ${widget.javaClass.simpleName} ${used / 1024} KB of ${(limit / 1024).toInt()} KB")
                assertTrue("${st.name} ${widget.javaClass.simpleName} $used", used < limit * 0.6)
            }
        }
    }

    // What the widgets say: the same cases as the iPhone's WidgetNowTests.
    private fun model(now: String, season: SeasonPreview = SeasonPreview.OFF): WidgetModel {
        val at = Instant.parse(now)
        return WidgetModel.from(state(d(TodayStyle.CENTRE, at).copy(season = season)).resolver, at)!!
    }

    @Test fun anOpenPrayerCountsWhatIsLeft() {
        val m = model("2026-12-30T09:36:00Z")
        val w = WidgetNow.of(m)!!
        assertEquals(Prayer.ASR, w.prayer)
        assertEquals(m.day.time(Prayer.MAGHRIB), w.until)
        assertEquals(false, w.isNext)
        assertEquals(listOf(Prayer.FAJR, Prayer.SUNRISE, Prayer.DHUHR), Prayer.all.filter { w.isPast(it, m) })
    }

    @Test fun afterSyurukTheNextPrayerLeads() {
        val w = WidgetNow.of(model("2026-12-30T02:53:00Z"))!!
        assertEquals(Prayer.DHUHR, w.prayer)
        assertEquals(true, w.isNext)
    }

    @Test fun afterMidnightIsyakIsStillOpenAndNothingIsDimmed() {
        val m = model("2026-12-29T17:00:00Z")
        val w = WidgetNow.of(m)!!
        assertEquals(Prayer.ISHA, w.prayer)
        assertEquals(m.day.time(Prayer.FAJR), w.until)
        assertEquals(false, w.isNext)
        assertEquals(emptyList<Prayer>(), Prayer.all.filter { w.isPast(it, m) })
    }

    @Test fun ramadanLightsWhatItCountsTo() {
        val day = model("2026-12-30T06:00:00Z", SeasonPreview.RAMADAN)
        assertEquals(Prayer.MAGHRIB, WidgetNow.of(day)!!.prayer)
        assertEquals(day.fast!!.label, WidgetNow.of(day)!!.name)
        val late = model("2026-12-30T13:00:00Z", SeasonPreview.RAMADAN)
        assertEquals(Prayer.FAJR, WidgetNow.of(late)!!.prayer)
        assertEquals(late.fast!!.at, WidgetNow.of(late)!!.until)
    }

    /** The day before Ramadan (7 Feb 2027 for MUIS): the prayers as always, and Imsak only once Isyak has begun. */
    @Test fun theDayBeforeRamadanKeepsItsPrayers() {
        val night = model("2027-02-06T18:00:00Z")   // 2:00 am on the 7th
        assertEquals(night.day.time(Prayer.FAJR), WidgetNow.of(night)!!.until)
        val noon = model("2027-02-07T06:00:00Z")
        assertEquals(Prayer.DHUHR, WidgetNow.of(noon)!!.prayer)
        assertEquals(noon.day.time(Prayer.ASR), WidgetNow.of(noon)!!.until)
        assertEquals(Prayer.MAGHRIB, WidgetNow.of(model("2027-02-07T11:40:00Z"))!!.prayer)
        val late = model("2027-02-07T13:30:00Z")
        assertEquals(Prayer.FAJR, WidgetNow.of(late)!!.prayer)
        assertEquals(late.fast!!.at, WidgetNow.of(late)!!.until)
        assertEquals(Prayer.MAGHRIB, WidgetNow.of(model("2027-02-08T06:00:00Z"))!!.prayer)
    }

    @Test fun aWidgetKeepsItsOwnChoicesUntilSettingsChangesThemAll() {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        WidgetChoices.setAll(ctx, place = true, dates = true)
        WidgetChoices.set(ctx, 7, WidgetShow(TodayStyle.GOLD, place = false, dates = false))
        assertEquals(WidgetShow(TodayStyle.GOLD, place = false, dates = false), WidgetChoices.of(ctx, 7))
        assertEquals(WidgetShow(), WidgetChoices.of(ctx, 8))
        WidgetChoices.setAll(ctx, dates = true)
        assertEquals(WidgetShow(TodayStyle.GOLD, place = false, dates = true), WidgetChoices.of(ctx, 7))
        WidgetChoices.forget(ctx, intArrayOf(7))
        assertEquals(WidgetShow(), WidgetChoices.of(ctx, 7))
    }

    // The cause of "Open Prayer Times Asia to set your location" on a resize: a freshly started
    // process has no live GPS place, so the widget must fall back to home instead of giving up.
    @Test fun widgetFindsAPlaceBeforeGpsAnswers() {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        val demo = DemoConfig()
        val home = demo.pasirRis
        val s = AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), Preferences(useGPS = true, home = home),
            sideEffects = false, localeOverride = Locale("en", "AU"))
        assertEquals(null, s.resolver.activePlace)
        assertEquals("Pasir Ris", s.widgetResolver().activePlace?.name)
    }

    // The watch had no countdown between midnight and Subuh: the phone sent days 0 to 6 only, so no
    // time was at or before "now" and the watch could not tell that Isyak was still open.
    @Test fun watchSnapshotReachesBackToYesterdayForTheHoursBeforeSubuh() {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        val s = AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), Preferences(useGPS = true, home = DemoConfig().pasirRis),
            sideEffects = false, localeOverride = Locale("en", "AU"))
        val now = Instant.parse("2026-12-14T18:30:00Z") // 2:30 AM in Singapore, before Subuh
        val json = com.prayertimesasia.app.widget.WatchSender.snapshotJson(
            s.widgetResolver(), now, com.prayertimesasia.app.widget.WatchSender.Words("Next", "left", "until {name}", "h", "m"),
        )!!
        val times = kotlinx.serialization.json.Json.parseToJsonElement(json).let { it as kotlinx.serialization.json.JsonObject }
            .getValue("entries").let { it as kotlinx.serialization.json.JsonArray }
            .map { ((it as kotlinx.serialization.json.JsonObject).getValue("t") as kotlinx.serialization.json.JsonPrimitive).content.toLong() }
        assertTrue("a time at or before now, so the watch knows Isyak is open", times.any { it <= now.epochSecond })
        assertTrue("a time after now", times.any { it > now.epochSecond })
        assertTrue("no fasts outside Ramadan", "\"fasts\":[]" in json)
        assertTrue("\"zone\":\"Asia/Singapore\"" in json)
    }

    @Test fun watchSnapshotCarriesTheFastsAndTheirWordsInRamadan() {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        val s = AppState(ctx, null, OfficialRepository(ctx), Directories(ctx), Preferences(useGPS = true, home = DemoConfig().pasirRis),
            sideEffects = false, localeOverride = Locale("en", "AU"))
        // 7 February 2027, the day before MUIS's 1 Ramadan 1448.
        val json = com.prayertimesasia.app.widget.WatchSender.snapshotJson(
            s.widgetResolver(), Instant.parse("2027-02-07T04:00:00Z"),
            com.prayertimesasia.app.widget.WatchSender.Words("Next", "left", "until {name}", "h", "m", rtl = true),
        )!!
        assertEquals("8 to 13 February", 6, Regex("\"berbuka\":").findAll(json).count())
        assertTrue("\"wordBerbuka\":\"Iftar\"" in json)
        assertTrue("\"rtl\":true" in json)
    }
}
