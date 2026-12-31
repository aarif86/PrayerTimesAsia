package com.prayertimesasia.app.ui.today

import android.media.MediaPlayer
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.text.font.FontWeight
import com.prayertimesasia.core.BlessedTime
import com.prayertimesasia.core.PrayerDay
import java.time.Instant
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Alarm
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.PlayCircle
import androidx.compose.material.icons.filled.StopCircle
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.material.icons.filled.NotificationsActive
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.HourglassBottom
import androidx.compose.material.icons.filled.NightsStay
import androidx.compose.material.icons.filled.Bedtime
import androidx.compose.material.icons.outlined.NotificationsOff
import androidx.compose.material3.Icon
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.unit.dp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.R
import com.prayertimesasia.app.alarms.AlarmScheduler
import com.prayertimesasia.app.alarms.Azan
import kotlinx.coroutines.launch
import com.prayertimesasia.app.ui.components.AppWords
import com.prayertimesasia.app.ui.components.HadithView
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.alarms.OwnAzan
import com.prayertimesasia.app.ui.settings.FunPage
import androidx.compose.foundation.Canvas
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import com.prayertimesasia.app.ui.settings.PreviewBox
import com.prayertimesasia.app.ui.settings.SeeItRow
import com.prayertimesasia.app.ui.settings.funLabel
import com.prayertimesasia.app.ui.settings.OwnAzanPage
import com.prayertimesasia.app.ui.settings.PickerRow
import com.prayertimesasia.app.ui.settings.Section
import com.prayertimesasia.app.ui.settings.SwitchRow
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.core.AlertChoice
import com.prayertimesasia.core.Preferences
import com.prayertimesasia.core.AlertMode
import com.prayertimesasia.core.alertChoice
import com.prayertimesasia.core.AwayReminder
import com.prayertimesasia.core.EndReminder
import com.prayertimesasia.core.HadithId
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.PrayerAlarmTiming
import com.prayertimesasia.core.SahurDay
import com.prayertimesasia.core.SahurTiming
import com.prayertimesasia.core.WakeUpTiming
import com.prayertimesasia.core.alertMode
import com.prayertimesasia.core.AllLevel
import com.prayertimesasia.core.fridayMode
import com.prayertimesasia.core.notifies
import com.prayertimesasia.core.withNotify

/**
 * Alerts and alarms: every alert, alarm and notification in one place.
 * Each prayer is Off, Notify or Alarm. Tap a prayer's name for its own page.
 * Same as web ui/WakeUp.tsx and iOS WakeUpView.swift.
 */
@Composable
fun WakeUpSheetContent(state: AppState) {
    var page by remember { mutableStateOf(state.alertsPage) }
    val go: (String?) -> Unit = { page = it; state.alertsPage = it }
    // Back goes up one level: a prayer or Set for all goes back to Alerts, Your own azan back to Azan, the rest to the main list.
    val up: (String?) -> String? = { p ->
        when {
            p == null -> null
            p == "all" || p == "friday" || Prayer.entries.any { it.raw == p } -> "t_alerts"
            p == "ownAzan" -> "t_azan"
            p == "fun" -> "t_reminders"
            else -> null
        }
    }
    BackHandler(enabled = page != null) { go(up(page)) }
    // A prayer just switched to Alarm on the Alerts page: a short line says when it rings, with Change time.
    var justSet by remember { mutableStateOf<Prayer?>(null) }
    Box(Modifier.fillMaxWidth()) {
    when (val now = page) {
        null -> AlertsMainList(state, go)
        "t_alerts" -> SubPage(tr(R.string.alerts_doorAlerts), go, null) { EachPrayerSection(state, go) { justSet = it } }
        "t_azan" -> SubPage(tr(R.string.alerts_doorAzan), go, null) { AzanSection(state, go) }
        "t_alarms" -> SubPage(tr(R.string.alerts_doorAlarms), go, null) { NextAlarmSection(state); AlarmSoundSection(state); WakeHadith() }
        "t_reminders" -> SubPage(tr(R.string.alerts_doorReminders), go, null) { RemindersPage(state, go) }
        "fun" -> SubPage(tr(R.string.reminder_title), go, "t_reminders") { FunPage(state) }
        "t_ramadan" -> SubPage(tr(R.string.alerts_doorRamadan), go, null) { ExtrasSection(state) }
        "t_quiet" -> SubPage(tr(R.string.settings_quietHours), go, null) { QuietSection(state) }
        "all" -> SubPage(tr(R.string.all_row), go, "t_alerts") { AllFivePage(state) }
        "check" -> SubPage(tr(R.string.alerts_checkPhone), go, null) { CheckPhonePage(state) }
        "ownAzan" -> SubPage(tr(R.string.phone_azan_own), go, "t_azan") { Column { OwnAzanPage(state) } }
        "friday" -> SubPage(tr(R.string.jumuah_leaveFor, "friday" to Prayer.DHUHR.name(state.resolver.naming, true)), go, "t_alerts") { FridayAlertPage(state) }
        else -> {
            val prayer = Prayer.entries.firstOrNull { it.raw == now }
            if (prayer == null) AlertsMainList(state, go)
            else SubPage(prayer.name(state.resolver.naming), go, "t_alerts") { PrayerAlertPage(state, prayer) }
        }
    }
    if (page == "t_alerts") JustSetBar(state, justSet, { justSet = null }, go)
    }
}

/** A page inside the sheet, with a way back (to the main list, or to the page it came from). */
@Composable
private fun SubPage(title: String, go: (String?) -> Unit, back: String?, content: @Composable () -> Unit) {
    val backWord = tr(R.string.phone_alerts_back)
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = 24.dp)) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 48.dp).padding(horizontal = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                Modifier.size(48.dp).clip(CircleShape).clickable { go(back) }
                    .semantics { contentDescription = backWord },
                contentAlignment = Alignment.Center,
            ) { Icon(Icons.AutoMirrored.Filled.ArrowBack, null, tint = Palette.primary) }
            Text(title, style = Txt.title3, color = Palette.primary, modifier = Modifier.padding(start = 4.dp))
        }
        content()
    }
}

// MARK: - The main list

@Composable
private fun AlertsMainList(state: AppState, go: (String?) -> Unit) {
    val p = state.prefs
    val context = LocalContext.current
    val offWord = tr(R.string.common_off)
    val onWord = tr(R.string.alerts_doorOn)
    fun count(n: Int) = if (n == 0) offWord else onWord.replace("{n}", n.toString())
    val on = Prayer.entries.count { p.alertMode(it) != AlertMode.OFF }
    val alarms = Prayer.entries.count { p.alertMode(it) == AlertMode.ALARM } + (if (p.sahurAlarm != null) 1 else 0)
    val reminders = EndReminder.PRAYERS.count { (p.endMinutes[it.raw] ?: 0) > 0 } + (if (p.awayReminder) 1 else 0) + (if (p.trackerEnabled && p.windowNudge) 1 else 0)
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = 24.dp)) {
        Text(tr(R.string.alerts_title), style = Txt.title3, color = Palette.primary, modifier = Modifier.padding(horizontal = 32.dp, vertical = 4.dp))
        Section(null) {
            DoorRow(Icons.Filled.NotificationsActive, tr(R.string.alerts_checkPhone), tr(R.string.alerts_nfTitle), "") { go("check") }
        }
        Section(null) {
            DoorRow(Icons.Filled.Notifications, tr(R.string.alerts_doorAlerts), tr(R.string.alerts_doorAlertsSub), count(on)) { go("t_alerts") }
            DoorRow(Icons.Filled.Mic, tr(R.string.alerts_doorAzan), tr(R.string.alerts_doorAzanSub), if (p.azanSound && Azan.isAvailable(context)) "" else offWord) { go("t_azan") }
            DoorRow(Icons.Filled.Alarm, tr(R.string.alerts_doorAlarms), tr(R.string.alerts_doorAlarmsSub), count(alarms)) { go("t_alarms") }
            DoorRow(Icons.Filled.HourglassBottom, tr(R.string.alerts_doorReminders), tr(R.string.alerts_doorRemindersSub), count(reminders)) { go("t_reminders") }
        }
        Section(null) {
            DoorRow(Icons.Filled.NightsStay, tr(R.string.alerts_doorRamadan), tr(R.string.alerts_doorRamadanSub), "") { go("t_ramadan") }
            DoorRow(Icons.Filled.Bedtime, tr(R.string.settings_quietHours), tr(R.string.alerts_doorQuietAndroidSub), "") { go("t_quiet") }
        }
    }
}

/** One door on the main page: icon, name, one line about it, what is set now, and an arrow. */
@Composable
private fun DoorRow(icon: ImageVector, title: String, sub: String, value: String, open: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 56.dp).clickable(onClick = open).padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(icon, null, Modifier.size(24.dp), tint = Palette.sunArc)
        Column(Modifier.weight(1f)) {
            Text(title, style = Txt.body, color = Palette.primary)
            Text(sub, style = Txt.footnote, color = Palette.secondary)
        }
        if (value.isNotEmpty()) Text(value, style = Txt.body, color = Palette.secondary)
        Icon(Icons.Filled.ChevronRight, null, Modifier.size(20.dp), tint = Palette.secondary)
    }
}

