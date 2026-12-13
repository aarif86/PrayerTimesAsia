package com.prayertimesasia.core

/**
 * One choice per prayer in "Alerts and alarms": Off, Notify or Alarm.
 * Same rules in web core/alertMode.ts and ios Services/AlertMode.swift.
 *
 * Nothing new is saved. The choice is read from the settings the app already had:
 * Notify is a prayer in notifyPrayers (with notificationsEnabled), Alarm is that
 * prayer's alarm (wakeUp for Subuh). A prayer can have an alarm and a notification
 * when it begins, which the Alarm page shows as "Notification too".
 */
enum class AlertMode(val word: String, val help: String) {
    OFF("Off", "Nothing for this prayer"),
    NOTIFY("Notify", "A notification with sound. Quiet when your phone is on silent or Do Not Disturb."),
    ALARM("Alarm", "Rings until you stop it, even on silent and Do Not Disturb. Snooze 5 min.");

    companion object {
        /** Syuruk is only a note that Subuh has ended: no alarm for it. */
        fun modes(prayer: Prayer): List<AlertMode> = if (prayer == Prayer.SUNRISE) listOf(OFF, NOTIFY) else entries
        const val DEFAULT_FRIDAY_MINUTES = 30
    }
}

/**
 * The three words people see, plus Off: Azan, Notification, Alarm. Azan and Notification are both
 * a notification at prayer time, one with the call to prayer and one quiet. Same rules as web
 * AlertChoice and iPhone AlertChoice. Nothing new is saved except quietPrayers.
 */
enum class AlertChoice(val word: String) {
    AZAN("Azan"), NOTIFY("Notification"), ALARM("Alarm"), OFF("Off");

    companion object {
        /** Syuruk only says Subuh has ended, so it has no azan and no alarm. Azan is for the five prayers. */
        fun choices(prayer: Prayer, azanAvailable: Boolean = true): List<AlertChoice> =
            if (prayer == Prayer.SUNRISE) listOf(NOTIFY, OFF) else (if (azanAvailable) listOf(AZAN) else emptyList()) + listOf(NOTIFY, ALARM, OFF)
    }
}

/** Does this prayer's notification play the azan? Needs the azan switch on and the prayer not kept quiet. */
fun Preferences.azanPlays(prayer: Prayer): Boolean = azanSound && prayer != Prayer.SUNRISE && prayer !in quietPrayers

fun Preferences.alertChoice(prayer: Prayer, azanAvailable: Boolean = true): AlertChoice = when (alertMode(prayer)) {
    AlertMode.OFF -> AlertChoice.OFF
    AlertMode.ALARM -> AlertChoice.ALARM
    AlertMode.NOTIFY -> if (azanPlays(prayer) && azanAvailable) AlertChoice.AZAN else AlertChoice.NOTIFY
}

/** Azan, Notification, Alarm or Off for one prayer. Azan and Notification change only this prayer. */
fun Preferences.withAlertChoice(choice: AlertChoice, prayer: Prayer): Preferences = when (choice) {
    AlertChoice.OFF -> withAlertMode(AlertMode.OFF, prayer)
    AlertChoice.ALARM -> withAlertMode(AlertMode.ALARM, prayer)
    AlertChoice.NOTIFY -> withAlertMode(AlertMode.NOTIFY, prayer).let { if (it.azanSound) it.copy(quietPrayers = it.quietPrayers + prayer) else it }
    AlertChoice.AZAN -> withAlertMode(AlertMode.NOTIFY, prayer).let {
        // The azan was off for the whole app: turning it on must not switch it on for the other prayers.
        if (!it.azanSound) it.copy(azanSound = true, quietPrayers = Prayer.entries.toSet() - prayer)
        else it.copy(quietPrayers = it.quietPrayers - prayer)
    }
}

