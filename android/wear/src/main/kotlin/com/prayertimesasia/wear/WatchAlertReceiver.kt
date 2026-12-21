package com.prayertimesasia.wear

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Fires each watch alert and sets the next one. Also sets the next alert again after a restart,
 * a clock or time zone change, an app update, or when the exact alarm permission changes.
 */
class WatchAlertReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val t = if (intent.action == ACTION_ALERT) intent.getLongExtra("t", 0L) else 0L
        if (intent.action == ACTION_ALERT && WatchAlerts.isOn(context)) {
            val name = intent.getStringExtra("name")
            val time = intent.getStringExtra("time") ?: ""
            // Skip a stale alert (the watch was off at prayer time): over 15 minutes late.
            val late = System.currentTimeMillis() / 1000 - t
            if (name != null && late in -60L..15L * 60) WatchAlerts.show(context, name, time)
        }
        WatchAlerts.reschedule(context, afterSec = t)
    }

    companion object {
        const val ACTION_ALERT = "com.prayertimesasia.wear.WATCH_ALERT"
    }
}
