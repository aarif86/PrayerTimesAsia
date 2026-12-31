package com.prayertimesasia.app.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.Shader
import android.os.SystemClock
import android.widget.RemoteViews
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.AndroidRemoteViews
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.ContentScale
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.prayertimesasia.app.MainActivity
import com.prayertimesasia.app.PrayerApp
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.theme.SkyColors
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.TodayStyle
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.time.Instant
import java.util.concurrent.atomic.AtomicBoolean

object WidgetUpdater {
    private val turn = Mutex()
    private val waiting = AtomicBoolean()

    /** Draws them all again, and finishes also when the screen that asked is closed at once. */
    fun refresh(context: Context): Job {
        val app = context.applicationContext
        return WidgetDraw.scope.launch {
            // Someone already waiting for a turn will draw the newest state, so a third has nothing to add.
            if (!waiting.compareAndSet(false, true)) return@launch turn.withLock { }
            turn.withLock {
                waiting.set(false)
                for (receiver in ALL) runCatching { WidgetDraw.drawAll(app, receiver) }
                runCatching { WatchSender.send(app) }
            }
        }
    }

    private val ALL = listOf(
        NextPrayerWidgetReceiver::class.java, DayStripWidgetReceiver::class.java, TimetableWidgetReceiver::class.java,
        NowNextWidgetReceiver::class.java, CurrentPrayerWidgetReceiver::class.java, DayBarWidgetReceiver::class.java,
        HijriCalendarWidgetReceiver::class.java,
    )
}

internal fun st(size: Int, weight: FontWeight = FontWeight.Normal, color: Color = Color.White) =
    TextStyle(color = ColorProvider(color), fontSize = size.sp, fontWeight = weight)

/** Tests only: draw the widgets from this demo state (and its fixed clock) instead of the app's. */
internal var widgetTestState: com.prayertimesasia.app.AppState? = null

internal fun model(context: Context, style: TodayStyle? = null, night: Boolean? = null): WidgetModel? {
    val state = widgetTestState ?: (context.applicationContext as? PrayerApp)?.state ?: return null
    // widgetResolver() still finds a place when the process was just started (a resize, a reboot)
    // and GPS has not answered yet, so the widget never flashes "set your location" by mistake.
    val r = state.widgetResolver()
    val dark = when (r.prefs.appearance) {
        com.prayertimesasia.core.Appearance.DARK -> true
        com.prayertimesasia.core.Appearance.LIGHT -> false
        else -> (context.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK) ==
            android.content.res.Configuration.UI_MODE_NIGHT_YES
    }
    return runCatching { WidgetModel.from(r, state.fixedNow ?: Instant.now(), style ?: r.prefs.todayStyle, night ?: dark) }.getOrNull()
}

/** The look's backdrop as a small bitmap the launcher stretches (a smooth gradient, or one flat colour for Colour Bands). */
internal fun skyBitmap(m: WidgetModel): Bitmap {
    val (top, bottom) = backdropColors(m)
    val w = 96
    val h = 160
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    val p = Paint(Paint.ANTI_ALIAS_FLAG)
    p.shader = LinearGradient(0f, 0f, 0f, h.toFloat(), top.toArgb(), bottom.toArgb(), Shader.TileMode.CLAMP)
    c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), p)
    if (m.style != TodayStyle.BANDS && m.style != TodayStyle.GOLD) {
        val sky = SkyColors.at(m.now, m.day)
        p.shader = RadialGradient(w / 2f, h * 1.1f, h * 0.75f, sky.glow.color.copy(alpha = if (m.dark) 0.2f else 0.12f).toArgb(), 0, Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, w.toFloat(), h.toFloat(), p)
    }
    return bmp
}

/** A live countdown the launcher ticks by itself (a RemoteViews Chronometer). */
@Composable
internal fun Countdown(context: Context, to: Instant, color: Color) {
    val rv = RemoteViews(context.packageName, R.layout.widget_countdown)
    val millis = (to.toEpochMilli() - System.currentTimeMillis()).coerceAtLeast(0)
    rv.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + millis, null, true)
    rv.setChronometerCountDown(R.id.countdown, true)
    rv.setTextColor(R.id.countdown, color.toArgb())
    AndroidRemoteViews(rv)
}

