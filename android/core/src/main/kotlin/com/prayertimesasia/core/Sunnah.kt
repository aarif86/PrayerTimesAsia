package com.prayertimesasia.core

/**
 * The ten stressed sunnah rawatib (Shafi'i), a line-by-line mirror of web/src/core/sunnah.ts.
 * Fajr 2 before, Dhuhr 2 before and 2 after, Maghrib 2 after, Isha 2 after. No Witir, no 4 before Asr, no extras.
 * Optional, and a missed one is never shown, counted or held against anyone.
 *
 * Sources checked on sunnah.com: Sahih al-Bukhari 1180 and 1181 (Ibn Umar, ten rakat), Sahih Muslim 725a (Aisha, dawn).
 */
object Sunnah {
    enum class Id(val key: String, val prayer: Prayer, val before: Boolean) {
        FAJR_BEFORE("fajr-before", Prayer.FAJR, true),
        DHUHR_BEFORE("dhuhr-before", Prayer.DHUHR, true),
        DHUHR_AFTER("dhuhr-after", Prayer.DHUHR, false),
        MAGHRIB_AFTER("maghrib-after", Prayer.MAGHRIB, false),
        ISHA_AFTER("isha-after", Prayer.ISHA, false);

        val rakaat: Int get() = 2
    }

    val ALL: List<Id> = Id.entries

    fun forPrayer(p: Prayer): List<Id> = ALL.filter { it.prayer == p }

    /** Half a thread on the prayer rug, doubled in Ramadan. A missed one weaves nothing. */
    const val THREAD = 0.5

    fun dayThreads(done: Int, ramadan: Boolean): Double = done.coerceIn(0, ALL.size) * THREAD * (if (ramadan) 2 else 1)

    class Hadith(val arabic: String, val quote: Map<RamadanContent.Lang, String>, val plain: Map<RamadanContent.Lang, String>,
                 val source: Map<RamadanContent.Lang, String>, val ref: String)

    private val L = RamadanContent.Lang.entries

    /** Fajr leans on Aisha, the other four on Ibn Umar's ten rakat. Malay and Indonesian lines need a native read. */
    val FAJR = Hadith(
        arabic = "رَكْعَتَا الْفَجْرِ خَيْرٌ مِنَ الدُّنْيَا وَمَا فِيهَا",
        quote = mapOf(
            RamadanContent.Lang.EN to "The two rak’ahs at dawn are better than this world and what it contains.",
            RamadanContent.Lang.MS to "Dua rakaat sebelum Subuh lebih baik daripada dunia dan segala isinya.",
            RamadanContent.Lang.ID to "Dua rakaat fajar lebih baik daripada dunia dan seisinya."),
        plain = emptyMap(),
        source = mapOf(
            RamadanContent.Lang.EN to "The Prophet ﷺ, narrated by Aisha in Sahih Muslim",
            RamadanContent.Lang.MS to "Sabda Nabi ﷺ, riwayat Aisyah dalam Sahih Muslim",
            RamadanContent.Lang.ID to "Sabda Nabi ﷺ, riwayat Aisyah dalam Sahih Muslim"),
        ref = "Sahih Muslim 725a")

    val TEN = Hadith(
        arabic = "حَفِظْتُ مِنَ النَّبِيِّ صلى الله عليه وسلم عَشْرَ رَكَعَاتٍ",
        quote = mapOf(
            RamadanContent.Lang.EN to "I remember ten Rakat of Nawafil from the Prophet",
            RamadanContent.Lang.MS to "Saya menghafal sepuluh rakaat solat sunat daripada Nabi",
            RamadanContent.Lang.ID to "Saya menghafal sepuluh rakaat shalat sunnah dari Nabi"),
        plain = mapOf(
            RamadanContent.Lang.EN to "Two before Dhuhr, two after it, two after Maghrib, two after Isha and two before Fajr.",
            RamadanContent.Lang.MS to "Dua sebelum Zohor, dua selepasnya, dua selepas Maghrib, dua selepas Isyak dan dua sebelum Subuh.",
            RamadanContent.Lang.ID to "Dua sebelum Zuhur, dua sesudahnya, dua sesudah Maghrib, dua sesudah Isya dan dua sebelum Subuh."),
        source = mapOf(
            RamadanContent.Lang.EN to "Ibn Umar, in Sahih al-Bukhari",
            RamadanContent.Lang.MS to "Ibn Umar, dalam Sahih al-Bukhari",
            RamadanContent.Lang.ID to "Ibn Umar, dalam Sahih al-Bukhari"),
        ref = "Sahih al-Bukhari 1180 and 1181")

    fun hadithFor(p: Prayer): Hadith = if (p == Prayer.FAJR) FAJR else TEN
}
