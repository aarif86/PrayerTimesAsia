package com.prayertimesasia.app.alarms

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.prayertimesasia.app.MainActivity
import com.prayertimesasia.app.R
import com.prayertimesasia.app.data.Directories
import com.prayertimesasia.app.data.Http
import com.prayertimesasia.app.ui.components.word
import com.prayertimesasia.core.CalendarDataset
import com.prayertimesasia.core.HijriEvent
import com.prayertimesasia.core.MoonSighting
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.ZonedDateTime
import java.time.format.DateTimeFormatter
import kotlin.math.cos
import kotlin.math.sin

/**
 * The moon sighting card on Android. There is no lock screen card like Apple's, so it is a branded
 * notification with a big picture of the greeting. On the sighting evening the Prayer screen offers
 * "Tell me when it is announced". After a tap, a quiet check runs every 10 minutes until the person's
 * authority has announced (tools/moon_watch.py writes the date into data/calendar.json), then one
 * notification goes out and the checks stop. Nothing about the person leaves the phone.
 */
object MoonWatch {
    private const val PREFS = "moonwatch"
    private const val CHANNEL = "moon-sighting"
    private const val EVERY_MS = 10 * 60_000L

    fun isHandled(context: Context, invite: MoonSighting.Invite): Boolean =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(invite.key, false)

    fun markHandled(context: Context, invite: MoonSighting.Invite) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(invite.key, true).apply()
    }

    /** Starts following: remembers what to wait for and sets the first check. */
    fun follow(context: Context, invite: MoonSighting.Invite) {
        markHandled(context, invite)
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("authority", invite.authority)
            .putString("event", invite.event.raw)
            .putInt("year", invite.hijriYear)
            .putString("firstDay", invite.firstDay.toString())
            .apply()
        schedule(context, 60_000L)
    }

    /** After a restart or an app update the waiting alarm is gone: set the check again if the person is still waiting. */
    fun resume(context: Context) {
        if (context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("authority", null) != null) schedule(context, 60_000L)
    }

    private fun schedule(context: Context, delayMs: Long) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager? ?: return
        val pi = PendingIntent.getBroadcast(context, 7311, Intent(context, MoonReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        // Not exact: a few minutes either way does not matter, and it needs no special permission.
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + delayMs, pi)
    }

    private fun stop(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .remove("authority").remove("event").remove("year").remove("firstDay").apply()
    }

    /** One check: ask for the latest calendar, post the greeting if the authority has announced. */
    fun check(context: Context) {
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val authority = sp.getString("authority", null) ?: return
        val event = HijriEvent.entries.firstOrNull { it.raw == sp.getString("event", null) } ?: return
        val year = sp.getInt("year", 0)
        val firstDay = runCatching { LocalDate.parse(sp.getString("firstDay", "")) }.getOrNull() ?: return stop(context)
        val calendar = runCatching { CalendarDataset.decode(Http.get(Directories.CALENDAR_URL, 20_000)) }.getOrNull()
        val found = calendar?.let { MoonSighting.announced(it, authority, event, year) }
        if (found != null) {
            post(context, authority, event, found.date)
            stop(context)
            return
        }
        // Give up at 6 am the day before the first day (the greeting would be wrong after that).
        val end = firstDay.minusDays(1).atTime(6, 0).atZone(ZonedDateTime.now().zone)
        if (ZonedDateTime.now().isAfter(end)) stop(context) else schedule(context, EVERY_MS)
    }

    private fun post(context: Context, authority: String, event: HijriEvent, isoDate: String) {
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, "Ramadan and Hari Raya announcements", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "One greeting when your authority announces the first day of Ramadan or Hari Raya."
            })
        }
        val ramadan = event == HijriEvent.RAMADAN
        val label = context.word(R.string.moon_announcedBy, "authority" to MoonSighting.displayName(authority))
        val title = context.word(if (ramadan) R.string.moon_ramadanTitle else R.string.moon_rayaTitle)
        val date = runCatching {
            LocalDate.parse(isoDate).format(DateTimeFormatter.ofPattern("EEEE d MMMM", context.resources.configuration.locales[0]))
        }.getOrNull()
        val body = if (date != null) context.word(if (ramadan) R.string.moon_ramadanBody else R.string.moon_rayaBody, "date" to date)
        else context.word(if (ramadan) R.string.moon_ramadanAlert else R.string.moon_rayaAlert)
        val open = PendingIntent.getActivity(context, 7312, Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val picture = MoonArt.card(label, title, body, stars = if (ramadan) 3 else 5)
        val n = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_prayer)
            .setColor(0xFFE2B65A.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigPictureStyle().bigPicture(picture).setSummaryText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()
        runCatching { NotificationManagerCompat.from(context).notify(7313, n) }   // a missing permission just means no card
    }
}

class MoonReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try { MoonWatch.check(context.applicationContext) } finally { pending.finish() }
        }
    }
}

/** The greeting picture in our colours: navy to indigo, a gold border, one clean gold moon and rounded stars. */
object MoonArt {
    private const val W = 960
    private const val H = 420
    private val gold = 0xFFE2B65A.toInt()

    fun card(label: String, title: String, body: String, stars: Int): Bitmap {
        val bmp = Bitmap.createBitmap(W, H, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val box = RectF(6f, 6f, W - 6f, H - 6f)
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, W.toFloat(), H.toFloat(), 0xFF3A3480.toInt(), 0xFF151A45.toInt(), Shader.TileMode.CLAMP)
        }
        c.drawRoundRect(box, 60f, 60f, bg)
        c.drawRoundRect(box, 60f, 60f, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE; strokeWidth = 7f; color = gold
        })
        moon(c, 150f, H / 2f, 90f, stars)
        val x = 300
        val width = W - x - 50
        c.save(); c.translate(x.toFloat(), 70f)
        c.save(); text(c, label.uppercase(), width, 28f, gold, true); c.restore()
        c.translate(0f, 48f)
        val h1 = text(c, title, width, 50f, 0xFFEEF0FA.toInt(), true)
        c.translate(0f, h1 + 12f)
        text(c, body, width, 32f, 0xFFD5DBF5.toInt(), false)
        c.restore()
        return bmp
    }

    private fun text(c: Canvas, s: String, width: Int, size: Float, color: Int, bold: Boolean): Float {
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color; textSize = size; typeface = if (bold) Typeface.create(Typeface.DEFAULT, Typeface.BOLD) else Typeface.DEFAULT
        }
        val layout = StaticLayout.Builder.obtain(s, 0, s.length, paint, width).setAlignment(Layout.Alignment.ALIGN_NORMAL).build()
        layout.draw(c)
        return layout.height.toFloat()
    }

    /** A crescent: a gold disc with a second disc cut out of it. */
    fun moon(c: Canvas, cx: Float, cy: Float, r: Float, stars: Int) {
        val disc = Path().apply { addCircle(cx - r * 0.1f, cy + r * 0.05f, r, Path.Direction.CW) }
        val cut = Path().apply { addCircle(cx + r * 0.32f, cy - r * 0.22f, r * 0.86f, Path.Direction.CW) }
        disc.op(cut, Path.Op.DIFFERENCE)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = gold }
        c.drawPath(disc, paint)
        val spots = listOf(Triple(cx + r * 0.75f, cy - r * 0.62f, r * 0.34f), Triple(cx + r * 1.02f, cy + r * 0.2f, r * 0.2f),
            Triple(cx + r * 0.45f, cy + r * 0.78f, r * 0.16f), Triple(cx + r * 1.1f, cy - r * 1.0f, r * 0.14f),
            Triple(cx - r * 0.5f, cy - r * 1.0f, r * 0.12f))
        for ((x, y, s) in spots.take(stars)) star(c, x, y, s, paint)
    }

    private fun star(c: Canvas, cx: Float, cy: Float, r: Float, base: Paint) {
        val p = Path()
        for (i in 0 until 10) {
            val a = Math.PI / 5 * i - Math.PI / 2
            val rr = if (i % 2 == 0) r else r * 0.5f
            val x = cx + (cos(a) * rr).toFloat()
            val y = cy + (sin(a) * rr).toFloat()
            if (i == 0) p.moveTo(x, y) else p.lineTo(x, y)
        }
        p.close()
        c.drawPath(p, base)
        // a round outline softens every tip
        c.drawPath(p, Paint(base).apply { style = Paint.Style.STROKE; strokeWidth = r * 0.35f; strokeJoin = Paint.Join.ROUND })
    }
}