/** The bell on the Prayer screen: Off, then Azan, Notification, Alarm, then Off again. */
fun Preferences.nextAlertChoice(prayer: Prayer, azanAvailable: Boolean = true): AlertChoice {
    val order = listOf(AlertChoice.OFF) + AlertChoice.choices(prayer, azanAvailable).filter { it != AlertChoice.OFF }
    return order[(order.indexOf(alertChoice(prayer, azanAvailable)) + 1) % order.size]
}

/**
 * Undo on the bell note: this prayer's alert exactly as it was in [before] (its alarm, whether it
 * notifies, and the azan settings a choice can change). The bell note lasts a few seconds, so the
 * shared lists come back as they were too.
 */
fun Preferences.withAlertOf(before: Preferences, prayer: Prayer): Preferences {
    val p = copy(notificationsEnabled = before.notificationsEnabled, notifyPrayers = before.notifyPrayers,
        azanSound = before.azanSound, quietPrayers = before.quietPrayers)
    return when {
        prayer == Prayer.FAJR -> p.copy(wakeUp = before.wakeUp)
        prayer in PrayerAlarmTiming.prayers -> p.withAlarm(prayer, before.alarm(prayer))
        else -> p
    }
}

fun Preferences.hasAlarm(prayer: Prayer): Boolean = if (prayer == Prayer.FAJR) wakeUp != null else alarm(prayer) != null

/** A notification when the prayer begins. */
fun Preferences.notifies(prayer: Prayer): Boolean = notificationsEnabled && prayer in notifyPrayers

fun Preferences.alertMode(prayer: Prayer): AlertMode = when {
    hasAlarm(prayer) -> AlertMode.ALARM
    notifies(prayer) -> AlertMode.NOTIFY
    else -> AlertMode.OFF
}

private fun Preferences.withHasAlarm(on: Boolean, prayer: Prayer): Preferences = when {
    prayer == Prayer.FAJR -> copy(wakeUp = if (on) wakeUp ?: WakeUpTiming.AT_FAJR else null)
    prayer in PrayerAlarmTiming.prayers -> withAlarm(prayer, if (on) alarm(prayer) ?: PrayerAlarmTiming.AT_START else null)
    else -> this
}

/** Turn the notification when a prayer begins on or off, leaving its alarm alone. */
fun Preferences.withNotify(on: Boolean, prayer: Prayer): Preferences =
    if (on) {
        // Alerts were never turned on: the old list (all five) was only a default, so start from this one prayer.
        if (!notificationsEnabled) copy(notificationsEnabled = true, notifyPrayers = setOf(prayer))
        else copy(notifyPrayers = notifyPrayers + prayer)
    } else copy(notifyPrayers = notifyPrayers - prayer)

/**
 * Off clears both. Notify clears the alarm. Alarm keeps a notification the prayer
 * already had, so a 30 min tahajjud alarm still leaves the Subuh notification at
 * Subuh. An alarm at the very start takes its place anyway.
 */
fun Preferences.withAlertMode(mode: AlertMode, prayer: Prayer): Preferences = when (mode) {
    AlertMode.OFF -> withHasAlarm(false, prayer).withNotify(false, prayer)
    AlertMode.NOTIFY -> withHasAlarm(false, prayer).withNotify(true, prayer)
    AlertMode.ALARM -> if (prayer == Prayer.SUNRISE) withNotify(true, prayer) else withHasAlarm(true, prayer)
}

/** All five main prayers are on Notify (no Off, no Alarm). Sunrise does not count. */
fun Preferences.allFiveNotify(): Boolean = Prayer.obligatory.all { alertMode(it) == AlertMode.NOTIFY }

/**
 * "Notify me for all 5 prayers": every main prayer that is Off goes to Notify.
 * A prayer on Alarm stays on Alarm. Sunrise is not touched.
 */