/** The short line pinned at the bottom of the sheet after a prayer is set to Alarm, with Change time. */
@Composable
private fun BoxScope.JustSetBar(state: AppState, prayer: Prayer?, clear: () -> Unit, go: (String?) -> Unit) {
    val at = prayer?.let { alertNext(state, it) }
    if (prayer == null || at == null) return
    LaunchedEffect(prayer) { kotlinx.coroutines.delay(6000); clear() }
    Row(
        Modifier.align(Alignment.BottomCenter).padding(16.dp).fillMaxWidth()
            .clip(RoundedCornerShape(16.dp)).background(Palette.materialStrong).padding(horizontal = 16.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Icon(Icons.Filled.Alarm, null, Modifier.size(18.dp), tint = Palette.sunArc)
        Text(tr(R.string.alerts_alarmSet, "name" to prayer.name(state.resolver.naming), "time" to state.resolver.formatted(at)),
            style = Txt.subheadlineSemibold, color = Palette.primary, modifier = Modifier.weight(1f))
        Text(tr(R.string.alerts_changeTime), style = Txt.footnoteSemibold, color = Palette.sunArc,
            modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable { clear(); go(prayer.raw) }.padding(8.dp))
    }
}

/** Set for all prayers: one level and an optional early reminder, applied to the five prayers. */
@Composable
private fun AllFivePage(state: AppState) {
    val context = LocalContext.current
    val p = state.prefs
    val azanOn = Azan.isAvailable(context)
    val levels = AllLevel.entries.filter { it != AllLevel.AZAN || azanOn }
    var level by remember {
        mutableStateOf(when (p.alertChoice(Prayer.DHUHR, azanOn)) {
            AlertChoice.ALARM -> AllLevel.ALARM
            AlertChoice.AZAN -> AllLevel.AZAN
            AlertChoice.NOTIFY -> AllLevel.NOTIFY
            AlertChoice.OFF -> AllLevel.OFF
        })
    }
    var early by remember { mutableStateOf<Int?>(null) }
    val fajrOwn = p.wakeUp != null
    var fajrToo by remember { mutableStateOf(!fajrOwn) }
    var done by remember { mutableStateOf(false) }
    val naming = state.resolver.naming
    Section(tr(R.string.all_step1), tr(R.string.all_iphoneNote)) {
        levels.forEach { l ->
            val (name, desc) = when (l) {
                AllLevel.OFF -> tr(R.string.alerts_modeOff) to tr(R.string.all_offDesc)
                AllLevel.NOTIFY -> tr(R.string.all_notifyName) to tr(R.string.all_notifyDesc)
                AllLevel.AZAN -> tr(R.string.all_azanName) to tr(R.string.all_azanDesc)
                AllLevel.ALARM -> tr(R.string.alerts_modeAlarm) to tr(R.string.all_alarmDesc)
            }
            ChoiceRow(name, desc, level == l) { level = l; done = false }
        }
    }
    if (level == AllLevel.AZAN || level == AllLevel.NOTIFY) {
        Text(tr(R.string.all_azanFoot), style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(horizontal = 32.dp, vertical = 4.dp))
    }
    if (level == AllLevel.NOTIFY || level == AllLevel.AZAN) {
        val minBefore = AlarmScheduler.REMINDER_CHOICES.map { tr(R.string.common_minBefore, "n" to it) to it }
        val keep = tr(R.string.all_keep)
        val offWord = tr(R.string.alerts_modeOff)
        // -1 stands for "leave as it is".
        val options = listOf(keep to -1, offWord to 0) + minBefore
        Section(tr(R.string.all_step2)) {
            PickerRow(tr(R.string.early_row), options.firstOrNull { it.second == (early ?: -1) }?.first ?: keep, options, early ?: -1) { m ->
                early = if (m < 0) null else m; done = false
            }
        }
    }
    if (fajrOwn) {
        Section(null, tr(R.string.all_fajrTooSub)) {
            SwitchRow(tr(R.string.all_fajrToo, "name" to Prayer.FAJR.name(naming)), fajrToo) { fajrToo = it; done = false }
        }
    }
    Section(null) {
        ChoiceRow(tr(if (done) R.string.all_applied else R.string.all_apply), null, done) {
            state.setAllFive(level, if (level == AllLevel.NOTIFY || level == AllLevel.AZAN) early else null, fajrToo)
            done = true
        }
    }
}

/** When a prayer's alert next comes: the alarm's own time, or the prayer's start for Notify. */
private fun alertNext(state: AppState, prayer: Prayer): Instant? {
    val p = state.prefs
    return when (p.alertMode(prayer)) {
        AlertMode.OFF -> null
        AlertMode.NOTIFY -> nextSoon(state) { it.time(prayer) }
        AlertMode.ALARM -> if (prayer == Prayer.FAJR) p.wakeUp?.let { w -> nextSoon(state) { w.date(it) } }
            else p.alarm(prayer)?.let { t -> nextSoon(state) { t.date(it.time(prayer), PrayerAlarmTiming.end(prayer, it)) } }
    }
}

/** The bar under a prayer that is on: "Alarm 6:20 AM" in bold, then what it is. */
@Composable
private fun alertChip(state: AppState, prayer: Prayer, azanOn: Boolean): Pair<String, String> {
    val p = state.prefs
    val r = state.resolver
    val at = alertNext(state, prayer)?.let { r.formatted(it) }
    val choice = p.alertChoice(prayer, azanOn)
    return when (p.alertMode(prayer)) {
        AlertMode.OFF -> tr(R.string.alerts_modeOff) to ""
        AlertMode.NOTIFY -> {
            val lead = if (at != null) tr(if (choice == AlertChoice.AZAN) R.string.alerts_chipAzan else R.string.alerts_chipNotify, "time" to at)
                else tr(if (choice == AlertChoice.AZAN) R.string.alerts_modeAzan else R.string.phone_alerts_notification)
            if (prayer == Prayer.SUNRISE) lead to tr(R.string.alerts_whenEnds, "name" to Prayer.FAJR.name(r.naming)).replaceFirstChar { it.lowercase() }
            else {
                val withAzan = tr(R.string.alerts_withAzan)
                val early = tr(R.string.alerts_earlyN, "n" to p.reminderMinutesBefore)
                val parts = buildList {
                    if (choice == AlertChoice.AZAN) add(withAzan)
                    if (p.reminderMinutesBefore > 0) add(early)
                }
                lead to (if (parts.isEmpty()) tr(R.string.alerts_whenBegins) else parts.joinToString(", "))
            }
        }
        AlertMode.ALARM -> {
            val label = if (prayer == Prayer.FAJR) p.wakeUp?.labelTr(r.naming) else p.alarm(prayer)?.labelTr()
            var rest = (label ?: "").replaceFirstChar { it.lowercase() }
            val atTime = tr(R.string.alerts_notifAtTime)
            if (p.notifies(prayer) && !p.alarmAtStart(prayer)) rest += ", $atTime"
            (if (at != null) tr(R.string.alerts_chipAlarm, "time" to at) else tr(R.string.alerts_modeAlarm)) to rest
        }
    }
}

@Composable
private fun EachPrayerSection(state: AppState, go: (String?) -> Unit, alarmSet: (Prayer?) -> Unit) {
    val r = state.resolver
    val p = state.prefs
    val azanOn = Azan.isAvailable(LocalContext.current)
    val offWord = tr(R.string.common_off)
    val minBefore = AlarmScheduler.REMINDER_CHOICES.map { tr(R.string.common_minBefore, "n" to it) to it }
    Section(tr(R.string.alerts_eachPrayer), tr(R.string.phone_alerts_eachFoot)) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 56.dp).clickable { go("all") }
                .padding(horizontal = 16.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Icon(Icons.Filled.NotificationsActive, null, Modifier.size(22.dp), tint = Palette.sunArc)
            Column(Modifier.weight(1f)) {
                Text(tr(R.string.all_row), style = Txt.subheadlineSemibold, color = Palette.primary)
                Text(tr(R.string.all_rowSub), style = Txt.footnote, color = Palette.secondary)
            }
        }
        Prayer.all.forEach { prayer ->
            val (lead, rest) = alertChip(state, prayer, azanOn)
            ModeRow(prayer.name(r.naming), nextSoon(state) { it.time(prayer) }?.let { r.formatted(it) }, lead, rest, AlertChoice.choices(prayer, azanOn), p.alertChoice(prayer, azanOn),
                open = { go(prayer.raw) }, prefs = p) { new ->
                val was = state.prefs.alertMode(prayer)
                state.setAlertChoice(prayer, new)
                alarmSet(if (new == AlertChoice.ALARM && was != AlertMode.ALARM) prayer else null)
            }
        }
        val friday = p.fridayMode
        ModeRow(tr(R.string.jumuah_leaveFor, "friday" to Prayer.DHUHR.name(r.naming, true)), null,
            when (friday) { AlertMode.OFF -> offWord; AlertMode.ALARM -> tr(R.string.alerts_modeAlarm); AlertMode.NOTIFY -> tr(R.string.phone_alerts_notification) },
            tr(R.string.alerts_fridayStarts, "when" to jumuahLeaveLabel(p.jumuahReminderMinutes).lowercase()), listOf(AlertChoice.NOTIFY, AlertChoice.ALARM, AlertChoice.OFF), friday.toChoice(),
            open = { go("friday") }, prefs = p) { state.setFridayMode(it.toMode()) }
        PickerRow(tr(R.string.alerts_headsUp), if (p.reminderMinutesBefore > 0) tr(R.string.phone_alerts_minShort, "n" to p.reminderMinutesBefore) else offWord,
            listOf(offWord to 0) + minBefore, p.reminderMinutesBefore) { m ->
            if (m > 0) state.enableReminder(m) else state.update { it.copy(reminderMinutesBefore = 0) }
        }
    }
}

