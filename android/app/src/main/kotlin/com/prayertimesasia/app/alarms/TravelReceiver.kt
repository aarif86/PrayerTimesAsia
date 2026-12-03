package com.prayertimesasia.app.alarms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationManager
import android.os.Build
import com.prayertimesasia.app.PrayerApp
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** "Follow me when I travel": the phone says it moved a long way, even with the app closed. The place stays on the phone. */
class TravelReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val location: Location? = if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED, Location::class.java)
        else @Suppress("DEPRECATION") intent.getParcelableExtra(LocationManager.KEY_LOCATION_CHANGED)
        val app = context.applicationContext as? PrayerApp
        if (location == null || app == null) return
        val pending = goAsync()
        CoroutineScope(Dispatchers.Main).launch {
            try {
                app.state.onBackgroundLocation(location)
            } finally {
                pending.finish()
            }
        }
    }
}
