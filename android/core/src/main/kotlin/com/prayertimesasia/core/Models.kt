package com.prayertimesasia.core

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import java.time.ZoneId
import java.util.UUID

@Serializable
data class Place(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val region: String? = null,
    val countryCode: String? = null,
    val countryName: String? = null,
    val timeZoneId: String,
    val coordinates: Coordinates,
    /** Regency / city level (e.g. "Kota Bandung"). Used to find the Kemenag timetable in Indonesia. */
    val district: String? = null,
) {
    val zone: ZoneId get() = runCatching { ZoneId.of(timeZoneId) }.getOrElse { ZoneId.systemDefault() }
    val profile: CountryProfile get() = AsiaRegions.profile(countryCode) ?: AsiaRegions.fallback
    val isInAsia: Boolean get() = AsiaRegions.profile(countryCode) != null

    val subtitle: String
        get() = listOfNotNull(region, countryName).filter { it != name }.joinToString(", ")

    /** Same spot for our purposes (prayer times differ by < 1 min within ~15 km). */
    fun isNear(other: Place): Boolean = Geo.distanceKm(coordinates, other.coordinates) < 2
}

@Serializable
data class TripStop(
    val id: String = UUID.randomUUID().toString(),
    val countryCode: String,
    val countryName: String,
    val placeName: String,
    /** Epoch milliseconds. */
    val arrived: Long,
)

/** When the Subuh wake-up alarm rings, relative to Subuh or Syuruk. In the order of the night. */
@Serializable
enum class WakeUpTiming(val part: Part, private val minutes: Int) {
    @SerialName("fajrMinus30") FAJR_MINUS_30(Part.BEFORE_FAJR, -30),
    @SerialName("atFajr") AT_FAJR(Part.FROM_FAJR, 0),
    @SerialName("fajrPlus5") FAJR_PLUS_5(Part.FROM_FAJR, 5),
    @SerialName("fajrPlus10") FAJR_PLUS_10(Part.FROM_FAJR, 10),
    @SerialName("fajrPlus15") FAJR_PLUS_15(Part.FROM_FAJR, 15),
    @SerialName("fajrPlus30") FAJR_PLUS_30(Part.FROM_FAJR, 30),
    @SerialName("sunriseMinus60") SUNRISE_MINUS_60(Part.BEFORE_SUNRISE, 60),
    @SerialName("sunriseMinus45") SUNRISE_MINUS_45(Part.BEFORE_SUNRISE, 45),
    @SerialName("sunriseMinus30") SUNRISE_MINUS_30(Part.BEFORE_SUNRISE, 30),
    @SerialName("sunriseMinus15") SUNRISE_MINUS_15(Part.BEFORE_SUNRISE, 15);

    /** The heading each choice sits under in the list. */
    enum class Part { BEFORE_FAJR, FROM_FAJR, BEFORE_SUNRISE }

    fun label(naming: NamingStyle): String {
        val fajr = Prayer.FAJR.name(naming)
        val sunrise = Prayer.SUNRISE.name(naming)
        return when {
            this == FAJR_MINUS_30 -> "30 min before $fajr for tahajjud"
            this == AT_FAJR -> "At $fajr"
            this == SUNRISE_MINUS_60 -> "1 hour before $sunrise"
            part == Part.BEFORE_SUNRISE -> "$minutes min before $sunrise"
            else -> "$minutes min after $fajr begins"
        }
    }

    fun date(day: PrayerDay): java.time.Instant =
        if (part == Part.BEFORE_SUNRISE) {
            // Where Subuh to Syuruk is short, never ring before Subuh has begun.
            maxOf(day.time(Prayer.FAJR), day.time(Prayer.SUNRISE).minusSeconds(minutes * 60L))
        } else {
            day.time(Prayer.FAJR).plusSeconds(minutes * 60L)
        }
}

/** The second, earlier alarm for sahur (or a longer night prayer), before Subuh. */
@Serializable
enum class SahurTiming(val minutes: Int) {
    @SerialName("fajrMinus60") FAJR_MINUS_60(60),
    @SerialName("fajrMinus90") FAJR_MINUS_90(90),
    @SerialName("fajrMinus120") FAJR_MINUS_120(120);

