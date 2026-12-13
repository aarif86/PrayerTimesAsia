package com.prayertimesasia.wear

import android.content.ComponentName
import android.content.Context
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
 * The next prayer on the watch face. As a ring (RANGED) the ring fills from the start of this
 * prayer's stretch and is full when the next one starts; the words are "Zohor in 57m" or, while a
 * prayer time is open, "19m left to pray". The minutes count down by themselves, the ring moves
 * every few minutes and whenever the phone sends new times.
 */
class NextPrayerComplication : SuspendingComplicationDataSourceService() {

    override fun getPreviewData(type: ComplicationType): ComplicationData? {
        val soon = Instant.now().plusSeconds(57 * 60)
        val text = countdown("Zohor in ^1", soon)
        val desc = PlainComplicationText.Builder("Zohor in 57 minutes").build()
        return when (type) {
            ComplicationType.RANGED_VALUE ->
                RangedValueComplicationData.Builder(84f, 0f, 100f, desc).setText(text).setTitle(plain("Next prayer")).build()
            ComplicationType.SHORT_TEXT ->
                ShortTextComplicationData.Builder(countdown("^1", soon), desc).setTitle(plain("Zohor")).build()
            ComplicationType.LONG_TEXT ->
                LongTextComplicationData.Builder(text, desc).setTitle(plain("Next prayer")).build()
            else -> null
        }
    }

    override suspend fun onComplicationRequest(request: ComplicationRequest): ComplicationData? {
        LocalTimes.refresh(this)
        val s = SnapshotStore.load(this) ?: return null
        val lead = Lead.of(s, System.currentTimeMillis() / 1000) ?: return null
        val target = Instant.ofEpochSecond(lead.targetSec)
        val sentence = if (lead.inWindow) "^1 ${s.labelLeft}" else s.wordNameIn.replace("{name}", lead.nextPrayerName).replace("{time}", "^1")
        val spoken = plain("${lead.kicker}, ${lead.count}, ${lead.label}")
        val title = plain(lead.kicker)
        return when (request.complicationType) {
            ComplicationType.RANGED_VALUE ->
                RangedValueComplicationData.Builder(lead.progress * 100f, 0f, 100f, spoken)
                    .setText(countdown(sentence, target)).setTitle(title).build()
            ComplicationType.SHORT_TEXT ->
                ShortTextComplicationData.Builder(countdown("^1", target), spoken).setTitle(plain(lead.name.take(7))).build()
            ComplicationType.LONG_TEXT ->
                LongTextComplicationData.Builder(countdown(sentence, target), spoken).setTitle(title).build()
            else -> null
        }
    }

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
