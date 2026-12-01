package com.prayertimesasia.core

/**
 * The prayer rug, a line-by-line mirror of web/src/core/rugs.ts. Every prayer ticked weaves a thread, on time
 * or made up. A rest day (haid or nifas) weaves five soft gold threads. A missed prayer never unweaves anything.
 * 150 threads finish one rug, about 30 full days. Finished rugs go to a private collection kept on the phone.
 */
object Rugs {
    const val THREADS_PER_RUG = 150
    const val THREADS_PER_DAY = 5

    /** Days of Ramadan that must count to earn the Ramadan rug (of 29 or 30). */
    const val RAMADAN_REQUIRED_DAYS = 20

    /** From this Ramadan night on, the pick is locked in. */
    const val RAMADAN_PICK_LOCK_NIGHT = 21

    /** [id] is "country/file" as in web/src/assets/rugs, [drawable] the picture's resource name. */
    data class Rug(val id: String, val country: String, val name: String, val ramadan: Boolean = false) {
        val drawable: String get() = "rug_" + id.replace('/', '_').replace('-', '_')
    }

    private fun r(cc: String, file: String, name: String, ramadan: Boolean = false) = Rug("$cc/$file", cc.uppercase(), name, ramadan)

    /** Same lists as the rugs.json files on the web. The first rug of a country is its starter. */
    val ALL: List<Rug> = listOf(
        r("sg", "heritage", "Heritage"), r("sg", "marina-bay", "Marina Bay"), r("sg", "garden-city", "Garden City"),
        r("my", "modern-malaysia", "Modern Malaysia"), r("my", "royal-nusantara", "Royal Nusantara"), r("my", "garden-nusantara", "Garden of Nusantara"),
        r("id", "batik", "Batik Heritage"), r("id", "islamic", "Islamic Archipelago"), r("id", "tropical", "Tropical Archipelago"),
        r("bn", "abode-of-peace", "The Abode of Peace"),
        r("ramadan", "rawdah-green", "Rawdah Green", true), r("ramadan", "rawdah-red", "Rawdah Red", true),
        r("ramadan", "noble-sanctuary", "The Noble Sanctuary", true), r("ramadan", "sacred-sanctuary", "The Sacred Sanctuary", true),
        r("ramadan", "city-of-light", "Madinah City of Light", true),
    )

    /** Countries with rugs ready, then the order the rest follow. */
    private val COUNTRY_ORDER = listOf("SG", "MY", "ID", "BN")

    /** The order rugs are woven in: the user's country first, then SG, MY, ID, BN. Ramadan rugs are never part of it. */
    fun order(country: String?, all: List<Rug> = ALL): List<Rug> {
        val cc = country?.uppercase().orEmpty()
        val everyday = all.filter { !it.ramadan }
        fun rank(c: String) = if (c == cc) -1 else COUNTRY_ORDER.indexOf(c).takeIf { it >= 0 } ?: 100
        val countries = everyday.map { it.country }.distinct().sortedWith(compareBy({ rank(it) }, { it }))
        return countries.flatMap { c -> everyday.filter { it.country == c } }
    }

    fun ramadanRugs(all: List<Rug> = ALL): List<Rug> = all.filter { it.ramadan }

    fun byId(id: String): Rug? = ALL.firstOrNull { it.id == id }

    /** Threads one day weaves. A rest day weaves all five. */
    fun dayThreads(prayed: Int, excused: Boolean): Int = if (excused) THREADS_PER_DAY else prayed.coerceIn(0, THREADS_PER_DAY)

    data class Progress(val finished: Int, val woven: Int, val fraction: Float)

    fun progress(totalThreads: Int): Progress {
        val t = totalThreads.coerceAtLeast(0)
        val woven = t % THREADS_PER_RUG
        return Progress(t / THREADS_PER_RUG, woven, woven / THREADS_PER_RUG.toFloat())
    }

    /** After the last rug the collection starts over, so it never runs dry. */
    fun at(order: List<Rug>, index: Int): Rug? = if (order.isEmpty()) null else order[index % order.size]

    // Ramadan editions: the user picks one rug, and it unlocks only on the last day of Ramadan.

    /** Does a day count toward the Ramadan rug. Rest days always count. */
    fun ramadanDayCounts(prayed: Int, excused: Boolean): Boolean = excused || prayed >= THREADS_PER_DAY

    data class RamadanState(
        /** Hijri year as text, the key for picks and earned rugs ("1448"). */
        val year: String,
        val counted: Int,
        val required: Int,
        /** The last day of Ramadan, "yyyy-MM-dd". */
        val lastDay: String,
        /** Today is the last day or later, so it can be settled. */
        val ended: Boolean,
        val canPick: Boolean,
        val pick: String?,
        val earned: String?,
    )

    /** The rug to grant when Ramadan ends: the pick, if enough days counted. Never grants twice. */
    fun grant(s: RamadanState): String? = if (s.ended && s.earned == null && s.pick != null && s.counted >= s.required) s.pick else null
}