    fun label(naming: NamingStyle): String {
        val fajr = Prayer.FAJR.name(naming)
        return when (this) {
            FAJR_MINUS_60 -> "1 hour before $fajr"
            FAJR_MINUS_90 -> "1 hour 30 min before $fajr"
            FAJR_MINUS_120 -> "2 hours before $fajr"
        }
    }

    fun date(day: PrayerDay): java.time.Instant = day.time(Prayer.FAJR).minusSeconds(minutes * 60L)
}

/** A traveller's way of joining prayers (jamak). Early is takdim, later is takhir. */
@Serializable
enum class JoinChoice {
    @SerialName("none") NONE,
    @SerialName("early") EARLY,
    @SerialName("later") LATER,
}

/**
 * Alarms for the other four prayers (Subuh has [WakeUpTiming]): for heavy
 * sleepers, a nap before Asar, or someone who keeps putting a prayer off.
 */
@Serializable
enum class PrayerAlarmTiming(val raw: String, private val minutes: Int) {
    @SerialName("atStart") AT_START("atStart", 0),
    @SerialName("plus5") PLUS_5("plus5", 5),
    @SerialName("plus10") PLUS_10("plus10", 10),
    @SerialName("plus15") PLUS_15("plus15", 15),
    @SerialName("plus30") PLUS_30("plus30", 30),
    @SerialName("endMinus30") END_MINUS_30("endMinus30", 0);

    /** Short, as it sits in the row beside the prayer's name. */
    val label: String
        get() = when (this) {
            AT_START -> "On time"
            END_MINUS_30 -> "30 min before it ends"
            else -> "$minutes min after"
        }

    /** When it rings, given the prayer's start and its end (the next prayer). */
    fun date(start: java.time.Instant, end: java.time.Instant): java.time.Instant =
        // A short window (Maghrib far north): never before the prayer has begun.
        if (this == END_MINUS_30) maxOf(start, end.minusSeconds(30 * 60L)) else start.plusSeconds(minutes * 60L)

    companion object {
        val prayers: List<Prayer> = listOf(Prayer.DHUHR, Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)

        /** The choices for one prayer. Isyak is open until Subuh, so it has no "before it ends". */
        fun choices(prayer: Prayer): List<PrayerAlarmTiming> =
            if (prayer == Prayer.ISHA) entries.filter { it != END_MINUS_30 } else entries

        /** The prayer's end in this day: the next prayer (Isyak's own start; it has no "before it ends"). */
        fun end(prayer: Prayer, day: PrayerDay): java.time.Instant = when (prayer) {
            Prayer.DHUHR -> day.time(Prayer.ASR)
            Prayer.ASR -> day.time(Prayer.MAGHRIB)
            else -> day.time(Prayer.ISHA)
        }

        fun of(raw: String?): PrayerAlarmTiming? = entries.firstOrNull { it.raw == raw }
    }
}

/**
 * The sound every alarm plays. Classic is the phone's default alarm sound; the
 * others are our own tones in res/raw (tools/make_alarm_sounds.py); PHONE is a
 * ringtone picked from the phone ([Preferences.alarmRingtone]).
 */
@Serializable
enum class AlarmSound(val raw: String, val label: String) {
    @SerialName("classic") CLASSIC("classic", "Classic alarm"),
    @SerialName("chime") CHIME("chime", "Gentle chime"),
    @SerialName("bells") BELLS("bells", "Rising bells"),
    @SerialName("beeps") BEEPS("beeps", "Soft beeps"),
    @SerialName("phone") PHONE("phone", "From my phone");

    companion object {
        fun of(raw: String?): AlarmSound? = entries.firstOrNull { it.raw == raw }
    }
}

/** Which mornings the sahur alarm rings: the days people usually fast. */
@Serializable
enum class SahurDay(val raw: String, val label: String) {
    @SerialName("ramadan") RAMADAN("ramadan", "Ramadan"),
    @SerialName("monThu") MON_THU("monThu", "Mondays and Thursdays"),
    @SerialName("whiteDays") WHITE_DAYS("whiteDays", "White days (13, 14 and 15 of the Hijri month)"),
    @SerialName("everyDay") EVERY_DAY("everyDay", "Every day");

