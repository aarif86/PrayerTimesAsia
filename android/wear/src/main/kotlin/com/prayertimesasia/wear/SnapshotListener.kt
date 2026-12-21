package com.prayertimesasia.wear

import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.WearableListenerService

/** Receives the phone's times, even when the watch app is closed. */
class SnapshotListener : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        for (e in events) {
            if (e.type != DataEvent.TYPE_CHANGED || e.dataItem.uri.path != "/prayer-snapshot") continue
            DataMapItem.fromDataItem(e.dataItem).dataMap.getString("json")?.let { SnapshotStore.save(this, it) }
        }
        // New times: redraw the watch face and the Tile.
        NextPrayerComplication.refresh(this)
        NextPrayerTile.refresh(this)
        // New times: move the watch's own next alert to match.
        WatchAlerts.reschedule(this)
    }
}