/**
 * Reminders: Before time ends, If I haven't ticked it, When I am away from home, then Fun reminders.
 * Each of the first three has See it, a small drawing of where it lands in today's Asar time. One open at a time.
 */
@Composable
private fun RemindersPage(state: AppState, go: (String?) -> Unit) {
    var open by remember { mutableStateOf<String?>(null) }
    fun flip(which: String) { open = if (open == which) null else which }
    EndReminderSection(state, open == "end") { flip("end") }
    NudgeSection(state, open == "nudge") { flip("nudge") }
    AwayReminderSection(state, open == "away") { flip("away") }
    Section(null) {
        com.prayertimesasia.app.ui.settings.ValueRow(tr(R.string.reminder_title), com.prayertimesasia.app.ui.settings.reminderSummary(state.prefs), { go("fun") }, chevron = true)
    }
}

/** A pin on the reminder drawing: when it comes, its word, and filled (this reminder) or hollow (the one at home). */
private class TimelinePin(val at: Instant, val label: String, val filled: Boolean)

/**
 * The See it drawing: a bar with today's Asar time shaded from Asar to Maghrib, a pin for each reminder with
 * its word and time above it, and the two prayer times under the ends. The bar starts earlier when a pin
 * comes before Asar begins. Read out as one line. Nothing here changes what is planned.
 */
@Composable
private fun ReminderTimeline(state: AppState, pins: (start: Instant, end: Instant) -> List<TimelinePin>) {
    val r = state.resolver
    val day = r.day(state.now) ?: return
    val start = day.time(Prayer.ASR)
    val end = day.time(Prayer.MAGHRIB)
    if (!end.isAfter(start)) return
    val marks = pins(start, end)
    val earliest = (marks.map { it.at } + start).min()
    // A little room before the earliest pin, so it does not sit on the very edge.
    val from = if (earliest < start) earliest.minusSeconds(maxOf(300L, (end.epochSecond - earliest.epochSecond) / 12)) else start
    val total = (end.epochSecond - from.epochSecond).coerceAtLeast(1L).toFloat()
    fun frac(t: Instant): Float = ((t.epochSecond - from.epochSecond) / total).coerceIn(0f, 1f)
    val startLabel = "${r.prayerName(Prayer.ASR, start)} ${r.formatted(start)}"
    val endLabel = "${r.prayerName(Prayer.MAGHRIB, end)} ${r.formatted(end)}"
    val spoken = (marks.map { "${it.label}, ${r.formatted(it.at)}" } + "$startLabel, $endLabel").joinToString(". ")
    val accent = Palette.sunArc
    val track = Palette.secondary.copy(alpha = 0.25f)
    PreviewBox {
        Column(Modifier.fillMaxWidth().clearAndSetSemantics { contentDescription = spoken }) {
            // Hollow pins first, so the filled one (this reminder) sits nearest the bar.
            marks.sortedBy { it.filled }.forEach { m ->
                Column(Modifier.centredAt(frac(m.at)).padding(bottom = 2.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(r.formatted(m.at), style = Txt.caption, color = Palette.secondary)
                    Text(m.label, style = Txt.footnoteSemibold, color = Palette.primary)
                }
            }
            Canvas(Modifier.fillMaxWidth().height(20.dp)) {
                val y = size.height / 2
                val h = 8.dp.toPx()
                val radius = CornerRadius(h / 2)
                drawRoundRect(track, Offset(0f, y - h / 2), Size(size.width, h), radius)
                val x0 = frac(start) * size.width
                val x1 = frac(end) * size.width
                drawRoundRect(accent.copy(alpha = 0.25f), Offset(x0, y - h / 2), Size(x1 - x0, h), radius)
                drawRoundRect(accent, Offset(x0, y - h / 2), Size(x1 - x0, h), radius, style = Stroke(1.5.dp.toPx()))
                val pin = 6.dp.toPx()
                marks.forEach { m ->
                    // Kept inside the drawing, so a pin at either end is still a whole circle.
                    val x = (frac(m.at) * size.width).coerceIn(pin + 1.dp.toPx(), size.width - pin - 1.dp.toPx())
                    if (m.filled) drawCircle(accent, pin, Offset(x, y))
                    else drawCircle(accent, pin - 1.dp.toPx(), Offset(x, y), style = Stroke(2.dp.toPx()))
                }
            }
            Box(Modifier.fillMaxWidth().padding(top = 2.dp)) {
                Text(startLabel, style = Txt.caption, color = Palette.secondary, modifier = Modifier.centredAt(frac(start)))
                Text(endLabel, style = Txt.caption, color = Palette.secondary, modifier = Modifier.centredAt(frac(end)))
            }
        }
    }
}

/** When I am away: a hollow pin where the reminder comes at home, and a filled one where it comes when away. */
@Composable
private fun AwayTimeline(state: AppState) {
    val p = state.prefs
    val home = tr(R.string.alerts_seeHome)
    val away = tr(R.string.alerts_seeAway)
    val homeMins = p.reminderMinutesBefore.coerceAtLeast(0)
    val awayMins = (p.awayMinutes[Prayer.ASR.raw] ?: 0).takeIf { it > 0 } ?: 30
    ReminderTimeline(state) { start, _ ->
        listOf(TimelinePin(start.minusSeconds(homeMins * 60L), home, filled = false), TimelinePin(start.minusSeconds(awayMins * 60L), away, filled = true))
    }
}

/** Places a child centred on [fraction] of the width, kept inside the edges. */
private fun Modifier.centredAt(fraction: Float): Modifier = layout { measurable, constraints ->
    val placeable = measurable.measure(constraints.copy(minWidth = 0))
    val width = if (constraints.hasBoundedWidth) constraints.maxWidth else placeable.width
    val x = (fraction * width - placeable.width / 2f).toInt().coerceIn(0, (width - placeable.width).coerceAtLeast(0))
    layout(width, placeable.height) { placeable.place(x, 0) }
}

/** Reminders page, part one: early reminders when away from home. Home and the check stay on the phone. */
@Composable
private fun AwayReminderSection(state: AppState, previewOpen: Boolean, flip: () -> Unit) {
    val r = state.resolver
    val p = state.prefs
    val offWord = tr(R.string.common_off)
    Section(tr(R.string.early_awayHead), tr(R.string.early_privacy)) {
        SwitchRow(tr(R.string.early_awaySwitch), p.awayReminder, sub = tr(R.string.early_awaySwitchSub)) { state.setAwayReminder(it) }
        SeeItRow(previewOpen, flip)
        if (previewOpen) AwayTimeline(state)
        if (p.home == null) {
            Text(tr(R.string.early_noHome), style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp))
        } else if (!p.homeConfirmed) {
            Box(Modifier.padding(horizontal = 16.dp, vertical = 6.dp)) { com.prayertimesasia.app.ui.journey.HomeQuestionCard(state) }
        }
        if (p.awayReminder) {
            val hourWord = tr(R.string.early_hour)
            val awayChoices = AwayReminder.CHOICES.map { (if (it == 60) hourWord else tr(R.string.early_min, "n" to it)) to it }
            AwayReminder.PRAYERS.forEach { prayer ->
                val mins = p.awayMinutes[prayer.raw] ?: 0
                PickerRow(prayer.name(r.naming), awayChoices.firstOrNull { it.second == mins }?.first ?: offWord,
                    listOf(offWord to 0) + awayChoices, mins) { m -> state.setAwayMinutes(prayer, m) }
            }
            Text(tr(R.string.early_howEarlyFoot), style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp))
        }
    }
}