/** Only when the phone truly knows no place yet. Still a proper card, and a tap opens the app. */
@Composable
internal fun Empty() {
    val night = SkyColors.night.readable
    Box(
        GlanceModifier.fillMaxSize().appWidgetBackground().cornerRadius(22.dp)
            .background(ImageProvider(Bitmap.createBitmap(intArrayOf(night.top.color.toArgb(), night.bottom.color.toArgb()), 1, 2, Bitmap.Config.ARGB_8888)), ContentScale.FillBounds)
            .padding(14.dp).clickable(actionStartActivity<MainActivity>()),
        contentAlignment = Alignment.Center,
    ) {
        Text("Tap to open Prayer Times Asia and choose where you are.", style = st(13, FontWeight.Medium))
    }
}

// MARK: The main widgets (drawn in WidgetFace.kt)

/**
 * A main widget. Responsive sizes mean the launcher swaps between these layouts by itself while the widget
 * is dragged bigger or smaller, so a resize never waits on the app. Each layout is a little smaller than
 * the space it gets, so nothing is ever cut.
 */
abstract class MainWidget(sizes: Set<DpSize>) : GlanceAppWidget() {
    override val sizeMode = SizeMode.Responsive(sizes)

    @Composable
    internal abstract fun Content(context: Context, id: Int?)

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val number = runCatching { GlanceAppWidgetManager(context).getAppWidgetId(id) }.getOrNull()
        provideContent { Content(context, number) }
    }
}

/** Forgets a removed widget's choices. */
abstract class MainWidgetReceiver : WidgetReceiver() {
    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        WidgetChoices.forget(context, appWidgetIds)
    }
}

/** Next prayer: small, medium (wide) and large. */
class NextPrayerWidget : MainWidget(setOf(
    DpSize(110.dp, 110.dp), DpSize(150.dp, 150.dp), DpSize(250.dp, 110.dp), DpSize(290.dp, 135.dp), DpSize(335.dp, 155.dp),
    DpSize(250.dp, 250.dp), DpSize(290.dp, 300.dp), DpSize(335.dp, 350.dp),
)) {
    @Composable
    override fun Content(context: Context, id: Int?) = NextPrayerContent(context, id)
}

@Composable
internal fun NextPrayerContent(context: Context, id: Int? = null) {
    val show = WidgetChoices.of(context, id)
    val m = model(context, show.look) ?: return Empty()
    val size = LocalSize.current
    val face = if (size.width < 240.dp) WidgetSize.SMALL else if (size.height < 240.dp) WidgetSize.MEDIUM else WidgetSize.LARGE
    WidgetFace(context, m, face, size, show)
}

class NextPrayerWidgetReceiver : MainWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NextPrayerWidget()
}

/** Day strip: the six times in one straight row, under the prayer and its countdown. */
class DayStripWidget : MainWidget(setOf(
    DpSize(250.dp, 110.dp), DpSize(280.dp, 130.dp), DpSize(310.dp, 145.dp), DpSize(345.dp, 160.dp), DpSize(380.dp, 178.dp),
)) {
    @Composable
    override fun Content(context: Context, id: Int?) = DayStripContent(context, id)
}

@Composable
internal fun DayStripContent(context: Context, id: Int? = null) {
    val show = WidgetChoices.of(context, id)
    WidgetFace(context, model(context, show.look) ?: return Empty(), WidgetSize.STRIP, LocalSize.current, show)
}

class DayStripWidgetReceiver : MainWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = DayStripWidget()
}

/** Today's timetable: large, or the prayer over the six times when it is made small. */
class TimetableWidget : MainWidget(setOf(
    DpSize(180.dp, 180.dp), DpSize(250.dp, 180.dp), DpSize(250.dp, 250.dp), DpSize(290.dp, 300.dp), DpSize(335.dp, 350.dp),
)) {
    @Composable
    override fun Content(context: Context, id: Int?) = TimetableContent(context, id)
}

@Composable
internal fun TimetableContent(context: Context, id: Int? = null) {
    val show = WidgetChoices.of(context, id)
    val m = model(context, show.look) ?: return Empty()
    val size = LocalSize.current
    val face = if (size.width < 240.dp) WidgetSize.NARROW else if (size.height < 240.dp) WidgetSize.MEDIUM else WidgetSize.LARGE
    WidgetFace(context, m, face, size, show)
}

class TimetableWidgetReceiver : MainWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = TimetableWidget()
}