    companion object {
        val DEFAULT: Set<SahurDay> = setOf(RAMADAN, MON_THU)

        /** Does the sahur alarm ring before Subuh on this day? */
        fun rings(day: PrayerDay, days: Set<SahurDay>, zone: java.time.ZoneId, hijriAdjustment: Int): Boolean {
            if (EVERY_DAY in days) return true
            if (MON_THU in days) {
                val weekday = java.time.LocalDate.of(day.year, day.month, day.day).dayOfWeek
                if (weekday == java.time.DayOfWeek.MONDAY || weekday == java.time.DayOfWeek.THURSDAY) return true
            }
            if (RAMADAN in days || WHITE_DAYS in days) {
                val h = Hijri.date(day.time(Prayer.DHUHR), zone, hijriAdjustment)
                if (RAMADAN in days && h.month == 9) return true
                // Not on 13 Zulhijjah, a day of Tashreeq when fasting is not allowed.
                if (WHITE_DAYS in days && h.day in 13..15 && !(h.month == 12 && h.day == 13)) return true
            }
            return false
        }
    }
}

/** Light, dark, or follow the sky. */
@Serializable
enum class Appearance {
    @SerialName("system") SYSTEM, @SerialName("light") LIGHT, @SerialName("dark") DARK;

    val label: String
        get() = when (this) {
            SYSTEM -> "Automatic (follows the sky)"
            LIGHT -> "Light"
            DARK -> "Dark"
        }
}

/** How the Prayer screen shows the day. */
@Serializable
enum class TodayStyle {
    /** The Day Dial centred at the top, then the day and the list. The default. */
    @SerialName("centre") CENTRE,
    /** "Side Dial": the Day Dial beside the date, the list below. */
    @SerialName("list") LIST,
    /** The Day Dial fills the screen, every time inside it at its hour. */
    @SerialName("dial") DIAL,
    /** The sun's arc across the top, the current prayer small at the top left, then the list. */
    @SerialName("sunPath") SUN_PATH,
    /** Each prayer a full-width band of colour, like the classic Singapore timetable. */
    @SerialName("bands") BANDS,
    /** Big and Simple: the prayer now, the time left, and five big rows. For older eyes. */
    @SerialName("simple") SIMPLE,
    /** Calm Gold: flat navy or warm white, one gold accent, on every tab. */
    @SerialName("gold") GOLD;

    /**
     * The look this choice shows. Side Dial and Day Dial were retired with the new looks
     * (as on the web), so anyone still on them sees Centre Dial.
     */
    val look: TodayStyle get() = if (this == LIST || this == DIAL) CENTRE else this

    val label: String
        get() = when (this) {
            LIST -> "Side Dial"
            CENTRE -> "Centre Dial"
            DIAL -> "Day Dial"
            SUN_PATH -> "Sun Path"
            BANDS -> "Colour Bands"
            SIMPLE -> "Big and Simple"
            GOLD -> "Calm Gold"
        }

    companion object {
        /** The five looks people can choose, in the web app's order. */
        val looks: List<TodayStyle> = listOf(CENTRE, SUN_PATH, BANDS, SIMPLE, GOLD)
    }
}

/**
 * Everything the user chooses, persisted as one JSON blob. Null overrides mean
 * "automatic for the country I'm in" - the travel-mode behaviour. Every field
 * has a default, so adding a preference never throws away the ones already set.
 */
/** Days of fasting owed for one reason, added by hand. The reason is one of haid, pregnant, nursing, ill, travel, other. */
@Serializable
data class FastOwed(val id: String, val reason: String, val days: Int) {
    companion object { val REASONS = listOf("haid", "pregnant", "nursing", "ill", "travel", "other") }
}

/** Fasts still to make up: the missed ones in the Ramadan record, days added by hand, less those made up. Never below zero. */
data class FastsToMakeUp(val record: Int, val added: Int, val madeUp: Int) {
    val total: Int get() = maxOf(0, record + added - madeUp)
}