/** Reminders page, part two: "Before time ends", one quiet reminder per prayer, Off until chosen. */
@Composable
private fun EndReminderSection(state: AppState, previewOpen: Boolean, flip: () -> Unit) {
    val r = state.resolver
    val p = state.prefs
    val offWord = tr(R.string.common_off)
    Section(tr(R.string.alerts_endReminder), tr(R.string.alerts_endReminderSub)) {
        EndReminder.PRAYERS.forEach { prayer ->
            val mins = p.endMinutes[prayer.raw] ?: 0
            val choices = EndReminder.choicesFor(prayer).map {
                (if (prayer == Prayer.ISHA) tr(R.string.alerts_endBeforeSubuh, "name" to Prayer.FAJR.name(r.naming)) else tr(R.string.early_min, "n" to it)) to it
            }
            PickerRow(prayer.name(r.naming), choices.firstOrNull { it.second == mins }?.first ?: offWord,
                listOf(offWord to 0) + choices, mins) { m -> state.setEndMinutes(prayer, m) }
        }
        SeeItRow(previewOpen, flip)
        if (previewOpen) {
            // Asar's own choice, or 20 minutes when it is off.
            val mins = (p.endMinutes[Prayer.ASR.raw] ?: 0).takeIf { it > 0 } ?: 20
            val word = tr(R.string.alerts_seeThis)
            ReminderTimeline(state) { _, end -> listOf(TimelinePin(end.minusSeconds(mins * 60L), word, filled = true)) }
        }
    }
}

/** One prayer: its name and one button with the choice. The button opens the pick sheet, like the iPhone. When it is on, a bar under it shows the time and Change. */
@Composable
private fun ModeRow(name: String, sub: String?, lead: String, rest: String, modes: List<AlertChoice>, value: AlertChoice, open: () -> Unit, prefs: Preferences? = null, pick: (AlertChoice) -> Unit) {
  val summary = if (rest.isEmpty()) lead else "$lead, $rest"
  val changeAria = tr(R.string.alerts_changeAria, "name" to name, "summary" to summary)
  val change = tr(R.string.alerts_change)
  var sheet by remember { mutableStateOf(false) }
  val valueWord = value.wordTr()
  val pickHint = tr(R.string.alerts_pickHint)
  Column(Modifier.fillMaxWidth().padding(start = 16.dp, end = 12.dp, top = 6.dp, bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(name, style = Txt.body, color = Palette.primary, modifier = Modifier.weight(1f))
        Row(
            Modifier.heightIn(min = 44.dp).clip(RoundedCornerShape(50)).background(Palette.primary.copy(alpha = 0.12f))
                .clickable { sheet = true }
                .padding(horizontal = 14.dp)
                .semantics(mergeDescendants = true) { contentDescription = "$name, $valueWord. $pickHint"; role = Role.Button },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            Text(valueWord, style = Txt.footnoteSemibold, color = Palette.sunArc, maxLines = 1)
            Icon(Icons.Filled.UnfoldMore, null, Modifier.size(16.dp), tint = Palette.sunArc)
        }
    }
    if (value != AlertChoice.OFF) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 44.dp).clip(RoundedCornerShape(10.dp))
                .background(Palette.primary.copy(alpha = 0.08f)).clickable(onClick = open)
                .padding(horizontal = 10.dp, vertical = 8.dp)
                .semantics(mergeDescendants = true) { contentDescription = changeAria },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(value.icon(), null, Modifier.size(16.dp), tint = if (value == AlertChoice.ALARM) Palette.sunArc else Palette.primary)
            Text(buildAnnotatedString {
                withStyle(SpanStyle(fontWeight = FontWeight.SemiBold)) { append(lead) }
                if (rest.isNotEmpty()) append(", $rest")
            }, style = Txt.footnote, color = Palette.primary, modifier = Modifier.weight(1f))
            Text("$change ›", style = Txt.footnoteSemibold, color = Palette.sunArc)
        }
    }
    if (sheet) ChoiceSheet(name, sub, modes, value, prefs, pick) { sheet = false }
  }
}

/** The pop-up that opens from a prayer row: Azan, Notification, Alarm or Off, each with what it means, then Done. Same as the iPhone. */
@Composable
private fun ChoiceSheet(name: String, sub: String?, modes: List<AlertChoice>, value: AlertChoice, prefs: Preferences?, pick: (AlertChoice) -> Unit, close: () -> Unit) {
    val context = LocalContext.current
    val hear = remember { HearIt(context) }
    DisposableEffect(Unit) { onDispose { hear.stop() } }
    AppSheet(onDismiss = { hear.stop(); close() }) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 20.dp).padding(bottom = 20.dp)) {
            Text(name, style = Txt.headline, color = Palette.primary, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
            if (sub != null) Text(sub, style = Txt.subheadline, color = Palette.secondary, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
            Spacer(Modifier.height(8.dp))
            modes.forEach { mode ->
                val on = mode == value
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 56.dp).clickable { pick(mode) }.padding(vertical = 12.dp)
                        .semantics(mergeDescendants = true) { role = Role.RadioButton; selected = on },
                    verticalAlignment = Alignment.Top,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Box(Modifier.padding(top = 2.dp).size(20.dp).clip(CircleShape).border(2.dp, if (on) Palette.sunArc else Palette.secondary, CircleShape),
                        contentAlignment = Alignment.Center) {
                        if (on) Box(Modifier.size(10.dp).clip(CircleShape).background(Palette.sunArc))
                    }
                    Column(Modifier.weight(1f)) {
                        Text(mode.wordTr(), style = Txt.bodySemibold, color = Palette.primary)
                        HelpWithHear(mode.helpTr(), mode, hear, prefs)
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            Box(Modifier.fillMaxWidth().heightIn(min = 50.dp).clip(RoundedCornerShape(14.dp)).background(Palette.sunArc).clickable { hear.stop(); close() }
                .semantics { role = Role.Button }, contentAlignment = Alignment.Center) {
                Text(tr(R.string.common_done), style = Txt.headline, color = Color(0xFF151A45))
            }
        }
    }
}

@Composable
private fun NextAlarmSection(state: AppState) {
    val r = state.resolver
    val p = state.prefs
    val context = LocalContext.current
    val snoozed = remember(state.snoozeTick, state.now) { AlarmScheduler.hasSnooze(context) }
    val next = AlarmScheduler.nextWakeUp(r, state.now)
    Section(null, tr(R.string.phone_alerts_alarmFoot)) {
        if (snoozed) ChoiceRow(tr(R.string.phone_stopSnoozed), null, false) { state.stopRinging() }
        if (next != null) {
            val forPrayer = Prayer.entries.firstOrNull { next.id.endsWith("-${it.raw}-alarm") }
            val day = whenWords(state, next.at).replaceFirstChar { it.uppercase() }
            val time = r.formatted(next.at)
            val value = when {
                next.id.endsWith("sahur") -> tr(R.string.phone_alerts_nextAtSahur, "when" to day, "time" to time)
                forPrayer != null -> tr(R.string.phone_alerts_nextAtFor, "when" to day, "time" to time, "name" to r.prayerName(forPrayer, next.at))
                else -> tr(R.string.phone_alerts_nextAt, "when" to day, "time" to time)
            }
            com.prayertimesasia.app.ui.settings.ValueRow(tr(R.string.wake_next), value)
        } else {
            com.prayertimesasia.app.ui.settings.ValueRow(tr(R.string.wake_next), tr(R.string.wake_noneOn))
        }
        if (p.anyAlarm) ChoiceRow(tr(R.string.wake_allOff), null, false) { state.turnOffAllAlarms() }
    }
}

@Composable
private fun ExtrasSection(state: AppState) {
    val r = state.resolver
    val p = state.prefs
    Section(tr(R.string.alerts_fasting)) {
        SwitchRow(tr(R.string.wake_sahur), p.sahurAlarm != null, sub = tr(R.string.wake_sahurSub, "name" to Prayer.FAJR.name(r.naming))) { on ->
            if (on) state.setSahurAlarm(SahurTiming.entries.first()) else state.turnOffSahurAlarm()
        }
        if (p.sahurAlarm != null) {
            SahurTiming.entries.forEach { t ->
                ChoiceRow(t.labelTr(r.naming), timeSoon(state) { t.date(it) }, p.sahurAlarm == t) { state.setSahurAlarm(t) }
            }
        }
    }
    if (p.sahurAlarm != null) {
        Section(tr(R.string.wake_sahurOn), tr(R.string.wake_hijriNote)) {
            SahurDay.entries.forEach { d ->
                val everyDay = SahurDay.EVERY_DAY in p.sahurDays && d != SahurDay.EVERY_DAY
                SwitchRow(d.labelTr(), d in p.sahurDays || everyDay) { on ->
                    if (everyDay) return@SwitchRow
                    state.update {
                        val days = if (on) it.sahurDays + d else it.sahurDays - d
                        it.copy(sahurDays = days.ifEmpty { setOf(SahurDay.EVERY_DAY) })
                    }
                }
            }
        }
        Column(Modifier.padding(horizontal = 16.dp)) {
            HadithView(state, HadithId.MON_THU, line = true)
            HadithView(state, HadithId.WHITE_DAYS, line = true)
        }
    }
    val aboutWord = tr(R.string.alerts_aboutHere)
    fun about(at: (PrayerDay) -> Instant) = timeSoon(state, at)?.let { " " + AppWords.fill(aboutWord, arrayOf("time" to it)) } ?: ""
    val lastThird = about { day -> r.blessedTimes(day).firstOrNull { it.first == BlessedTime.LAST_THIRD }?.second ?: Instant.EPOCH }
    Section(tr(R.string.alerts_ramadanOnly), tr(R.string.alerts_ramadanFoot)) {
        SwitchRow(tr(R.string.settings_imsakAlert), p.imsakAlert, sub = tr(R.string.settings_imsakAlertSub) + about { r.imsak(it).minusSeconds(600) }) { on -> state.setRamadanAlert(on) { q, v -> q.copy(imsakAlert = v) } }
        SwitchRow(tr(R.string.settings_berbukaAlert), p.berbukaAlert, sub = tr(R.string.settings_berbukaAlertSub, "name" to Prayer.MAGHRIB.name(r.naming)) + about { it.time(Prayer.MAGHRIB) }) { on -> state.setRamadanAlert(on) { q, v -> q.copy(berbukaAlert = v) } }
        SwitchRow(tr(R.string.settings_qiyam), p.qiyamAlert, sub = tr(R.string.settings_qiyamSub) + lastThird) { on -> state.setRamadanAlert(on) { q, v -> q.copy(qiyamAlert = v) } }
    }
}

/** Reminders page: the tracker nudge before time runs out. */
@Composable
private fun NudgeSection(state: AppState, previewOpen: Boolean, flip: () -> Unit) {
    val p = state.prefs
    if (p.trackerEnabled) {
        Section(null) {
            SwitchRow(tr(R.string.settings_nudge), p.windowNudge, sub = tr(R.string.phone_alerts_nudgeSub)) { on ->
                state.update { it.copy(windowNudge = on) }
            }
            SeeItRow(previewOpen, flip)
            if (previewOpen) {
                val word = tr(R.string.alerts_seeThis)
                ReminderTimeline(state) { _, end -> listOf(TimelinePin(end.minusSeconds(30 * 60L), word, filled = true)) }
            }
        }
    }
}

@Composable
private fun AzanSection(state: AppState, go: (String?) -> Unit) {
    val p = state.prefs
    val context = LocalContext.current
    Section(null, tr(R.string.phone_alerts_soundFoot)) {
        if (Azan.isAvailable(context)) {
            SwitchRow(tr(R.string.settings_azan), p.azanSound, sub = tr(R.string.phone_alerts_azanSub)) { on -> state.update { it.copy(azanSound = on) } }
            // Short call or full azan. Their own azan (the last row here) replaces both, so the choice hides then.
            if (p.azanSound && Azan.voices(context).isNotEmpty()) {
                AzanChoiceRows(state, go)
            } else {
                OwnAzanRow(OwnAzan.isSet(context)) { go("ownAzan") }
            }
        } else {
            OwnAzanRow(OwnAzan.isSet(context)) { go("ownAzan") }
        }
    }
}

@Composable
private fun OwnAzanRow(ownSet: Boolean, open: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp).clickable(onClick = open).padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(tr(R.string.phone_azan_own), style = Txt.body, color = Palette.primary)
            Text(if (ownSet) tr(R.string.phone_alerts_yourFile) else "Pick an audio file on this phone", style = Txt.footnote, color = Palette.secondary)
        }
        Text(if (ownSet) tr(R.string.common_on) else tr(R.string.common_off), style = Txt.body, color = Palette.secondary)
        Icon(Icons.Filled.ChevronRight, null, Modifier.size(20.dp), tint = Palette.secondary)
    }
}

