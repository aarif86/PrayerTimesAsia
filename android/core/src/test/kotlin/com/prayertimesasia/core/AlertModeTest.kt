package com.prayertimesasia.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Alerts and alarms: one Off, Notify or Alarm per prayer. Same cases as web tests/alertMode.test.ts. */
class AlertModeTest {
    /** Someone who has not turned alerts on (before the new-install default). */
    private val OLD = Preferences(notificationsEnabled = false)

    @Test fun bellUndoPutsThePrayerBackExactly() {
        // Azan off for the app, Asar on Notification: a tap to Azan, then Undo.
        val start = Preferences(azanSound = false, wakeUp = WakeUpTiming.FAJR_MINUS_30)
        val tapped = start.withAlertChoice(AlertChoice.AZAN, Prayer.ASR)
        assertEquals(start, tapped.withAlertOf(start, Prayer.ASR))
        // An alarm and its timing come back, and Subuh's tahajjud alarm too.
        val alarm = start.withAlarm(Prayer.ASR, PrayerAlarmTiming.PLUS_15)
        assertEquals(alarm, alarm.withAlertChoice(AlertChoice.OFF, Prayer.ASR).withAlertOf(alarm, Prayer.ASR))
        assertEquals(start, start.withAlertChoice(AlertChoice.OFF, Prayer.FAJR).withAlertOf(start, Prayer.FAJR))
    }

    @Test fun newInstallIsNotifyForFivePrayersAndOffForSunrise() {
        val p = Preferences()
        Prayer.obligatory.forEach { assertEquals(AlertMode.NOTIFY, p.alertMode(it)) }
        assertEquals(AlertMode.OFF, p.alertMode(Prayer.SUNRISE))
        assertTrue(p.allFiveNotify())
    }

    @Test fun allFiveButtonDropsAnOldLeftoverList() {
        val p = OLD.copy(notifyPrayers = setOf(Prayer.SUNRISE, Prayer.ASR)).withNotifyAllFive()
        assertEquals(AlertMode.OFF, p.alertMode(Prayer.SUNRISE))
        assertTrue(p.allFiveNotify())
    }

    @Test fun savedChoicesAreKept() {
        assertFalse(Preferences.decode("{\"notificationsEnabled\":false}").notificationsEnabled)
        assertFalse(Preferences.decode("{}").notificationsEnabled)
        assertTrue(Preferences.decode("{\"notificationsEnabled\":true}").notificationsEnabled)
        assertTrue(Preferences.decode(null).notificationsEnabled)
    }

    @Test fun allFiveButtonLeavesAlarmAndSunriseAlone() {
        val p = OLD.withAlertMode(AlertMode.ALARM, Prayer.FAJR).withNotifyAllFive()
        assertEquals(AlertMode.ALARM, p.alertMode(Prayer.FAJR))
        assertEquals(WakeUpTiming.AT_FAJR, p.wakeUp)
        listOf(Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA).forEach { assertEquals(AlertMode.NOTIFY, p.alertMode(it)) }
        assertEquals(AlertMode.OFF, p.alertMode(Prayer.SUNRISE))
        assertFalse(p.allFiveNotify())
        assertTrue(OLD.withNotifyAllFive().allFiveNotify())
    }

    @Test fun startsOffAndNotifyTurnsOnOnlyThatPrayer() {
        var p = OLD
        Prayer.entries.forEach { assertEquals(AlertMode.OFF, p.alertMode(it)) }
        p = p.withAlertMode(AlertMode.NOTIFY, Prayer.DHUHR)
        assertTrue(p.notificationsEnabled)
        assertEquals(setOf(Prayer.DHUHR), p.notifyPrayers)
        assertEquals(AlertMode.OFF, p.alertMode(Prayer.ASR))
    }