/**
 * Prayer alerts stay quiet while resting. Never for longer than 15 days (haid) or 40 (nifas), so forgetting to end
 * rest days cannot silence them for good. [todayKey] is "yyyy-MM-dd".
 */
fun Preferences.restQuietAt(todayKey: String): Boolean {
    val since = trackerPausedSince ?: return false
    if (!restQuiet) return false
    val start = runCatching { java.time.LocalDate.parse(since) }.getOrNull() ?: return false
    val today = runCatching { java.time.LocalDate.parse(todayKey) }.getOrNull() ?: return false
    return !today.isAfter(start.plusDays(if (restReason == "nifas") 40L else 15L))
}

fun Preferences.fastsToMakeUp(): FastsToMakeUp = FastsToMakeUp(
    record = fastLog.values.count { it.isMissed },
    added = fastOwed.sumOf { maxOf(0, it.days) },
    madeUp = fastMadeUp + fastLog.values.count { it == FastMark.QADHA },
)

@Serializable
data class Preferences(
    val hasOnboarded: Boolean = false,
    val useGPS: Boolean = true,
    val manualPlace: Place? = null,
    val savedPlaces: List<Place> = emptyList(),
    val home: Place? = null,
    /** The user said this is home (or picked it). Until then home is only a guess and Journey asks about it. */
    val homeConfirmed: Boolean = false,

    val methodOverrideId: String? = null,
    val asrOverride: AsrSchool? = null,
    val namingOverride: NamingStyle? = null,
    val use24Hour: Boolean = false,
    val hijriAdjustment: Int = 0,
    /** "Match my masjid": minutes by prayer name, only used where times are calculated on the phone (Nudge.kt). */
    val prayerNudge: Map<String, Int> = emptyMap(),

    // New installs are told when each prayer begins; alerts only go out once the phone allows them.
    val notificationsEnabled: Boolean = true,
    val notifyPrayers: Set<Prayer> = Prayer.obligatory.toSet(),
    /** Minutes before each chosen prayer for "Reminder before prayer"; 0 = off. Separate from the alert at the time itself. */
    val reminderMinutesBefore: Int = 0,
    /** Early reminder when the phone is away from the confirmed home (AwayReminder.kt). On by default, 1 hour, Fajr off. */
    val awayReminder: Boolean = true,
    /** "Follow me when I travel": the phone tells the app about a big move even when it is closed, so widgets, alarms and the city follow. Needs "Allow all the time" location. Off by default. */
    val followTravel: Boolean = false,
    val awayMinutes: Map<String, Int> = AwayReminder.DEFAULT_MINUTES,
    /** "Before time ends": minutes before each prayer's time ends for one quiet reminder; 0 = off (EndReminder.kt). */
    val endMinutes: Map<String, Int> = EndReminder.DEFAULT_MINUTES,
    /** Prayer time alerts play the azan (a Subuh azan at Subuh) when the app has the recordings. */
    val azanSound: Boolean = true,
    /** Prayers whose notification stays quiet (a Notification, not the Azan) while the azan is on for the others. Empty = the azan plays for every notified prayer. */
    val quietPrayers: Set<Prayer> = emptySet(),
    /** Full azan instead of the short call (opening takbir only). Fajr always uses the short call. */
    val azanFull: Boolean = false,
    /** Which azan voice plays (app Azan.kt). Defaults to Al-Aqsa. */
    val azanVoice: String = "aqsa",
    /** Set once the one-time move from Asim to Al-Aqsa (30 Nov 2026) has been done. */
    val azanAqsaDefault: Boolean = true,

    val musafirThresholdKm: Double = 81.0,
    /** Pinned JAKIM zone; null = nearest to where you are. */
    val jakimZoneOverride: String? = null,

    // Travel-mode memory
    val lastCountryCode: String? = null,
    /** Epoch milliseconds. */
    val arrivedAt: Long? = null,
    /** Where the current stay began, so a trip of the travel distance from here (Makkah to Taif) starts a new stay count. Home never changes. */
    val stayFrom: Coordinates? = null,
    val arrivalBannerDismissed: Boolean = true,
    /** The big "Musafir" line was closed for this trip; the luggage button stays with the other buttons. Reset on each new arrival. */
    val musafirChipDismissed: Boolean = false,
    /** "I will stay longer than the travel days here": ends the concession for this trip. Reset on each new arrival. */
    val stayLonger: Boolean = false,
    /** Was a traveller last time we checked, so coming home can say Welcome home once. */
    val wasTraveller: Boolean = false,
    /** How a traveller joins Zohor with Asar and Maghrib with Isyak. Fewer alerts when early or later is chosen. */
    val joinChoice: JoinChoice = JoinChoice.NONE,
    /** Long summer days notes closed, one per place and summer ([LongDays.key]). Stays on this phone. */
    val longDaysClosed: List<String> = emptyList(),
    /** "Your times follow another country" notes closed, one per method and country ("jakim>SG"). Stays on this phone. */
    val sourceAwayClosed: List<String> = emptyList(),
    val trip: List<TripStop> = emptyList(),
    /** Journeys to the Kaaba, newest first (Kaaba.kt). Stays on this phone. */
    val kaabaJourneys: List<Kaaba.Journey> = emptyList(),

    // Prayer tracker (opt-in)
    val trackerEnabled: Boolean = true,
    /** "Not for me? Hide rest days": hides every haid and nifas rest day control. Never asked, off by default. */
    val restDaysHidden: Boolean = false,
    /** Fasts owed from before the app, added by hand (for example three years of nursing). Only on this phone. */
    val fastOwed: List<FastOwed> = emptyList(),
    /** Fasts made up with "I made up a fast today". Made up days marked in the Ramadan record count too. */
    val fastMadeUp: Int = 0,
    /** While resting, prayer alerts and nudges pause (alarms the person set still ring). On by default. */
    val restQuiet: Boolean = true,
    /** Why the person is resting: "haid" or "nifas". Only decides how long alerts may stay quiet if rest days are forgotten. */
    val restReason: String = "haid",
    /** The day rest days ended, so a "Welcome back" card shows once on the Prayer screen. Cleared when dismissed. */
    val restEndedAt: String? = null,
    /** "yyyy-MM-dd" (local date) → prayers marked as prayed. */
    val prayedLog: Map<String, Set<Prayer>> = emptyMap(),
    /** Days excused (haid, illness, ...): they keep the streak alive. */
    val excusedDays: Set<String> = emptySet(),
    /** "yyyy-MM-dd" the tracker was paused (haid, nifas, illness); every day from then until the pause ends counts as excused. */
    val trackerPausedSince: String? = null,
    /** Prayers on a day that were made up (qada), a subset of [prayedLog]. They count like any tick and are drawn dashed. */
    val madeUpLog: Map<String, Set<Prayer>> = emptyMap(),
    /** Rug threads from days older than the kept history, so the collection never shrinks. See [Rugs]. */
    val rugArchived: Int = 0,
    /** Sunnah rawatib ticked, by day ("fajr-before", see [Sunnah]). Kept apart from [prayedLog] so the streak and the Ramadan count only ever see the five. */
    val sunnahLog: Map<String, Set<String>> = emptyMap(),
    /** Threads from sunnah days older than the kept history (half a thread each). */
    val sunnahArchived: Double = 0.0,
    /** The quiet sunnah line under each prayer when Show more is open. */
    val showSunnah: Boolean = true,
    /** The small next-prayer line at the top of the other tabs (Qibla, Falak, Masjid, Settings). */
    val showNowPill: Boolean = true,
    /** The one-time tip under that line ("Tap to go back to Prayer. Touch and hold to hide.") was shown. */
    val nowLineTipSeen: Boolean = false,
    /** The one-time tip on the Prayer screen ("Prayed Zohor? Tap it to tick it off.") was closed, or a prayer was ticked. Stays on this phone. */
    val tickTipSeen: Boolean = false,
    /** Ramadan rug picked to work toward, by Hijri year ("1448" to "ramadan/rawdah-green"). */
    val ramadanPicks: Map<String, String> = emptyMap(),
    /** Ramadan rugs earned, by Hijri year. Kept on this phone like the rest of the tracker. */
    val ramadanEarned: Map<String, String> = emptyMap(),
    /** Fair calendar: the day the count starts ("yyyy-MM-dd"), set when the tracker is first used. See [Rugs]. */
    val trackerStart: String? = null,
    /** The latest day the clock has shown the tracker, so a clock set back cannot reopen closed days. */
    val trackerLastSeen: String? = null,
    /** From this day on a day weaves at most 5 threads in all. Earlier days keep what they wove. */
    val fairFrom: String? = null,
    /** Earlier prayers made up on a day with "Made up today", by day. */
    val madeUpToday: Map<String, Int> = emptyMap(),
    /** Rugs the person picked to weave, in order, by id. Empty until the first pick. */
    val rugChosen: List<String> = emptyList(),

    /** Subuh wake-up alarm; null = off. */
    val wakeUp: WakeUpTiming? = null,
    /** The earlier sahur alarm; null = off. Rings only on [sahurDays]. */
    val sahurAlarm: SahurTiming? = null,
    val sahurDays: Set<SahurDay> = SahurDay.DEFAULT,
    /** Alarms for the other prayers; null = off. */
    val dhuhrAlarm: PrayerAlarmTiming? = null,
    val asrAlarm: PrayerAlarmTiming? = null,
    val maghribAlarm: PrayerAlarmTiming? = null,
    val ishaAlarm: PrayerAlarmTiming? = null,
    /** The sound every alarm plays. */
    val alarmSound: AlarmSound = AlarmSound.CLASSIC,
    /** The ringtone picked from this phone for [AlarmSound.PHONE]; never moved to another phone. */
    val alarmRingtone: String? = null,
    /** Whose Ramadan/Eid dates you follow; null = the authority of your home country. */
    val communityAuthority: String? = null,

    val appearance: Appearance = Appearance.SYSTEM,
    val todayStyle: TodayStyle = TodayStyle.CENTRE,
    /** The small community card under Show more (docs/community-cards.md). */
    val showOffers: Boolean = true,
    /** Travel concessions (jamak, qasar) and the Journey screen. Off until the user turns it on. */
    val musafirEnabled: Boolean = false,
    /** Under each prayer, the word used where you are, when it differs from yours. */
    val showLocalNames: Boolean = true,
    /** The "Turn on prayer alerts" bar on the Prayer screen was closed. */
    val alertsPromptDismissed: Boolean = false,
    /** Show the blessed times (Dhuha, the middle and last third of the night). */
    val showMore: Boolean = false,
    /** The Falak shadow stick, centimetres. */
    val stickHeight: Double = 100.0,
    /** The masjid whose iqamah times show on the Prayer screen, from its screen's QR code. */
    val myMasjid: MasjidLink? = null,
    /** Anonymous usage counts (city and country, never coordinates). See the app's UsageCounter. */
    val shareUsage: Boolean = true,

    // Ramadan and Syawal
    /** For testers: pretend today is a day in Ramadan or Syawal. Never moved to another phone. */
    val seasonPreview: SeasonPreview = SeasonPreview.OFF,
    /** "Imsak in 10 minutes" in Ramadan. */
    val imsakAlert: Boolean = true,
    /** "Time to berbuka" at Maghrib in Ramadan. */
    val berbukaAlert: Boolean = true,
    /** The last ten nights: a gentle alert at the last third of the night. */
    val qiyamAlert: Boolean = false,
    /** A juz a day to finish the Quran in the month. */
    val khatamPlan: Boolean = false,
    /** "yyyy-MM-dd" → how that day's fast went. */
    val fastLog: Map<String, FastMark> = emptyMap(),
    /** Days Tarawih was prayed. */
    val tarawihLog: Set<String> = emptySet(),
    /** How many rakaat of Tarawih the user prays (8 or 20), for the counter; null until they choose. */
    val tarawihRakaat: Int? = null,
    /** Days the day's juz was read. */
    val quranLog: Set<String> = emptySet(),
    /** Hijri years zakat fitrah was paid. */
    val zakatPaid: Set<Int> = emptySet(),
    /** Tracker users: one nudge before a prayer's time runs out, if it isn't ticked. */
    val windowNudge: Boolean = true,
    /** Alerts only buzz between these minutes past midnight; Subuh keeps its sound. */
    val quietHours: Boolean = false,
    val quietFrom: Int = 23 * 60,
    val quietTo: Int = 6 * 60,
    /** Every alert buzzes only, never a sound. */
    val buzzOnly: Boolean = false,
    /** Bigger text everywhere, for older eyes. */
    val largeText: Boolean = false,
    /** The moving opening screen. Off goes straight to the app; it still shows the first time. */
    val showOpening: Boolean = true,
    /** Small quiet touches (a line when the qibla is found, a warm word when the Fajr alert is set). Off means none. */
    val littleSurprises: Boolean = true,
    /** Masjidil Haram and Masjid Nabawi only: the jamaah card, and its two alerts. All on by default. */
    val haramCard: Boolean = true,
    val haramFirstCallAlert: Boolean = true,
    val haramSoonAlert: Boolean = true,
    /**
     * The quick guide (swipe cards) was seen or skipped; Settings > Help opens it again.
     * Null until set; anything not true shows it once. A new key (the old one was "guideSeen"),
     * so testers set up before the guide came see it once too.
     */
    val guideShown: Boolean? = null,
    /** The "Take the quick tour" tip on the Prayer screen: counted on up to 3 separate days, then never again. Days are yyyy-MM-dd. */
    val tourTipDays: Int = 0,
    val tourTipDay: String = "",
    val tourTipClosedDay: String = "",
    /** Fridays: a reminder this many minutes before Jumaat (0 = off). */
    val jumuahReminderMinutes: Int = 0,
    /** Singapore only: leave for the first Jumaat (at Zohor) or the second one some masjids hold from 2 PM. */
    val jumuahSession: JumuahSession = JumuahSession.FIRST,
    /** The leave reminder rings like the prayer alarms (through silent and Do Not Disturb) instead of a notification. */
    val jumuahLeaveAlarm: Boolean = false,
    /** Short hadith and ayat on some screens (HadithContent.kt). */
    val showHadith: Boolean = true,
    /** One hadith line under each prayer alert. */
    val hadithInAlerts: Boolean = true,
    /** Fun lines under prayer alerts (English only): Surprise me, Plain classic or one favourite theme (FunLines.kt). */
    val funReminders: FunMode = FunMode.SURPRISE,
    /** How should we remind you (30 Dec 2026). Mix on: one of the ticked picks each day. Off: just the first pick. Picks are voices and styles (FunLines.kt). */
    val reminderMixOn: Boolean = true,
    val reminderPicks: List<String> = FunLines.styles,
    /** Pet names go first in voice lines (never styles). Up to 3, saved with the other settings (never sent to us). */
    val petNamesOn: Boolean = false,
    val petNames: List<String> = emptyList(),
    /** Hadith closed with their X, by key. Turning Show hadith back on brings them all back. */
    val hiddenHadith: List<String> = emptyList(),
    /** Separate days the app was opened, for the one gentle review line and Google's star box. */
    val openDayCount: Int = 0,
    /** "yyyy-M-d" of the last counted open. */
    val lastOpenDay: String = "",
    /** The one gentle review line was closed or used; it never comes back. */
    val noteCardDone: Boolean = false,
    /** When a public review link was last tapped (epoch ms), 0 = never. */
    val reviewTappedAt: Long = 0,
    /** The review words written once in Rate and review, kept to paste in each place. */
    val reviewDraft: String = "",
    /** When Google's own star box was last asked for (epoch ms), 0 = never. */
    val starBoxAskedAt: Long = 0,
) {
    fun encode(): String = CoreJson.encodeToString(serializer(), this)

    /** The alarm for one of the other four prayers. */
    fun alarm(prayer: Prayer): PrayerAlarmTiming? = when (prayer) {
        Prayer.DHUHR -> dhuhrAlarm
        Prayer.ASR -> asrAlarm
        Prayer.MAGHRIB -> maghribAlarm
        Prayer.ISHA -> ishaAlarm
        else -> null
    }

    fun withAlarm(prayer: Prayer, timing: PrayerAlarmTiming?): Preferences = when (prayer) {
        Prayer.DHUHR -> copy(dhuhrAlarm = timing)
        Prayer.ASR -> copy(asrAlarm = timing)
        Prayer.MAGHRIB -> copy(maghribAlarm = timing)
        Prayer.ISHA -> copy(ishaAlarm = timing.takeIf { it != PrayerAlarmTiming.END_MINUS_30 })
        else -> this
    }

    /** Is any alarm on: Subuh, sahur or one of the other prayers? */
    val anyAlarm: Boolean
        get() = wakeUp != null || sahurAlarm != null || PrayerAlarmTiming.prayers.any { alarm(it) != null } ||
            (jumuahLeaveAlarm && jumuahReminderMinutes > 0)

    val reminderMix: ReminderMix get() = ReminderMix(reminderMixOn, reminderPicks, petNamesOn, petNames)

    /** An alarm at the very start of this prayer rings instead of its alert. */
    fun alarmAtStart(prayer: Prayer): Boolean =
        if (prayer == Prayer.FAJR) wakeUp == WakeUpTiming.AT_FAJR else alarm(prayer) == PrayerAlarmTiming.AT_START

    companion object {
        fun decode(text: String?): Preferences =
            (text?.let { runCatching { CoreJson.decodeFromString(serializer(), it).keepOldAlertChoice(it).moveAsimToAqsa(it).carryOldReminderChoice(it) }.getOrNull() } ?: Preferences()).sane().unifyAlerts()

        /** Saved settings without the alerts choice come from before it defaulted to on: keep them Off. */
        private fun Preferences.keepOldAlertChoice(text: String): Preferences =
            if (runCatching { (CoreJson.parseToJsonElement(text) as kotlinx.serialization.json.JsonObject).containsKey("notificationsEnabled") }.getOrDefault(true)) this
            else copy(notificationsEnabled = false)

        /** Settings saved before the mix page carry over from the single older choice. */
        private fun Preferences.carryOldReminderChoice(text: String): Preferences {
            val has = runCatching { (CoreJson.parseToJsonElement(text) as kotlinx.serialization.json.JsonObject).let { it.containsKey("reminderPicks") || it.containsKey("reminderMixOn") } }.getOrDefault(true)
            if (has) return this
            val m = FunLines.mixFrom(funReminders)
            return copy(reminderMixOn = m.mixOn, reminderPicks = m.picks, funReminders = FunMode.SURPRISE)
        }

        /** One time: saved settings from before the move that are still on Asim go to Al-Aqsa. A pick made later sticks. */
        private fun Preferences.moveAsimToAqsa(text: String): Preferences =
            if (azanVoice == "asim" && runCatching { !(CoreJson.parseToJsonElement(text) as kotlinx.serialization.json.JsonObject).containsKey("azanAqsaDefault") }.getOrDefault(false)) copy(azanVoice = "aqsa")
            else this

        /** Times of day must be real ones and the Jumaat reminder one of the choices. */
        private fun Preferences.sane(): Preferences = copy(
            reminderPicks = FunLines.cleanPicks(reminderPicks, reminderMixOn),
            petNames = FunLines.cleanPets(petNames),
            todayStyle = todayStyle.look,
            quietFrom = quietFrom.takeIf { it in 0 until 1440 } ?: 23 * 60,
            quietTo = quietTo.takeIf { it in 0 until 1440 } ?: 6 * 60,
            jumuahReminderMinutes = JumuahLeave.snap(jumuahReminderMinutes),
            // Isyak is open until Subuh: it has no "before it ends" alarm.
            ishaAlarm = ishaAlarm.takeIf { it != PrayerAlarmTiming.END_MINUS_30 },
            tarawihRakaat = tarawihRakaat?.takeIf { it in Tarawih.CHOICES },
            awayMinutes = AwayReminder.clean(awayMinutes),
            endMinutes = EndReminder.clean(endMinutes),
        )
    }
}