@Composable
private fun QuietSection(state: AppState) {
    val r = state.resolver
    val p = state.prefs
    Section(null) {
        SwitchRow(tr(R.string.settings_buzzOnly), p.buzzOnly, sub = tr(R.string.alerts_buzzSub)) { on -> state.update { it.copy(buzzOnly = on) } }
        SwitchRow(tr(R.string.settings_quietHours), p.quietHours, sub = tr(R.string.alerts_quietSub, "name" to Prayer.FAJR.name(r.naming))) { on -> state.update { it.copy(quietHours = on) } }
        if (p.quietHours) {
            val halfHours = (0 until 1440 step 30).toList()
            PickerRow(tr(R.string.settings_from), r.clock(p.quietFrom), halfHours.map { r.clock(it) to it }, p.quietFrom) { m -> state.update { it.copy(quietFrom = m) } }
            PickerRow(tr(R.string.settings_until), r.clock(p.quietTo), halfHours.map { r.clock(it) to it }, p.quietTo) { m -> state.update { it.copy(quietTo = m) } }
        }
    }
}

/** Which voice and how long. Tapping a choice picks it and plays it; tapping again stops it. */
@Composable
private fun AzanChoiceRows(state: AppState, go: (String?) -> Unit) {
    val context = LocalContext.current
    val p = state.prefs
    val voice = Azan.voiceOrDefault(context, p.azanVoice) ?: return
    val voices = Azan.voices(context)
    var player by remember { mutableStateOf<MediaPlayer?>(null) }
    var playing by remember { mutableStateOf<String?>(null) }
    fun stop() { player?.let { mp -> runCatching { mp.stop() }; mp.release() }; player = null; playing = null }
    fun play(key: String, v: String, full: Boolean) {
        if (playing == key) { stop(); return }
        stop()
        val uri = Azan.uri(context, v, Azan.kindFor(context, v, full, fajr = false)) ?: return
        player = MediaPlayer().apply {
            setAudioAttributes(Azan.attributes)
            setDataSource(context, uri)
            setOnCompletionListener { stop() }
            prepare()
            start()
        }
        playing = key
    }
    DisposableEffect(Unit) { onDispose { stop() } }
    val ownSet = OwnAzan.isSet(context)
    val ownRow: @Composable () -> Unit = {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 52.dp).clickable { go("ownAzan") }.padding(horizontal = 16.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(Modifier.weight(1f)) {
                Text("Your own azan", style = Txt.body, color = Palette.primary)
                Text(if (ownSet) "Your file plays for every prayer" else "Pick an audio file on this phone", style = Txt.footnote, color = Palette.secondary)
            }
            Text(if (ownSet) tr(R.string.common_on) else tr(R.string.common_off), style = Txt.body, color = Palette.secondary)
            Icon(Icons.Filled.ChevronRight, null, Modifier.size(20.dp), tint = Palette.secondary)
        }
    }
    if (ownSet) { ownRow(); return }
    if (voices.size > 1) {
        Text(tr(R.string.alerts_azanVoice), style = Txt.footnote, color = Palette.secondary,
            modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 10.dp, bottom = 2.dp))
        for (v in voices) {
            val note = when {
                !Azan.has(context, v, Azan.Kind.FULL) -> tr(R.string.voice_shortOnly)
                Azan.has(context, v, Azan.Kind.FAJR) -> tr(R.string.voice_fajrToo)
                else -> null
            }
            val name = voiceName(v)
            val selected = v == voice
            val described = tr(R.string.phone_alerts_selected, "label" to name)
            val playWord = "${tr(if (playing == v) R.string.alerts_azanStop else R.string.alerts_azanListen)}, $name"
            Row(
                Modifier.fillMaxWidth().heightIn(min = 52.dp).clickable { state.update { it.copy(azanVoice = v) } }
                    .padding(start = 6.dp, end = 16.dp, top = 6.dp, bottom = 6.dp)
                    .semantics { if (selected) contentDescription = described },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Box(Modifier.size(48.dp).clip(CircleShape).clickable { play(v, v, full = false) }
                    .semantics { contentDescription = playWord },
                    contentAlignment = Alignment.Center) {
                    Icon(if (playing == v) Icons.Filled.StopCircle else Icons.Filled.PlayCircle, null, Modifier.size(30.dp), tint = Palette.accent)
                }
                Column(Modifier.weight(1f)) {
                    Text(name, style = Txt.body, color = Palette.primary)
                    if (note != null) Text(note, style = Txt.footnote, color = Palette.secondary)
                }
                Icon(Icons.Filled.Check, null, Modifier.size(20.dp), tint = if (selected) Palette.sunArc else Color.Transparent)
            }
        }
    }
    ownRow()
    if (Azan.has(context, voice, Azan.Kind.FULL)) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(tr(R.string.alerts_azanLength), style = Txt.body, color = Palette.primary, modifier = Modifier.weight(1f))
            val lengths = listOf(false, true)
            SingleChoiceSegmentedButtonRow(Modifier.width(210.dp)) {
                lengths.forEachIndexed { i, full ->
                    val word = if (full) tr(R.string.alerts_azanFull) else tr(R.string.alerts_azanShort)
                    SegmentedButton(p.azanFull == full, {
                        state.update { it.copy(azanFull = full) }
                        play(if (full) "full" else "short", voice, full)
                    }, SegmentedButtonDefaults.itemShape(i, lengths.size),
                        colors = SegmentedButtonDefaults.colors(
                            activeContainerColor = Palette.accent.copy(alpha = 0.35f), activeContentColor = Palette.primary,
                            inactiveContainerColor = Color.Transparent, inactiveContentColor = Palette.primary,
                            activeBorderColor = Palette.accent, inactiveBorderColor = Palette.accent),
                        icon = {}) { Text(word, style = Txt.footnoteSemibold, maxLines = 1) }
                }
            }
        }
        Text(tr(R.string.alerts_azanLengthSub, "name" to Prayer.FAJR.name(state.resolver.naming)), style = Txt.footnote, color = Palette.secondary,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp))
    }
    Text(tr(R.string.alerts_azanVoiceSub), style = Txt.caption, color = Palette.secondary,
        modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 4.dp, bottom = 10.dp))
}