    @Test fun alarmKeepsNotificationAndOffClearsBoth() {
        var p = OLD.withAlertMode(AlertMode.NOTIFY, Prayer.FAJR).withAlertMode(AlertMode.ALARM, Prayer.FAJR)
        assertEquals(WakeUpTiming.AT_FAJR, p.wakeUp)
        assertEquals(AlertMode.ALARM, p.alertMode(Prayer.FAJR))
        assertTrue(p.notifies(Prayer.FAJR))
        p = p.withAlertMode(AlertMode.NOTIFY, Prayer.FAJR)
        assertEquals(null, p.wakeUp)
        p = p.withAlertMode(AlertMode.OFF, Prayer.FAJR)
        assertFalse(p.notifies(Prayer.FAJR))
    }

    @Test fun bellCycleAndSunrise() {
        var p = OLD
        val seen = mutableListOf<AlertMode>()
        repeat(4) { val m = p.nextAlertMode(Prayer.MAGHRIB); p = p.withAlertMode(m, Prayer.MAGHRIB); seen += m }
        assertEquals(listOf(AlertMode.NOTIFY, AlertMode.ALARM, AlertMode.OFF, AlertMode.NOTIFY), seen)
        var q = OLD
        q = q.withAlertMode(q.nextAlertMode(Prayer.SUNRISE), Prayer.SUNRISE)
        assertEquals(AlertMode.NOTIFY, q.alertMode(Prayer.SUNRISE))
        assertEquals(AlertMode.OFF, q.nextAlertMode(Prayer.SUNRISE))
    }

    @Test fun friday() {
        var p = OLD
        assertEquals(AlertMode.OFF, p.fridayMode)
        p = p.withFridayMode(AlertMode.ALARM)
        assertEquals(30, p.jumuahReminderMinutes)
        assertTrue(p.jumuahLeaveAlarm)
        p = p.copy(jumuahReminderMinutes = 180).withFridayMode(AlertMode.NOTIFY)
        assertEquals(180, p.jumuahReminderMinutes)
        assertEquals(AlertMode.NOTIFY, p.fridayMode)
        assertEquals(0, p.withFridayMode(AlertMode.OFF).jumuahReminderMinutes)
    }

    @Test fun reminderOnlyPeopleSeeNotify() {
        val old = Preferences.decode("""{"notificationsEnabled":false,"reminderMinutesBefore":10,"notifyPrayers":["asr"]}""")
        assertEquals(AlertMode.NOTIFY, old.alertMode(Prayer.ASR))
        assertEquals(AlertMode.OFF, old.alertMode(Prayer.DHUHR))
        assertFalse(Preferences.decode("""{"notificationsEnabled":false}""").notificationsEnabled)
    }

    @Test fun setForAllEarlyReminderAlsoSetsAwayMinutes() {
        val p = OLD.copy(awayMinutes = mapOf("fajr" to 0, "dhuhr" to 60, "asr" to 60, "maghrib" to 60, "isha" to 60))
        assertEquals(30, p.withAllFive(AllLevel.NOTIFY, 30).awayMinutes["dhuhr"])
        assertEquals(15, p.withAllFive(AllLevel.NOTIFY, 20).awayMinutes["asr"])
        assertEquals(0, p.withAllFive(AllLevel.NOTIFY, 0).awayMinutes["maghrib"])
        val alarm = p.copy(wakeUp = WakeUpTiming.AT_FAJR).withAllFive(AllLevel.ALARM, 30)
        assertEquals(0, alarm.awayMinutes["fajr"])
    }

    // Set for all prayers. Same cases as the web tests.
    @Test fun setForAllNotificationTurnsAzanOffAndShortAzanTurnsItOn() {
        val n = OLD.copy(azanSound = true).withAllFive(AllLevel.NOTIFY, null)
        Prayer.obligatory.forEach { assertEquals(AlertMode.NOTIFY, n.alertMode(it)) }
        assertFalse(n.azanSound)
        assertEquals(AlertMode.OFF, n.alertMode(Prayer.SUNRISE))
        val a = OLD.withAllFive(AllLevel.AZAN, null)
        Prayer.obligatory.forEach { assertEquals(AlertMode.NOTIFY, a.alertMode(it)) }
        assertTrue(a.azanSound)
    }

    @Test fun setForAllAlarmAndOff() {
        val alarm = OLD.withAllFive(AllLevel.ALARM, null)
        Prayer.obligatory.forEach { assertEquals(AlertMode.ALARM, alarm.alertMode(it)) }
        val off = alarm.withAllFive(AllLevel.OFF, null)
        Prayer.obligatory.forEach { assertEquals(AlertMode.OFF, off.alertMode(it)) }
        assertEquals(null, off.wakeUp)
    }

