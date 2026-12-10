package com.prayertimesasia.core

/**
 * The niat for joining two prayers (jamak) while travelling, Shafi'i. Short customary wordings.
 * The niat is in the heart; showing it is only to help. Same Arabic and Rumi lines as iPhone and web.
 */
object Niat {
    enum class Duo { ZUHR, MAGHRIB }
    data class Line(val prayer: Prayer, val rakaat: Int, val arabic: String, val rumi: String)

    private const val END = " لِلّٰهِ تَعَالَى"
    private const val END_RUMI = " lillahi ta'ala"

    private data class Base(val ar: String, val rumi: String, val rakaat: Int)
    private fun base(p: Prayer) = when (p) {
        Prayer.DHUHR -> Base("أُصَلِّي فَرْضَ الظُّهْرِ رَكْعَتَيْنِ", "Usolli fardhaz zuhri rak'ataini", 2)
        Prayer.ASR -> Base("أُصَلِّي فَرْضَ الْعَصْرِ رَكْعَتَيْنِ", "Usolli fardhal 'asri rak'ataini", 2)
        Prayer.MAGHRIB -> Base("أُصَلِّي فَرْضَ الْمَغْرِبِ ثَلَاثَ رَكَعَاتٍ", "Usolli fardhal maghribi thalatha raka'atin", 3)
        else -> Base("أُصَلِّي فَرْضَ الْعِشَاءِ رَكْعَتَيْنِ", "Usolli fardhal 'isyai rak'ataini", 2)
    }

    /** The pair's two prayers in order, each with its own niat line. */
    fun prayers(pair: Duo, choice: JoinChoice): List<Line> {
        val early = choice == JoinChoice.EARLY
        val ar = if (early) "جَمْعَ تَقْدِيمٍ" else "جَمْعَ تَأْخِيرٍ"
        val rumi = if (early) "jam'a taqdimin" else "jam'a ta'khirin"
        val ids = if (pair == Duo.ZUHR) listOf(Prayer.DHUHR, Prayer.ASR) else listOf(Prayer.MAGHRIB, Prayer.ISHA)
        return ids.map { Line(it, base(it).rakaat, "${base(it).ar} $ar$END", "${base(it).rumi} $rumi$END_RUMI") }
    }

    /** "Niat to delay": made while the first prayer's time is open (Join later only). */
    fun delay(pair: Duo): Pair<String, String> = if (pair == Duo.ZUHR)
        "نَوَيْتُ تَأْخِيرَ الظُّهْرِ إِلَى الْعَصْرِ لِلّٰهِ تَعَالَى" to "Nawaitu ta'khiraz zuhri ilal 'asri lillahi ta'ala"
    else "نَوَيْتُ تَأْخِيرَ الْمَغْرِبِ إِلَى الْعِشَاءِ لِلّٰهِ تَعَالَى" to "Nawaitu ta'khiral maghribi ilal 'isyai lillahi ta'ala"
}
