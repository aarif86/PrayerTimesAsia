package com.prayertimesasia.wear

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.wear.phone.interactions.notifications.BridgingConfig
import androidx.wear.phone.interactions.notifications.BridgingManager

/**
 * "Alerts on this watch": the watch buzzes at each prayer by itself, with no phone near.
 *
 * It alerts from the times the watch holds (the phone's last copy, which already has the
 * masjid minutes, or the watch's own times). With it on, the phone's own prayer alerts are no
 * longer passed to this watch (Wear OS bridging off for this app), so there is one alert, not two.
 * Only the next alert is set; each alert sets the one after it.
 */
object WatchAlerts {
    private const val FILE = "watch_alerts"
    private const val KEY_ON = "on"
    const val CHANNEL = "prayer_alerts"
    private const val REQUEST = 7310

    /** With no phone choices (times worked out on the watch), the five daily prayers alert. */
    val DEFAULT_PRAYERS = setOf("fajr", "dhuhr", "asr", "maghrib", "isha")

    fun isOn(context: Context): Boolean =
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).getBoolean(KEY_ON, false)

    fun setOn(context: Context, on: Boolean) {
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit().putBoolean(KEY_ON, on).apply()
        applyBridging(context, on)
        reschedule(context)
    }

    /** With watch alerts on, stop the phone's prayer alerts reaching this watch too. */
    private fun applyBridging(context: Context, watchAlerts: Boolean) {
        runCatching {
            BridgingManager.fromContext(context).setConfig(BridgingConfig.Builder(context, !watchAlerts).build())
        }
    }

    /** The prayers that alert: the phone's choices when it sent them, else the five daily prayers. */
    fun wanted(s: WatchSnapshot): Set<String> =
        if (s.alertKeys.isEmpty()) DEFAULT_PRAYERS
        else s.alertKeys.filterValues { it != "off" }.keys

    /** The next prayer to alert for after [nowSec], or null. Pure, so it is testable. */
    fun next(s: WatchSnapshot, nowSec: Long): WatchSnapshot.Entry? {
        val want = wanted(s)
        return s.entries.filter { it.t > nowSec && it.p in want }.minByOrNull { it.t }
    }

    /**
     * Sets the next alert, or clears it when watch alerts are off or no times are left.
     * [afterSec] skips the prayer that just alerted, in case the alarm came a moment early.
     */
    fun reschedule(context: Context, afterSec: Long = 0L) {
        val am = context.getSystemService(AlarmManager::class.java) ?: return
        val pending = pendingIntent(context, null)
        am.cancel(pending)
        if (!isOn(context)) return
        // No phone for a while: top up the watch's own times first, so alerts keep going.
        LocalTimes.refresh(context)
        val s = SnapshotStore.load(context) ?: return
        val e = next(s, maxOf(System.currentTimeMillis() / 1000, afterSec)) ?: return
        val at = e.t * 1000
        val pi = pendingIntent(context, e)
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
        // Without the exact alarm permission the watch may run a few minutes late.
        try {
            if (exact) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (ex: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    fun canExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return context.getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() == true
    }

    private fun pendingIntent(context: Context, e: WatchSnapshot.Entry?): PendingIntent {
        val i = Intent(context, WatchAlertReceiver::class.java).setAction(WatchAlertReceiver.ACTION_ALERT)
        if (e != null) {
            i.putExtra("name", e.name).putExtra("time", e.time).putExtra("t", e.t)
        }
        return PendingIntent.getBroadcast(
            context, REQUEST, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** Buzzes and shows the prayer, as the phone's notification would. */
    fun show(context: Context, name: String, time: String) {
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        if (nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, context.getString(R.string.watch_alerts_channel), NotificationManager.IMPORTANCE_HIGH).apply {
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 400, 200, 400, 200, 400)
                },
            )
        }
        val open = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val n = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.complication_icon)
            .setContentTitle(name)
            .setContentText(time)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(open)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return
        NotificationManagerCompat.from(context).notify(REQUEST, n)
    }
}
