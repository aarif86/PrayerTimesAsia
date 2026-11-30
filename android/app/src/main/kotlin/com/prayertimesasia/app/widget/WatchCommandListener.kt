package com.prayertimesasia.app.widget

import android.os.Handler
import android.os.Looper
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.WearableListenerService
import com.prayertimesasia.app.PrayerApp
import com.prayertimesasia.core.Prayer

/** A tap on a prayer's Off, Azan, Notification or Alarm on the watch: the phone changes it as its own bell does. */
class WatchCommandListener : WearableListenerService() {
    override fun onMessageReceived(event: MessageEvent) {
        if (event.path != "/cycle-alert") return
        val prayer = Prayer.fromRaw(String(event.data)) ?: return
        val state = (applicationContext as? PrayerApp)?.state ?: return
        Handler(Looper.getMainLooper()).post { state.cycleAlert(prayer) }
    }
}