@Composable
private fun voiceName(v: String): String = when (v) {
    "asim" -> tr(R.string.voice_asim)
    "makkah" -> tr(R.string.voice_makkah)
    "khalaf" -> tr(R.string.voice_khalaf)
    "habib" -> tr(R.string.voice_habib)
    "sudais" -> tr(R.string.voice_sudais)
    "aqsa" -> tr(R.string.voice_aqsa)
    "egypt" -> tr(R.string.voice_egypt)
    "madinah" -> tr(R.string.voice_madinah)
    else -> v
}

@Composable
private fun WakeHadith() {
    Column(Modifier.padding(horizontal = 32.dp).padding(top = 16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text("اللَّهُمَّ بَارِكْ لِأُمَّتِي فِي بُكُورِهَا", style = Txt.title3.copy(textDirection = TextDirection.Rtl),
            color = Palette.primary, textAlign = TextAlign.End, modifier = Modifier.fillMaxWidth())
        Text("“${tr(R.string.alerts_morningsHadith)}”", style = Txt.body.copy(fontStyle = FontStyle.Italic), color = Palette.primary)
        Text(tr(R.string.alerts_morningsSource), style = Txt.footnote, color = Palette.secondary)
    }
}

// MARK: - The big cards on a page

private fun AlertChoice.icon(): ImageVector = when (this) {
    AlertChoice.OFF -> Icons.Outlined.NotificationsOff
    AlertChoice.NOTIFY -> Icons.Filled.Notifications
    AlertChoice.ALARM -> Icons.Filled.Alarm
    AlertChoice.AZAN -> Icons.AutoMirrored.Filled.VolumeUp
}

@Composable
private fun ModeCards(modes: List<AlertChoice>, value: AlertChoice, alarmHelp: String? = null, hear: HearIt? = null, prefs: Preferences? = null, pick: (AlertChoice) -> Unit) {
    modes.forEach { mode ->
        val on = mode == value
        Row(
            Modifier.fillMaxWidth().heightIn(min = 56.dp).clickable { pick(mode) }.padding(horizontal = 16.dp, vertical = 12.dp)
                .semantics { role = Role.RadioButton; selected = on },
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Icon(mode.icon(), null, Modifier.size(22.dp), tint = if (mode == AlertChoice.ALARM) Palette.sunArc else Palette.primary)
            Column(Modifier.weight(1f)) {
                Text(mode.wordTr(), style = Txt.bodySemibold, color = Palette.primary)
                HelpWithHear(if (mode == AlertChoice.ALARM) alarmHelp ?: mode.helpTr() else mode.helpTr(), mode, hear, prefs)
            }
            Icon(Icons.Filled.CheckCircle, null, Modifier.size(22.dp), tint = if (on) Palette.sunArc else Color.Transparent)
        }
    }
}

/** A choice's help line, with a small Hear it beside it for Azan, Notification and Alarm. Hear it never changes the choice. */
@Composable
private fun HelpWithHear(help: String, mode: AlertChoice, hear: HearIt?, prefs: Preferences?) {
    if (hear == null || prefs == null || mode == AlertChoice.OFF) {
        Text(help, style = Txt.footnote, color = Palette.secondary)
        return
    }
    val playing = hear.playing == mode
    val word = tr(if (playing) R.string.alerts_azanStop else R.string.alerts_hearIt)
    val spoken = "$word, ${mode.wordTr()}"
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(help, style = Txt.footnote, color = Palette.secondary, modifier = Modifier.weight(1f))
        Box(
            Modifier.heightIn(min = 44.dp).clip(RoundedCornerShape(10.dp)).clickable { hear.toggle(mode, prefs) }
                .semantics { contentDescription = spoken; role = Role.Button }.padding(horizontal = 8.dp),
            contentAlignment = Alignment.Center,
        ) {
            Text(word, style = Txt.footnoteSemibold, color = Palette.sunArc, maxLines = 1)
        }
    }
}

/**
 * Hear it on a prayer's alert choices: the short call of the chosen azan voice (or their own azan), the
 * phone's own notification sound for a few seconds, or the chosen alarm sound for a few seconds.
 * One sound at a time; the page stops it when it goes away.
 */
private class HearIt(private val context: Context) {
    var playing by mutableStateOf<AlertChoice?>(null)
        private set
    private var player: MediaPlayer? = null
    private var tone: android.media.Ringtone? = null
    private val alarm = AlarmPreview()
    private val handler = android.os.Handler(android.os.Looper.getMainLooper())

    fun toggle(choice: AlertChoice, prefs: Preferences) {
        if (playing == choice) { stop(); return }
        stop()
        val started = when (choice) {
            AlertChoice.AZAN -> azan(prefs)
            AlertChoice.NOTIFY -> notification()
            AlertChoice.ALARM -> {
                // Classic is the phone's own alarm sound, which plays here as it rings.
                alarm.play(context, com.prayertimesasia.app.alarms.Notifications.alarmUri(context, prefs.alarmSound, prefs.alarmRingtone))
                true
            }
            AlertChoice.OFF -> false
        }
        if (!started) return
        playing = choice
        // The notification and alarm previews end by themselves after a few seconds; the button reads Hear it again then.
        if (choice != AlertChoice.AZAN) handler.postDelayed({ if (playing == choice) stop() }, if (choice == AlertChoice.ALARM) 5000L else 4000L)
    }

    private fun azan(prefs: Preferences): Boolean {
        val uri = if (OwnAzan.isSet(context)) OwnAzan.uri(context)
            else Azan.voiceOrDefault(context, prefs.azanVoice)?.let { v -> Azan.uri(context, v, Azan.kindFor(context, v, full = false, fajr = false)) }
        uri ?: return false
        val mp = MediaPlayer()
        val ok = runCatching {
            mp.setAudioAttributes(Azan.attributes)
            mp.setDataSource(context, uri)
            mp.setOnCompletionListener { this@HearIt.stop() }
            mp.prepare()
            mp.start()
        }.isSuccess
        if (!ok) { mp.release(); return false }
        player = mp
        return true
    }

    private fun notification(): Boolean {
        val uri = android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_NOTIFICATION) ?: return false
        val r = runCatching { android.media.RingtoneManager.getRingtone(context, uri) }.getOrNull() ?: return false
        r.audioAttributes = android.media.AudioAttributes.Builder()
            .setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        runCatching { r.play() }
        tone = r
        return true
    }

    fun stop() {
        handler.removeCallbacksAndMessages(null)
        player?.let { mp -> runCatching { mp.stop() }; mp.release() }
        player = null
        runCatching { tone?.stop() }
        tone = null
        alarm.stop()
        playing = null
    }
}

// MARK: - One prayer's page

@Composable
private fun PrayerAlertPage(state: AppState, prayer: Prayer) {
    val r = state.resolver
    val p = state.prefs
    val name = prayer.name(r.naming)
    val mode = p.alertMode(prayer)
    val choice = p.alertChoice(prayer, Azan.isAvailable(LocalContext.current))
    val next = alertNext(state, prayer)
    if (mode != AlertMode.OFF && next != null) {
        Row(
            Modifier.padding(horizontal = 16.dp, vertical = 8.dp).fillMaxWidth().clip(RoundedCornerShape(14.dp))
                .background(Palette.primary.copy(alpha = 0.08f)).padding(16.dp)
                .semantics(mergeDescendants = true) {},
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Icon(choice.icon(), null, Modifier.size(30.dp), tint = if (mode == AlertMode.ALARM) Palette.sunArc else Palette.primary)
            Column {
                Text(r.formatted(next), style = Txt.title2, color = Palette.primary)
                Text(tr(if (mode == AlertMode.ALARM) R.string.alerts_bigAlarm else R.string.alerts_bigNotify, "name" to name, "when" to whenWords(state, next)),
                    style = Txt.footnote, color = Palette.secondary)
            }
        }
    }
    val fajrHelp = tr(R.string.phone_alerts_helpAlarmFajr, "name" to name)
    val context = LocalContext.current
    val hear = remember { HearIt(context) }
    DisposableEffect(Unit) { onDispose { hear.stop() } }
    Section(tr(R.string.alerts_howReach, "name" to name)) {
        ModeCards(AlertChoice.choices(prayer, Azan.isAvailable(context)), choice,
            alarmHelp = if (prayer == Prayer.FAJR) fajrHelp else null, hear = hear, prefs = p) {
            state.setAlertChoice(prayer, it)
        }
    }
    if (mode == AlertMode.ALARM && prayer == Prayer.FAJR) {
        Section(tr(R.string.alerts_whenAlarm), tr(R.string.alerts_movesWith, "name" to name)) {
            WakeUpTiming.entries.forEach { t ->
                ChoiceRow(t.labelTr(r.naming), timeSoon(state) { t.date(it) }, p.wakeUp == t) { state.setWakeUp(t) }
            }
        }
    }
    if (mode == AlertMode.ALARM && prayer in PrayerAlarmTiming.prayers) {
        Section(tr(R.string.alerts_whenAlarm)) {
            PrayerAlarmTiming.choices(prayer).forEach { t ->
                ChoiceRow(t.labelTr(), timeSoon(state) { t.date(it.time(prayer), PrayerAlarmTiming.end(prayer, it)) }, p.alarm(prayer) == t) {
                    state.setPrayerAlarm(prayer, t)
                }
            }
        }
    }
    if (mode == AlertMode.ALARM && !p.alarmAtStart(prayer)) {
        Section(null) {
            SwitchRow(tr(R.string.alerts_notifyToo), p.notifies(prayer), sub = tr(R.string.alerts_notifyTooSub, "name" to name)) { on ->
                state.update { it.withNotify(on, prayer) }
            }
        }
    }
    if (mode == AlertMode.NOTIFY && prayer != Prayer.SUNRISE) {
        val offWord = tr(R.string.common_off)
        val minBefore = AlarmScheduler.REMINDER_CHOICES.map { tr(R.string.common_minBefore, "n" to it) to it }
        Section(null, tr(R.string.alerts_headsUpSame)) {
            PickerRow(tr(R.string.alerts_headsUp), if (p.reminderMinutesBefore > 0) tr(R.string.common_minBefore, "n" to p.reminderMinutesBefore) else offWord,
                listOf(offWord to 0) + minBefore, p.reminderMinutesBefore) { m ->
                if (m > 0) state.enableReminder(m) else state.update { it.copy(reminderMinutesBefore = 0) }
            }
        }
    }
    if (prayer == Prayer.FAJR && p.wakeUp == WakeUpTiming.FAJR_MINUS_30) {
        Column(Modifier.padding(horizontal = 16.dp)) { HadithView(state, HadithId.NIGHT_PRAYER, line = true) }
    }
}

