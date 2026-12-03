package com.prayertimesasia.core

/**
 * The rule for nights when the sun barely gets below the twilight angle.
 * FALLBACK (the original rule) only steps in when the angle is never reached:
 * one seventh of the night. ANGLE, SEVENTH and MIDDLE cap Fajr and Isha at that
 * share of the night every day. MOONSIGHTING is the Moonsighting Committee's
 * seasonal rule. Same as the web and iPhone engines.
 */
enum class HighLatitudeRule { FALLBACK, ANGLE, SEVENTH, MIDDLE, MOONSIGHTING }

/**
 * The parameters one authority uses to turn the sun's position into prayer times.
 *
 * Every time the engine produces is `ceil(astronomical time + offset)` to the
 * minute. The offsets are each authority's precautionary minutes (ihtiyat). For
 * MUIS and JAKIM they were fitted against the full 2026 official timetables:
 * for MUIS the offline calculation is never earlier than the official time
 * (prayers up to 2 minutes later, sunrise up to 1 earlier); for JAKIM, whose
 * zones each use their own reference point, it is within about 2 minutes and errs late.
 * When online, the official table replaces the calculation with the exact times.
 */
data class CalculationMethod(
    val id: String,
    /** Long name, e.g. "MUIS · Singapore". */
    val name: String,
    /** Short label for chips, e.g. "MUIS". */
    val shortName: String,
    val fajrAngle: Double,
    /** Sun depression for Isha. Null when Isha is a fixed interval after Maghrib. */
    val ishaAngle: Double?,
    /** Minutes after Maghrib, used instead of [ishaAngle] (Umm al-Qura, Qatar). */
    val ishaInterval: Double?,
    /** Ramadan override for [ishaInterval] (Umm al-Qura uses 120). */
    val ramadanIshaInterval: Double?,
    /** Sun depression for Maghrib. Null means at sunset (Jafari uses 4.5°). */
    val maghribAngle: Double?,
    /** Precautionary minutes added before rounding up. */
    val offsets: Map<Prayer, Double>,
    /** True when the angles and offsets reproduce an authority's own published timetable. */
    val matchesOfficialTable: Boolean,
    val note: String,
    /** What to do on nights when twilight barely ends; see [HighLatitudeRule]. */
    val highLatitude: HighLatitudeRule = HighLatitudeRule.FALLBACK,
    /** Replaces [offsets] for these prayers at or north of [NORTH_FROM_LATITUDE] (the Kazakhstan board's own rule). */
    val northOffsets: Map<Prayer, Double> = emptyMap(),
    /**
     * Fajr and Isha angles that change with place: [latitude, longitude, fajr, isha] for each city of the
     * authority's timetable. The nearest one replaces fajrAngle and ishaAngle (FIANZ uses different angles across New Zealand).
     */
    val nearestAngles: List<List<Double>> = emptyList(),
) {
    /** The method with the angles of the nearest city in [nearestAngles]. Same as localAngles() in the web engine. */
    fun localAngles(lat: Double, lng: Double): CalculationMethod {
        if (nearestAngles.isEmpty()) return this
        val k = kotlin.math.cos(lat * Math.PI / 180)
        val best = nearestAngles.minByOrNull { r -> (r[0] - lat) * (r[0] - lat) + (r[1] - lng) * k * (r[1] - lng) * k }!!
        return copy(fajrAngle = best[2], ishaAngle = best[3])
    }

    /** The same method with another high-latitude rule (a country's own, see Countries.kt). */
    fun withHighLatitude(rule: HighLatitudeRule?): CalculationMethod =
        if (rule == null || rule == highLatitude) this else copy(highLatitude = rule)

    val parameterSummary: String
        get() {
            val isha = ishaAngle?.let { "Isha ${format(it)}°" } ?: "Isha +${(ishaInterval ?: 0.0).toInt()} min"
            return "Fajr ${format(fajrAngle)}° · $isha"
        }

    companion object {
        private fun format(v: Double): String =
            if (Math.rint(v) == v) v.toInt().toString() else String.format(java.util.Locale.US, "%.1f", v)

        val MUIS = CalculationMethod(
            "muis", "MUIS · Singapore", "MUIS", 20.0, 18.0, null, null, null,
            mapOf(Prayer.FAJR to 0.625, Prayer.SUNRISE to -0.375, Prayer.DHUHR to 1.5, Prayer.ASR to 0.5,
                Prayer.MAGHRIB to 0.875, Prayer.ISHA to 0.5),
            true,
            "Majlis Ugama Islam Singapura. Online, the app shows MUIS's official timetable; offline it calculates, never earlier than the official time.")

        val JAKIM = CalculationMethod(
            "jakim", "JAKIM · Malaysia", "JAKIM", 18.0, 18.0, null, null, null,
            mapOf(Prayer.FAJR to 2.375, Prayer.SUNRISE to -1.375, Prayer.DHUHR to 3.0, Prayer.ASR to 2.25,
                Prayer.MAGHRIB to 2.25, Prayer.ISHA to 2.375),
            true,
            "Malaysia's 18° Fajr criterion (since 2019). Online, the app shows JAKIM's official e-Solat timetable for your zone; offline it calculates to within about 2 minutes.")

        val KEMENAG = CalculationMethod(
            "kemenag", "Kemenag · Indonesia", "Kemenag", 20.0, 18.0, null, null, null,
            mapOf(Prayer.FAJR to 2.25, Prayer.SUNRISE to -4.5, Prayer.DHUHR to 3.25, Prayer.ASR to 2.5,
                Prayer.MAGHRIB to 3.25, Prayer.ISHA to 2.5),
            true,
            "Kementerian Agama. Online, the app shows Kemenag's official timetable for your city or regency; offline it calculates with offsets fitted on the full 2026 Jakarta, Surabaya and Makassar tables.")

        val SOUTHEAST_ASIA = CalculationMethod(
            "sea", "Southeast Asia standard", "SEA 20°/18°", 20.0, 18.0, null, null, null,
            mapOf(Prayer.DHUHR to 1.0), false,
            "The 20°/18° convention used across the Malay world. A sensible default where no national timetable exists.")

        val MWL = CalculationMethod(
            "mwl", "Muslim World League", "MWL", 18.0, 17.0, null, null, null, emptyMap(), false,
            "A widely used international method.")

        val KARACHI = CalculationMethod(
            "karachi", "Karachi · University of Islamic Sciences", "Karachi", 18.0, 18.0, null, null, null, emptyMap(), false,
            "Standard across Pakistan, India, Bangladesh and Afghanistan.")

        val UMM_AL_QURA = CalculationMethod(
            "ummalqura", "Umm al-Qura · Makkah", "Umm al-Qura", 18.5, null, 90.0, 120.0, null, emptyMap(), false,
            "The official calendar of Saudi Arabia, followed by the Haramain in Makkah and Madinah. Isha is 90 minutes after Maghrib, 120 in Ramadan.")

        val DUBAI = CalculationMethod(
            "dubai", "Dubai · UAE", "UAE", 18.2, 18.2, null, null, null,
            mapOf(Prayer.SUNRISE to -3.0, Prayer.DHUHR to 3.0, Prayer.ASR to 3.0, Prayer.MAGHRIB to 3.0), false,
            "United Arab Emirates convention.")

        val QATAR = CalculationMethod(
            "qatar", "Qatar", "Qatar", 18.0, null, 90.0, null, null, emptyMap(), false,
            "Isha 90 minutes after Maghrib.")

        val KUWAIT = CalculationMethod(
            "kuwait", "Kuwait", "Kuwait", 18.0, 17.5, null, null, null, emptyMap(), false, "Kuwait convention.")

        val TURKEY = CalculationMethod(
            "diyanet", "Diyanet · Türkiye", "Diyanet", 18.0, 17.0, null, null, null,
            mapOf(Prayer.SUNRISE to -7.25, Prayer.DHUHR to 4.75, Prayer.ASR to 3.25, Prayer.MAGHRIB to 5.875,
                Prayer.ISHA to -1.125), false,
            "Diyanet's method (Fajr 18°, Isha 17°, Asr at one shadow length), with precautionary minutes fitted on its published Istanbul timetable. Used by Turkish masjids across Europe too.",
            HighLatitudeRule.ANGLE)

        val TEHRAN = CalculationMethod(
            "tehran", "Tehran · Jafari", "Jafari", 17.7, 14.0, null, null, 4.5, emptyMap(), false,
            "Institute of Geophysics, University of Tehran. Maghrib when the sun is 4.5° below the horizon.")

        val EGYPTIAN = CalculationMethod(
            "egyptian", "Egyptian General Authority", "Egypt", 19.5, 17.5, null, null, null, emptyMap(), false,
            "The Egyptian General Authority of Survey. Also common in Syria, Libya and Sudan.")

        val ISNA = CalculationMethod(
            "isna", "ISNA · North America", "ISNA", 15.0, 15.0, null, null, null, emptyMap(), false,
            "The Islamic Society of North America. Followed by many masjids in the United States and Canada.",
            HighLatitudeRule.ANGLE)

        val MOONSIGHTING = CalculationMethod(
            "moonsighting", "Moonsighting Committee", "Moonsighting", 18.0, 18.0, null, null, null,
            mapOf(Prayer.DHUHR to 5.0, Prayer.MAGHRIB to 3.0), false,
            "Made for northern countries. Fajr and Isha follow the seasons so summer nights stay workable. Common in the UK, Ireland and North America.",
            HighLatitudeRule.MOONSIGHTING)

        val UOIF = CalculationMethod(
            "uoif", "Musulmans de France · 12°", "France 12°", 12.0, 12.0, null, null, null, emptyMap(), false,
            "The 12° angle used by Musulmans de France (formerly UOIF). Fajr is later and Isha earlier than most methods.",
            HighLatitudeRule.ANGLE)

        val GRANDE_MOSQUEE_PARIS = CalculationMethod(
            "gmp", "Grande Mosquée de Paris", "Mosquée de Paris", 18.0, null, 90.0, null, null,
            mapOf(Prayer.SUNRISE to -1.0, Prayer.DHUHR to 5.0, Prayer.MAGHRIB to 3.0), false,
            "The method of the Grande Mosquée de Paris, fitted on its published 2026 Paris timetable. Fajr follows the seasons and is never earlier than 18°, Isha is 90 minutes after sunset, 5 minutes are added at midday and 3 after sunset, and Asr is at one shadow length.",
            HighLatitudeRule.MOONSIGHTING)

        val FIANZ = CalculationMethod(
            "fianz", "FIANZ · New Zealand", "FIANZ", 18.0, 18.0, null, null, null, emptyMap(), false,
            "The method of FIANZ, the Federation of Islamic Associations of New Zealand, fitted on its published 2026 timetables. Fajr and Isha use the angles of the nearest FIANZ city, 18° around Auckland and Hamilton, 17° in much of the central North Island, and about 16° and 15° from Wellington south. Dhuhr at noon and Asr at one shadow length.",
            nearestAngles = listOf(
                listOf(-35.7251, 174.3237, 18.0, 18.0), // Whangarei
                listOf(-36.8485, 174.7633, 18.0, 18.0), // Auckland
                listOf(-37.6878, 176.1651, 17.0, 16.5), // Tauranga
                listOf(-37.787, 175.279, 18.0, 18.0), // Hamilton
                listOf(-38.1368, 176.2497, 17.0, 17.0), // Rotorua
                listOf(-38.6857, 176.0702, 17.0, 17.0), // Taupo
                listOf(-39.0556, 174.0752, 17.0, 17.0), // New Plymouth
                listOf(-39.4928, 176.912, 16.0, 15.0), // Napier
                listOf(-39.5917, 174.2833, 17.0, 17.0), // Hawera
                listOf(-39.6764, 175.7975, 17.0, 17.0), // Taihape
                listOf(-40.3523, 175.6082, 17.0, 17.0), // Palmerston North
                listOf(-40.9597, 175.6575, 17.0, 17.0), // Masterton
                listOf(-41.2706, 173.284, 16.0, 15.0), // Nelson
                listOf(-41.2865, 174.7762, 16.0, 15.0), // Wellington
                listOf(-41.5134, 173.9612, 15.5, 15.0), // Blenheim
                listOf(-43.5321, 172.6362, 16.0, 15.0), // Christchurch
                listOf(-45.0312, 168.6626, 16.0, 15.0), // Queenstown
                listOf(-45.8788, 170.5028, 16.0, 15.0), // Dunedin
                listOf(-46.0988, 168.9456, 16.0, 15.0), // Gore
                listOf(-46.4132, 168.3538, 16.0, 15.0), // Invercargill
            ))

        val RUSSIA = CalculationMethod(
            "russia", "Muslims of Russia", "Russia", 16.0, 15.0, null, null, null, emptyMap(), false,
            "The Spiritual Administration of Muslims of Russia.", HighLatitudeRule.ANGLE)

        val ALGERIA = CalculationMethod(
            "algeria", "Algeria", "Algeria", 18.0, 17.0, null, null, null, mapOf(Prayer.MAGHRIB to 3.0), false,
            "The method of Algeria's Ministry of Religious Affairs and Endowments.")

        val TUNISIA = CalculationMethod(
            "tunisia", "Tunisia", "Tunisia", 18.0, 18.0, null, null, null,
            mapOf(Prayer.DHUHR to 7.0, Prayer.MAGHRIB to 2.0), false,
            "The method of Tunisia's Ministry of Religious Affairs.")

        val MOROCCO = CalculationMethod(
            "morocco", "Morocco", "Morocco", 19.0, 17.0, null, null, null,
            mapOf(Prayer.DHUHR to 5.0, Prayer.MAGHRIB to 2.0), false,
            "The method of Morocco's Ministry of Habous and Islamic Affairs.")

        val JORDAN = CalculationMethod(
            "jordan", "Jordan", "Jordan", 18.0, 18.0, null, null, null, emptyMap(), false,
            "The method of Jordan's Ministry of Awqaf and Islamic Affairs. Also used in Palestine.")

        val IC_BIH = CalculationMethod(
            "icbih", "Islamic Community · Bosnia and Herzegovina", "IC BiH", 18.0, 16.0, null, null, null,
            mapOf(Prayer.SUNRISE to -7.875, Prayer.DHUHR to 0.625, Prayer.ASR to 0.25, Prayer.MAGHRIB to 6.25,
                Prayer.ISHA to 0.375), false,
            "The Islamic Community of Bosnia and Herzegovina and its Takvim method (Fajr 18°, Isha 16°, Asr at one shadow length), with its minutes of caution at sunrise and sunset, fitted on its published times for Sarajevo. Never earlier than the published time.")

        val KMSH = CalculationMethod(
            "kmsh", "KMSH · Albania", "KMSH", 18.0, 17.0, null, null, null,
            mapOf(Prayer.SUNRISE to -7.75, Prayer.DHUHR to 4.75, Prayer.ASR to 4.125, Prayer.MAGHRIB to 7.625,
                Prayer.ISHA to 1.125), false,
            "The method of the Muslim Community of Albania, KMSH (Fajr 18°, Isha 17°, Asr at one shadow length), with minutes fitted on its 2026 Tirana calendar. Never earlier than the published time.")

        const val NORTH_FROM_LATITUDE = 48.0

        val QMDB = CalculationMethod(
            "qmdb", "QMDB · Kazakhstan", "QMDB", 15.0, 15.0, null, null, null,
            mapOf(Prayer.FAJR to -0.5, Prayer.SUNRISE to -3.5, Prayer.DHUHR to 2.5, Prayer.ASR to 2.5,
                Prayer.MAGHRIB to 2.5, Prayer.ISHA to -0.5), false,
            "The method of the Spiritual Administration of Muslims of Kazakhstan (QMDB), with Fajr and Isha at 15°, Asr at two shadow lengths, with minutes added at midday, Asr and sunset and taken off at sunrise, more of them from latitude 48° north. Checked against its published formula for a full year.",
            HighLatitudeRule.ANGLE,
            mapOf(Prayer.SUNRISE to -5.5, Prayer.DHUHR to 4.5, Prayer.ASR to 4.5, Prayer.MAGHRIB to 4.5))

        val MUFTIYAT_KG = CalculationMethod(
            "muftiyatkg", "Muftiyat · Kyrgyzstan", "Muftiyat", 18.0, 16.0, null, null, null,
            mapOf(Prayer.FAJR to -0.125, Prayer.SUNRISE to -1.0, Prayer.ASR to 1.5, Prayer.MAGHRIB to 6.875,
                Prayer.ISHA to 0.125), false,
            "The method of the Spiritual Administration of Muslims of Kyrgyzstan, Muftiyat (Fajr 18°, Isha 16°, Asr at two shadow lengths), with minutes fitted on its published 2026 Bishkek calendar. Never earlier than the published time.")

        val all: List<CalculationMethod> = listOf(
            MUIS, JAKIM, KEMENAG, SOUTHEAST_ASIA, MWL, KARACHI, UMM_AL_QURA, DUBAI, QATAR, KUWAIT, TURKEY, TEHRAN, EGYPTIAN,
            ISNA, MOONSIGHTING, UOIF, GRANDE_MOSQUEE_PARIS, FIANZ, RUSSIA, ALGERIA, TUNISIA, MOROCCO, JORDAN, IC_BIH, KMSH, QMDB, MUFTIYAT_KG,
        )

        fun withId(id: String?): CalculationMethod? = all.firstOrNull { it.id == id } ?: custom(id)

        // My own angles: kept as a method id like "custom-15-15" (Fajr degrees, then Isha degrees).
        val customAngleChoices: List<Double> = (0..20).map { 10.0 + it / 2.0 }

        /** Whole and half degrees only, kept between 10 and 20, so an odd start (Dubai 18.2, Tehran 17.7) still gives a usable id. */
        private fun snap(d: Double): Double = (Math.round(d * 2) / 2.0).coerceIn(10.0, 20.0)

        fun customId(fajr: Double, isha: Double): String = "custom-${format(snap(fajr))}-${format(snap(isha))}"

        /** Fajr and Isha degrees from a custom id, or null when it is not one or the numbers are out of range. */
        fun customAngles(id: String?): Pair<Double, Double>? {
            val m = id?.let { Regex("^custom-(\\d+(?:\\.5)?)-(\\d+(?:\\.5)?)$").matchEntire(it) } ?: return null
            val f = m.groupValues[1].toDouble()
            val i = m.groupValues[2].toDouble()
            return if (f in 10.0..20.0 && i in 10.0..20.0) f to i else null
        }

        private fun custom(id: String?): CalculationMethod? {
            val (f, i) = customAngles(id) ?: return null
            return CalculationMethod(id!!, "My own angles", "My angles", f, i, null, null, null, emptyMap(), false,
                "The Fajr and Isha angles you chose yourself, for a masjid or authority that uses different ones. Follow your local religious authority.",
                HighLatitudeRule.ANGLE)
        }
    }
}
