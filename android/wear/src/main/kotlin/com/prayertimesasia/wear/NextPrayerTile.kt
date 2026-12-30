package com.prayertimesasia.wear

import android.content.Context
import android.graphics.Bitmap
import android.view.View
import androidx.compose.ui.graphics.toArgb
import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders.argb
import androidx.wear.protolayout.DeviceParametersBuilders.DeviceParameters
import androidx.wear.protolayout.DimensionBuilders.dp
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
import java.io.ByteArrayOutputStream

/** One swipe from the watch face: the same face as the app's main page, the prayer and its count in the phone's look. */
class NextPrayerTile : TileService() {

    override fun onTileRequest(requestParams: RequestBuilders.TileRequest): ListenableFuture<TileBuilders.Tile> {
        LocalTimes.refresh(this)
        val now = System.currentTimeMillis() / 1000
        val s = SnapshotStore.load(this)
        return Futures.immediateFuture(
            TileBuilders.Tile.Builder()
                // The picture moves on with the time, so each minute asks for a new one.
                .setResourcesVersion("${s?.style}-${now / 60}")
                // Minutes only: ask for a fresh tile every minute.
                .setFreshnessIntervalMillis(60_000)
                .setTileTimeline(TimelineBuilders.Timeline.fromLayoutElement(layout(this, s, now, requestParams.deviceConfiguration)))
                .build(),
        )
    }

    override fun onTileResourcesRequest(requestParams: RequestBuilders.ResourcesRequest): ListenableFuture<ResourceBuilders.Resources> =
        Futures.immediateFuture(resources(this, SnapshotStore.load(this), System.currentTimeMillis() / 1000, requestParams.version, requestParams.deviceConfiguration))

    companion object {
        private const val FACE = "face"

        fun refresh(context: Context) {
            runCatching { getUpdater(context).requestUpdate(NextPrayerTile::class.java) }
        }

        private fun side(d: DeviceParameters) = minOf(d.screenWidthDp, d.screenHeightDp).takeIf { it > 0 } ?: 192

        internal fun resources(context: Context, s: WatchSnapshot?, now: Long, version: String, device: DeviceParameters): ResourceBuilders.Resources {
            val out = ResourceBuilders.Resources.Builder().setVersion(version)
            val lead = s?.let { Lead.of(it, now) } ?: return out.build()
            val density = device.screenDensity.takeIf { it > 0f } ?: context.resources.displayMetrics.density
            val px = (side(device) * density).toInt()
            val rtl = context.resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL
            val bytes = ByteArrayOutputStream().also {
                Faces.bitmap(px, s, lead, lookOf(s.style), now, rtl).compress(Bitmap.CompressFormat.PNG, 100, it)
            }.toByteArray()
            val image = ResourceBuilders.InlineImageResource.Builder().setData(bytes).setWidthPx(px).setHeightPx(px)
                .setFormat(ResourceBuilders.IMAGE_FORMAT_UNDEFINED).build()
            return out.addIdToImageMapping(FACE, ResourceBuilders.ImageResource.Builder().setInlineResource(image).build()).build()
        }

        internal fun layout(context: Context, s: WatchSnapshot?, now: Long, device: DeviceParameters): LayoutElementBuilders.LayoutElement {
            val lead = s?.let { Lead.of(it, now) }
            val look = lookOf(s?.style ?: "centre")
            // sp sizes grow with the watch's text size by themselves; Faces has already allowed for it.
            val fontScale = device.fontScale.takeIf { it > 0f } ?: 1f
            fun text(t: String, size: Float, color: Int, bold: Boolean, lines: Int) = LayoutElementBuilders.Text.Builder()
                .setText(t).setMaxLines(lines)
                .setFontStyle(
                    LayoutElementBuilders.FontStyle.Builder().setSize(sp(size)).setColor(argb(color))
                        .setWeight(if (bold) LayoutElementBuilders.FONT_WEIGHT_BOLD else LayoutElementBuilders.FONT_WEIGHT_NORMAL).build(),
                ).build()
            val root = LayoutElementBuilders.Box.Builder()
                .setWidth(expand()).setHeight(expand())
                .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
                .setVerticalAlignment(LayoutElementBuilders.VERTICAL_ALIGN_CENTER)
                .setModifiers(
                    ModifiersBuilders.Modifiers.Builder()
                        // Wear OS asks for a black background on tiles.
                        .setBackground(ModifiersBuilders.Background.Builder().setColor(argb(WatchBlack.toArgb())).build())
                        .setSemantics(
                            ModifiersBuilders.Semantics.Builder()
                                .setContentDescription(lead?.let { "${it.name}, ${it.line}" } ?: context.getString(R.string.open_phone)).build(),
                        )
                        // Tap the tile to open the app.
                        .setClickable(
                            ModifiersBuilders.Clickable.Builder().setId("open")
                                .setOnClick(
                                    ActionBuilders.LaunchAction.Builder().setAndroidActivity(
                                        ActionBuilders.AndroidActivity.Builder()
                                            .setPackageName(context.packageName).setClassName(MainActivity::class.java.name).build(),
                                    ).build(),
                                ).build(),
                        ).build(),
                )
            if (s == null || lead == null) {
                return root.addContent(
                    LayoutElementBuilders.Box.Builder().setWidth(dp(side(device) * .76f))
                        .addContent(text(context.getString(R.string.open_phone), 14f, look.fg.toArgb(), false, 5)).build(),
                ).build()
            }
            val side = side(device).toFloat()
            val unit = side / Faces.BASE
            root.addContent(LayoutElementBuilders.Image.Builder().setResourceId(FACE).setWidth(dp(side)).setHeight(dp(side)).build())
            for (line in Faces.lines(s.style, lead, look)) {
                // Each line sits in the middle of its own slice of the face.
                val top = (line.y - 30f) * unit
                root.addContent(
                    LayoutElementBuilders.Column.Builder().setWidth(dp(side)).setHeight(dp(side))
                        .setHorizontalAlignment(LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER)
                        .addContent(LayoutElementBuilders.Spacer.Builder().setHeight(dp(top)).build())
                        .addContent(
                            LayoutElementBuilders.Box.Builder().setWidth(dp(side)).setHeight(dp(60f * unit))
                                .setVerticalAlignment(LayoutElementBuilders.VERTICAL_ALIGN_CENTER)
                                .addContent(text(line.text, Faces.fit(line, fontScale) * unit / fontScale, line.color.toArgb(), line.bold, 1)).build(),
                        ).build(),
                )
            }
            return root.build()
        }
    }
}