// MARK: - Friday

@Composable
private fun FridayAlertPage(state: AppState) {
    Section(tr(R.string.alerts_howReminder)) {
        ModeCards(listOf(AlertChoice.NOTIFY, AlertChoice.ALARM, AlertChoice.OFF), state.prefs.fridayMode.toChoice()) { state.setFridayMode(it.toMode()) }
    }
    JumuahLeaveSection(state)
}

// MARK: - Check my phone

/** What this phone allows, read from its own settings, with a way to fix each one. Looks again every few seconds. */
@Composable
private fun CheckPhonePage(state: AppState) {
    val context = LocalContext.current
    var tick by remember { mutableStateOf(0) }
    LaunchedEffect(Unit) {
        while (true) { kotlinx.coroutines.delay(2000); tick++ }
    }
    val check = remember(tick) { PhoneCheck.read(context) }
    val p = state.prefs
    TestStep(state)
    RunwayRow(state)
    Section(tr(R.string.phone_check_notifications), tr(R.string.phone_check_notificationsFoot)) {
        CheckRow(
            if (check.notificationsAllowed) tr(R.string.phone_check_notifyOn) else tr(R.string.phone_check_notifyOff),
            if (check.notificationsAllowed) null else tr(R.string.phone_check_notifyOffSub),
            check.notificationsAllowed,
            if (check.notificationsAllowed) null else tr(R.string.common_turnOn) to { PhoneCheck.openNotificationSettings(context) },
        )
        if (check.channelsOff) {
            CheckRow(tr(R.string.alerts_nfChannelOff), tr(R.string.alerts_nfChannelOffSub), false,
                tr(R.string.common_turnOn) to { PhoneCheck.openNotificationSettings(context) })
        }
        CheckRow(
            if (check.silent) tr(R.string.phone_check_silent) else tr(R.string.phone_check_soundOn),
            if (check.silent) tr(R.string.phone_check_silentSub) else null,
            !check.silent,
            null,
        )
        CheckRow(
            if (check.doNotDisturb) tr(R.string.phone_check_dndOn) else tr(R.string.phone_check_dndOff),
            if (check.doNotDisturb) tr(R.string.phone_check_dndSub) else null,
            !check.doNotDisturb,
            if (check.doNotDisturb) tr(R.string.phone_check_allowApp) to { PhoneCheck.openNotificationSettings(context) } else null,
        )
    }
    Section(tr(R.string.settings_alarmsGroup), tr(R.string.phone_check_alarmsFoot)) {
        CheckRow(
            if (check.exactAlarms) tr(R.string.phone_check_exactOn) else tr(R.string.phone_check_exactOff),
            if (check.exactAlarms) null else tr(R.string.phone_check_exactOffSub),
            check.exactAlarms,
            if (check.exactAlarms) null else tr(R.string.qibla_allow) to { PhoneCheck.openExactAlarmSettings(context) },
        )
        CheckRow(
            if (check.batteryFree) tr(R.string.phone_check_batteryOn) else tr(R.string.phone_check_batteryOff),
            if (check.batteryFree) null else tr(R.string.phone_check_batteryOffSub),
            check.batteryFree,
            if (check.batteryFree) null else tr(R.string.phone_check_change) to { PhoneCheck.openBatterySettings(context) },
        )
        PhoneMaker.detect()?.let { maker ->
            CheckRow(tr(R.string.phone_maker_checkRow, "brand" to maker.brand), tr(R.string.phone_maker_checkRowSub), false,
                tr(R.string.phone_maker_checkOpen) to { state.openPhoneMakerGuide() })
        }
    }
    if (p.fridayMode == AlertMode.NOTIFY) {
        val friday = Prayer.DHUHR.name(state.resolver.naming, true)
        Section(null, tr(R.string.phone_check_fridayNotify, "friday" to friday)) {
            ChoiceRow(tr(R.string.phone_check_makeAlarm, "friday" to friday), null, false) { state.setFridayMode(AlertMode.ALARM) }
        }
    }
    Text(tr(R.string.phone_check_tip),
        style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(horizontal = 32.dp, vertical = 12.dp))
}

@Composable
private fun CheckRow(title: String, detail: String?, ok: Boolean, fix: Pair<String, () -> Unit>?) {
    val status = if (ok) tr(R.string.common_ok) else tr(R.string.phone_check_needsLook)
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 16.dp, vertical = 10.dp)
            .semantics(mergeDescendants = true) { stateDescription = status },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(Modifier.size(10.dp).clip(CircleShape).background(if (ok) Palette.success else Palette.sunArc))
        Column(Modifier.weight(1f)) {
            Text(title, style = Txt.body, color = Palette.primary)
            if (detail != null) Text(detail, style = Txt.footnote, color = Palette.secondary)
        }
        if (fix != null) {
            Text(fix.first, style = Txt.footnoteSemibold, color = Color.Black,
                modifier = Modifier.clip(CircleShape).background(Palette.sunArc).clickable(onClick = fix.second)
                    .padding(horizontal = 12.dp, vertical = 8.dp))
        }
    }
}

/** This phone's own settings that decide whether alerts and alarms are heard. */
private data class PhoneCheck(
    val notificationsAllowed: Boolean,
    val silent: Boolean,
    val doNotDisturb: Boolean,
    val exactAlarms: Boolean,
    val batteryFree: Boolean,
    /** One of our alert types (prayer times, reminders, alarms) is switched off in the phone's settings. */
    val channelsOff: Boolean,
) {
    companion object {
        fun read(context: Context): PhoneCheck {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            return PhoneCheck(
                notificationsAllowed = nm.areNotificationsEnabled(),
                silent = audio.ringerMode != AudioManager.RINGER_MODE_NORMAL,
                doNotDisturb = nm.currentInterruptionFilter > NotificationManager.INTERRUPTION_FILTER_ALL,
                exactAlarms = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms(),
                batteryFree = power.isIgnoringBatteryOptimizations(context.packageName),
                channelsOff = Build.VERSION.SDK_INT >= 26 && listOf(
                    com.prayertimesasia.app.alarms.Notifications.PRAYER,
                    com.prayertimesasia.app.alarms.Notifications.REMINDER,
                    com.prayertimesasia.app.alarms.Notifications.WAKE,
                ).any { nm.getNotificationChannel(it)?.importance == NotificationManager.IMPORTANCE_NONE },
            )
        }

        fun openNotificationSettings(context: Context) = open(context,
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))

        fun openExactAlarmSettings(context: Context) {
            if (Build.VERSION.SDK_INT >= 31) open(context, Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${context.packageName}")))
        }

        fun openBatterySettings(context: Context) = open(context, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))

        private fun open(context: Context, intent: Intent) {
            runCatching { context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
        }
    }
}

/** Step 1 of "Alerts not firing?": send a real test, then ask what happened and say the fix. */
private enum class HearPhase { START, COMING, SAW, HEARD, GOOD, NO_SOUND, NO_BANNER, BLOCKED }

private class HearReason(
    val id: String,
    val title: String,
    val steps: List<String>,
    val tip: String? = null,
    val button: String? = null,
    val action: (() -> Unit)? = null,
)

