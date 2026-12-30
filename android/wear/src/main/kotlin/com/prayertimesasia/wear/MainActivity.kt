package com.prayertimesasia.wear

import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.Wearable

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Pick up a copy the phone sent while this app was not listening.
        runCatching {
            Wearable.getDataClient(this).getDataItems(Uri.parse("wear://*/prayer-snapshot")).addOnSuccessListener { items ->
                items.forEach { item ->
                    DataMapItem.fromDataItem(item).dataMap.getString("json")?.let { SnapshotStore.save(this, it) }
                }
                items.release()
            }
        }
        setContent { WearApp(this) }
    }

    override fun onResume() {
        super.onResume()
        // No phone, or its times ran out: top up the watch's own times. On every return to the
        // app, not only the first open, so an app left open for days never runs out of times.
        LocalTimes.refresh(this)
        WatchAlerts.reschedule(this)
    }
}