fun Preferences.withNotifyAllFive(): Preferences =
    // Alerts were never turned on: an old saved list is only a leftover, so start clean (same as withNotify).
    copy(notificationsEnabled = true, notifyPrayers = (if (notificationsEnabled) notifyPrayers else emptySet()) + Prayer.obligatory)

/** What "Set for all prayers" can do: Off, Notification, Short azan (a notification that plays it) or Alarm. */
enum class AllLevel { OFF, NOTIFY, AZAN, ALARM }

/**
 * "Set for all prayers": one choice for the five main prayers at once. Sunrise and
 * Jumu'ah are not touched. Short azan is a notification, and the azan sound is one
 * setting for the whole app, so Notification turns it off and Short azan turns it on.
 * Fajr is left alone when [includeFajr] is false, so a Fajr alarm someone set up
 * carefully is never replaced by accident. [early] is the early reminder in minutes,
 * or null to leave it as it is. Same rule as the web applyToAllFive.
 */
fun Preferences.withAllFive(level: AllLevel, early: Int?, includeFajr: Boolean = true): Preferences {
    val mode = when (level) { AllLevel.OFF -> AlertMode.OFF; AllLevel.ALARM -> AlertMode.ALARM; else -> AlertMode.NOTIFY }
    var p = this
    for (x in Prayer.obligatory) if (x != Prayer.FAJR || includeFajr) p = p.withAlertMode(mode, x)
    if (level == AllLevel.NOTIFY) p = p.copy(azanSound = false)
    // A Fajr left alone keeps its own quiet choice.
    if (level == AllLevel.AZAN) p = p.copy(azanSound = true, quietPrayers = if (includeFajr) emptySet() else p.quietPrayers.intersect(setOf(Prayer.FAJR)))
    if (early == null) return p
    // Away from home the app uses its own minutes for each prayer, so they follow the same choice.
    // A Fajr that has an alarm keeps its own (Off), so the two never ring together.
    val away = if (early == 0) 0 else AwayReminder.CHOICES.minByOrNull { kotlin.math.abs(it - early) } ?: 0
    val minutes = p.awayMinutes.toMutableMap()
    for (x in Prayer.obligatory) {
        if (x == Prayer.FAJR && (!includeFajr || p.hasAlarm(Prayer.FAJR))) continue
        minutes[x.raw] = away
    }
    return p.copy(reminderMinutesBefore = early, awayMinutes = minutes)
}

/** The bell on the Prayer screen: Off, then Notify, then Alarm, then Off again. */
fun Preferences.nextAlertMode(prayer: Prayer): AlertMode {
    val modes = AlertMode.modes(prayer)
    return modes[(modes.indexOf(alertMode(prayer)) + 1) % modes.size]
}

/** Leave for Jumaat, the Friday row. */
val Preferences.fridayMode: AlertMode
    get() = when {
        jumuahReminderMinutes <= 0 -> AlertMode.OFF
        jumuahLeaveAlarm -> AlertMode.ALARM
        else -> AlertMode.NOTIFY
    }

/** Off, Notify or Alarm for the Friday reminder, 30 min before unless already set. */
fun Preferences.withFridayMode(mode: AlertMode): Preferences =
    if (mode == AlertMode.OFF) copy(jumuahReminderMinutes = 0, jumuahLeaveAlarm = false)
    else copy(
        jumuahReminderMinutes = if (jumuahReminderMinutes > 0) jumuahReminderMinutes else AlertMode.DEFAULT_FRIDAY_MINUTES,
        jumuahLeaveAlarm = mode == AlertMode.ALARM,
    )

/**
 * The one case the single screen could not show truthfully: "Reminder before
 * prayer" on while "Prayer time alerts" was off. Those prayers now show as Notify
 * and also get the notification at the time. Does nothing a second time.
 */
fun Preferences.unifyAlerts(): Preferences =
    if (!notificationsEnabled && reminderMinutesBefore > 0 && notifyPrayers.isNotEmpty()) copy(notificationsEnabled = true) else this