/** Make sure you hear it: send a real test, ask what happened one question at a time, and walk
 *  through the usual reasons when there was no banner or no sound. Test again is always one tap away. */
@Composable
private fun TestStep(state: AppState) {
    val context = androidx.compose.ui.platform.LocalContext.current
    val scope = androidx.compose.runtime.rememberCoroutineScope()
    var phase by remember { mutableStateOf(HearPhase.START) }
    var seconds by remember { mutableStateOf(4) }
    var open by remember { mutableStateOf<String?>(null) }
    var job by remember { mutableStateOf<kotlinx.coroutines.Job?>(null) }
    val current = state.resolver.current(java.time.Instant.now())
    val name = current?.let { state.resolver.prayerName(it.first, it.second) } ?: Prayer.FAJR.name(state.resolver.naming)
    val title = tr(R.string.notify_testTitle, "name" to name)
    val body = tr(R.string.notify_testBody)
    val fajr = Prayer.FAJR.name(state.resolver.naming)

    DisposableEffect(Unit) { onDispose { job?.cancel() } }

    fun begin() {
        job?.cancel()
        open = null
        seconds = 4
        phase = HearPhase.COMING
        job = scope.launch {
            val ok = state.sendTestAlert(title, body)
            if (!ok) { phase = HearPhase.BLOCKED; return@launch }
            while (seconds > 0) { kotlinx.coroutines.delay(1000); seconds-- }
            phase = HearPhase.SAW
        }
    }

    val soundReasons = listOf(
        HearReason("silent", tr(R.string.hear_aSilent), listOf(tr(R.string.hear_aSilentS1), tr(R.string.hear_aSilentS2)), tip = tr(R.string.hear_rSilentTip)),
        HearReason("dnd", tr(R.string.hear_aDnd), listOf(tr(R.string.hear_aDndS1), tr(R.string.hear_aDndS2)), tip = tr(R.string.hear_rFocusTip)),
        HearReason("sound", tr(R.string.hear_rSound), listOf(tr(R.string.hear_rSoundS1), tr(R.string.hear_aChannelS2)),
            button = tr(R.string.phone_alerts_openSettings), action = { PhoneCheck.openNotificationSettings(context) }),
        HearReason("alarm", tr(R.string.hear_rAlarm), listOf(tr(R.string.hear_rAlarmS1), tr(R.string.hear_rAlarmS2, "name" to fajr)),
            button = tr(R.string.alerts_nfMakeAlarm, "name" to fajr), action = { state.setAlertMode(Prayer.FAJR, AlertMode.ALARM) }),
    )
    val bannerReasons = listOf(
        HearReason("off", tr(R.string.hear_rOff), listOf(tr(R.string.hear_rSoundS1), tr(R.string.hear_rOffS2)),
            button = tr(R.string.phone_alerts_openSettings), action = { PhoneCheck.openNotificationSettings(context) }),
        HearReason("dnd", tr(R.string.hear_aDnd), listOf(tr(R.string.hear_aDndS1), tr(R.string.hear_aDndS2)), tip = tr(R.string.hear_rFocusTip)),
        HearReason("battery", tr(R.string.hear_aBattery), listOf(tr(R.string.hear_aBatteryS1), tr(R.string.hear_aBatteryS2)),
            button = tr(R.string.phone_alerts_openSettings), action = { PhoneCheck.openBatterySettings(context) }),
    )

    Column(
        Modifier.padding(horizontal = 16.dp, vertical = 8.dp).fillMaxWidth()
            .clip(RoundedCornerShape(14.dp)).background(Palette.sunArc.copy(alpha = 0.14f)).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        when (phase) {
            HearPhase.START -> {
                HearStep(1)
                HearHeading(tr(R.string.hear_sendTitle), tr(R.string.hear_sendSub))
                HearButton(tr(R.string.settings_testAlert), primary = true) { begin() }
            }
            HearPhase.BLOCKED -> {
                Text(tr(R.string.test_blocked), style = Txt.footnote, color = Palette.secondary)
                HearButton(tr(R.string.hear_testAgain), primary = true) { begin() }
            }
            HearPhase.COMING -> {
                HearStep(1)
                Text(tr(R.string.hear_comingTitle, "n" to seconds.toString()), style = Txt.subheadlineSemibold, color = Palette.sunArc)
                Text(tr(R.string.hear_comingSub), style = Txt.footnote, color = Palette.secondary)
                HearButton(tr(R.string.hear_restart), primary = false) { job?.cancel(); phase = HearPhase.START }
            }
            HearPhase.SAW -> {
                HearStep(2)
                HearHeading(tr(R.string.hear_sawTitle), tr(R.string.hear_sawSub))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    HearButton(tr(R.string.hear_yesSaw), primary = true) { phase = HearPhase.HEARD }
                    HearButton(tr(R.string.alerts_nfNo), primary = false) { open = "off"; phase = HearPhase.NO_BANNER }
                }
                HearButton(tr(R.string.hear_restart), primary = false) { begin() }
            }
            HearPhase.HEARD -> {
                HearStep(3)
                HearHeading(tr(R.string.hear_heardTitle), tr(R.string.hear_heardSub))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    HearButton(tr(R.string.hear_yesHeard), primary = true) { phase = HearPhase.GOOD }
                    HearButton(tr(R.string.alerts_nfNo), primary = false) { open = "silent"; phase = HearPhase.NO_SOUND }
                }
                HearButton(tr(R.string.hear_restart), primary = false) { begin() }
            }
            HearPhase.GOOD -> {
                Text(tr(R.string.hear_allGood), style = Txt.subheadlineSemibold, color = Palette.primary)
                HearButton(tr(R.string.hear_testAgain), primary = false) { begin() }
            }
            HearPhase.NO_SOUND, HearPhase.NO_BANNER -> {
                val sound = phase == HearPhase.NO_SOUND
                HearHeading(
                    tr(if (sound) R.string.hear_noSoundTitle else R.string.hear_noAlertTitle),
                    tr(if (sound) R.string.hear_noSoundSub else R.string.hear_noAlertSub),
                )
                (if (sound) soundReasons else bannerReasons).forEachIndexed { i, r ->
                    val isOpen = open == r.id
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = 48.dp).clip(RoundedCornerShape(12.dp))
                            .clickable { open = if (isOpen) null else r.id }.padding(vertical = 4.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        verticalAlignment = androidx.compose.ui.Alignment.CenterVertically,
                    ) {
                        Text("${i + 1}", style = Txt.footnoteSemibold, color = Palette.sunArc,
                            modifier = Modifier.size(28.dp).clip(CircleShape).background(Palette.sunArc.copy(alpha = 0.18f)).padding(top = 5.dp),
                            textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                        Text(r.title, style = Txt.subheadlineSemibold, color = Palette.primary, modifier = Modifier.weight(1f))
                    }
                    if (isOpen) {
                        Column(Modifier.padding(start = 38.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            r.steps.forEachIndexed { n, s -> Text("${n + 1}. $s", style = Txt.footnote, color = Palette.primary) }
                            r.tip?.let { Text(it, style = Txt.footnote, color = Palette.secondary) }
                            if (r.button != null && r.action != null) HearButton(r.button, primary = false) { r.action.invoke() }
                            HearButton(tr(R.string.hear_didThis), primary = true) { begin() }
                        }
                    }
                }
                HearButton(tr(R.string.hear_restart), primary = false) { begin() }
            }
        }
    }
}

@Composable
private fun HearStep(n: Int) =
    Text(tr(R.string.hear_stepN, "n" to n.toString()).uppercase(), style = Txt.footnoteSemibold, color = Palette.sunArc)

@Composable
private fun HearHeading(title: String, sub: String) {
    Text(title, style = Txt.subheadlineSemibold, color = Palette.primary)
    Text(sub, style = Txt.footnote, color = Palette.secondary)
}

@Composable
private fun HearButton(label: String, primary: Boolean, onClick: () -> Unit) {
    Text(label, style = Txt.footnoteSemibold, color = if (primary) Color.Black else Palette.primary,
        textAlign = androidx.compose.ui.text.style.TextAlign.Center,
        modifier = Modifier.heightIn(min = 44.dp).clip(CircleShape)
            .background(if (primary) Palette.sunArc else Palette.secondary.copy(alpha = 0.15f))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 12.dp))
}

/** How far ahead alerts are planned. They are planned again every time one rings or the app opens. */
@Composable
private fun RunwayRow(state: AppState) {
    val until = AlarmScheduler.plan(state.resolver, Instant.now())
        .filter { it.kind != AlarmScheduler.Kind.REFRESH }.maxOfOrNull { it.at } ?: return
    val ok = until.isAfter(Instant.now().plus(java.time.Duration.ofHours(12)))
    val date = java.time.format.DateTimeFormatter.ofPattern("EEE d MMM").withZone(java.time.ZoneId.systemDefault()).format(until)
    Section(null) {
        CheckRow(tr(R.string.alerts_nfRunway, "date" to date),
            tr(if (ok) R.string.alerts_nfRunwayOk else R.string.alerts_nfRunwayLow), ok, null)
    }
}
