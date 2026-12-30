package com.prayertimesasia.wear

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import androidx.compose.ui.graphics.toArgb
import androidx.wear.watchface.complications.data.ColorRamp
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationText
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.CountDownTimeReference
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.RangedValueComplicationData
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.data.TimeDifferenceComplicationText
import androidx.wear.watchface.complications.data.TimeDifferenceStyle
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import androidx.wear.watchface.complications.datasource.SuspendingComplicationDataSourceService
import java.time.Instant
import java.util.concurrent.TimeUnit

/**
 * The prayer on the watch face: its name with the time left, or the time to go. As a ring (RANGED) the
 * ring fills from the start of this stretch and is full when the count ends, in the prayer's calm colour
 * where the watch face takes colours from an app. The minutes count down by themselves, the ring moves
 * every few minutes and whenever the phone sends new times.
 */
class NextPrayerComplication : SuspendingComplicationDataSourceService() {

    override fun getPreviewData(type: ComplicationType): ComplicationData? {
        val lead = Lead("asr", "Asr", false, "1h 34m", getString(R.string.time_left), .53f, Instant.now().plusSeconds(94 * 60).epochSecond)
        return data(type, lead, lookOf("centre"))
    }

    override suspend fun onComplicationRequest(request: ComplicationRequest): ComplicationData? {
        LocalTimes.refresh(this)
        val s = SnapshotStore.load(this) ?: return null
        val lead = Lead.of(s, System.currentTimeMillis() / 1000) ?: return null
        return data(request.complicationType, lead, lookOf(s.style))
    }

    private fun data(type: ComplicationType, lead: Lead, look: Look): ComplicationData? {
        val target = Instant.ofEpochSecond(lead.targetSec)
        val spoken = plain("${lead.name}, ${lead.line}")
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        return when (type) {
            ComplicationType.RANGED_VALUE ->
                RangedValueComplicationData.Builder(lead.progress * 100f, 0f, 100f, spoken)
                    .setText(countdown("^1", target)).setTitle(plain(lead.name))
                    .setColorRamp(ColorRamp(ramp(lead, look), interpolated = true))
                    .setTapAction(open).build()
            ComplicationType.SHORT_TEXT ->
                ShortTextComplicationData.Builder(countdown("^1", target), spoken).setTitle(plain(short(lead.name))).setTapAction(open).build()
            ComplicationType.LONG_TEXT ->
                LongTextComplicationData.Builder(countdown(lead.words.replace("{time}", "^1"), target), spoken)
                    .setTitle(plain(lead.name)).setTapAction(open).build()
            else -> null
        }
    }

    /** The ring's colour, by look. */
    private fun ramp(lead: Lead, look: Look): IntArray {
        val c = if (look.bands) calmBand(lead.prayer) else if (look.accent == lookOf("gold").accent || look.accent == lookOf("simple").accent) look.accent else calm(lead.prayer)
        return intArrayOf(c.toArgb(), c.toArgb())
    }

    /** Short text has room for 7 letters. */
    private fun short(name: String) = if (name.length > 7) name.take(6) + "." else name

    private fun plain(t: String) = PlainComplicationText.Builder(t).build()

    /** Counts down to [target] by itself, in whole minutes, with [template] around it ("^1" is the time). */
    private fun countdown(template: String, target: Instant): ComplicationText =
        TimeDifferenceComplicationText.Builder(TimeDifferenceStyle.SHORT_DUAL_UNIT, CountDownTimeReference(target))
            .setText(template)
            .setMinimumTimeUnit(TimeUnit.MINUTES)
            .build()

    companion object {
        /** Ask the watch face to redraw now, for example when the phone sent new times. */
        fun refresh(context: Context) {
            runCatching {
                ComplicationDataSourceUpdateRequester
                    .create(context, ComponentName(context, NextPrayerComplication::class.java))
                    .requestUpdateAll()
            }
        }
    }
}