    @Test fun setForAllLeavesFajrAloneWhenNotIncluded() {
        val p = OLD.copy(wakeUp = WakeUpTiming.FAJR_MINUS_30).withAllFive(AllLevel.NOTIFY, null, includeFajr = false)
        assertEquals(WakeUpTiming.FAJR_MINUS_30, p.wakeUp)
        assertEquals(AlertMode.NOTIFY, p.alertMode(Prayer.DHUHR))
    }

    @Test fun setForAllEarlyReminderOnlyWhenAsked() {
        val p = OLD.copy(reminderMinutesBefore = 20)
        assertEquals(20, p.withAllFive(AllLevel.NOTIFY, null).reminderMinutesBefore)
        assertEquals(30, p.withAllFive(AllLevel.NOTIFY, 30).reminderMinutesBefore)
        assertEquals(0, p.withAllFive(AllLevel.NOTIFY, 0).reminderMinutesBefore)
    }

    @Test fun azanNotificationAlarmPerPrayer() {
        var p = Preferences()
        for (x in Prayer.obligatory) assertEquals(AlertChoice.AZAN, p.alertChoice(x))
        assertEquals(AlertChoice.OFF, p.alertChoice(Prayer.SUNRISE))
        // Quiet Subuh only: the others keep the azan.
        p = p.withAlertChoice(AlertChoice.NOTIFY, Prayer.FAJR)
        assertEquals(AlertChoice.NOTIFY, p.alertChoice(Prayer.FAJR))
        assertEquals(AlertChoice.AZAN, p.alertChoice(Prayer.DHUHR))
        assertEquals(AlertMode.NOTIFY, p.alertMode(Prayer.FAJR))
        assertFalse(p.azanPlays(Prayer.FAJR))
        p = p.withAlertChoice(AlertChoice.AZAN, Prayer.FAJR)
        assertEquals(AlertChoice.AZAN, p.alertChoice(Prayer.FAJR))
        // Azan off for the app: choosing Azan for one prayer must not switch it on for the rest.
        val q = Preferences(azanSound = false).withAlertChoice(AlertChoice.AZAN, Prayer.ASR)
        assertEquals(AlertChoice.AZAN, q.alertChoice(Prayer.ASR))
        assertEquals(AlertChoice.NOTIFY, q.alertChoice(Prayer.DHUHR))
        // Syuruk never plays the azan, and alarm and off still work.
        assertEquals(listOf(AlertChoice.NOTIFY, AlertChoice.OFF), AlertChoice.choices(Prayer.SUNRISE))
        assertEquals(AlertChoice.ALARM, q.withAlertChoice(AlertChoice.ALARM, Prayer.ISHA).alertChoice(Prayer.ISHA))
        assertEquals(AlertChoice.OFF, q.withAlertChoice(AlertChoice.OFF, Prayer.ISHA).alertChoice(Prayer.ISHA))
        // Bell: Off, Azan, Notification, Alarm, Off.
        var b = Preferences().withAlertChoice(AlertChoice.OFF, Prayer.ASR)
        val seen = mutableListOf<AlertChoice>()
        repeat(4) { val n = b.nextAlertChoice(Prayer.ASR); seen += n; b = b.withAlertChoice(n, Prayer.ASR) }
        assertEquals(listOf(AlertChoice.AZAN, AlertChoice.NOTIFY, AlertChoice.ALARM, AlertChoice.OFF), seen)
        // Set for all, Short azan clears the quiet prayers except a Fajr left alone.
        val quiet = Preferences(quietPrayers = setOf(Prayer.FAJR, Prayer.ASR))
        assertEquals(setOf(Prayer.FAJR), quiet.withAllFive(AllLevel.AZAN, null, includeFajr = false).quietPrayers)
        assertEquals(emptySet<Prayer>(), quiet.withAllFive(AllLevel.AZAN, null, includeFajr = true).quietPrayers)
    }
}
