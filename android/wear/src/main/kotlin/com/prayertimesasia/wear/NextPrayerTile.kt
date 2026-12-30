package com.prayertimesasia.wear

import android.content.Context
import androidx.compose.ui.graphics.toArgb
import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders.argb
import androidx.wear.protolayout.DimensionBuilders.expand
import androidx.wear.protolayout.DimensionBuilders.sp
import androidx.wear.protolayout.LayoutElementBuilders
import androidx.wear.protolayout.ModifiersBuilders
import androidx.wear.protolayout.ResourceBuilders
import androidx.wear.protolayout.TimelineBuilders
import androidx.wear.tiles.RequestBuilders
import androidx.wear.tiles.TileBuilders
import androidx.wear.tiles.TileService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture

/** One swipe from the watch face: the next prayer, the time left and the time it starts, in the phone's look. */
class NextPrayerTile : TileService() {

    override fun onTileRequest(requestParams: RequestBuilders.TileRequest): ListenableFuture<TileBuilders.Tile> {
        LocalTimes.refresh(this)
        val s = SnapshotStore.load(this)
        val lead = s?.let { Lead.of(it, System.currentTimeMillis() / 1000) }
        val look = lookOf(s?.style ?: "centre")
        fun text(t: String, size: Float, color: Int, bold: Boolean) = LayoutElementBuilders.Text.Builder()
            .setText(t).setMaxLines(2)
            .setFontStyle(
                LayoutElementBuilders.FontStyle.Builder().setSize(sp(size)).setColor(argb(color))
                    .setWeight(if (bold) LayoutElementBuilders.FONT_WEIGHT_BOLD else LayoutElementBuilders.FONT_WEIGHT_NORMAL).build(),
            ).build()
        val column = LayoutElementBuilders.Column.Builder()
            .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
        if (s == null || lead == null) {
            column.addContent(text(getString(R.string.open_phone), 14f, look.fg.toArgb(), false))
        } else {
            column.addContent(text(lead.kicker, 14f, look.fg2.toArgb(), false))
            column.addContent(text(lead.count, 40f, look.fg.toArgb(), true))
            column.addContent(text(lead.label, 14f, look.accent.toArgb(), false))
        }
        val root = LayoutElementBuilders.Box.Builder()
            .setWidth(expand()).setHeight(expand())
            .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
            .setVerticalAlignment(LayoutElementBuilders.VERTICAL_ALIGN_CENTER)
            .setModifiers(
                ModifiersBuilders.Modifiers.Builder()
                    // Wear OS asks for a black background on tiles.
                    .setBackground(ModifiersBuilders.Background.Builder().setColor(argb(WatchBlack.toArgb())).build())
                    // Tap the tile to open the app.
                    .setClickable(
                        ModifiersBuilders.Clickable.Builder().setId("open")
                            .setOnClick(
                                ActionBuilders.LaunchAction.Builder().setAndroidActivity(
                                    ActionBuilders.AndroidActivity.Builder()
                                        .setPackageName(packageName).setClassName(MainActivity::class.java.name).build(),
                                ).build(),
                            ).build(),
                    ).build(),
            )
            .addContent(column.build())
            .build()
        return Futures.immediateFuture(
            TileBuilders.Tile.Builder()
                .setResourcesVersion("1")
                // Minutes only: ask for a fresh tile every minute.
                .setFreshnessIntervalMillis(60_000)
                .setTileTimeline(TimelineBuilders.Timeline.fromLayoutElement(root))
                .build(),
        )
    }

    override fun onTileResourcesRequest(requestParams: RequestBuilders.ResourcesRequest): ListenableFuture<ResourceBuilders.Resources> =
        Futures.immediateFuture(ResourceBuilders.Resources.Builder().setVersion("1").build())

    companion object {
        fun refresh(context: Context) {
            runCatching { getUpdater(context).requestUpdate(NextPrayerTile::class.java) }
        }
    }
}
