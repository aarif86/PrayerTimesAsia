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

    // Fair calendar (count starts on install day). Same rules as web/src/core/rugs.ts and ios Core/Rugs.swift.

    /** Days a person can still tick or fix: today and the 2 before. */
    const val EDIT_WINDOW_DAYS = 3

    /** Holy-site Ramadan rugs can be previewed any time. Earning them is for the Ramadan special only, and stays off until the owner says so. */
    const val RAMADAN_EARNING_ENABLED = false

    enum class DayState { BEFORE_START, OPEN, CLOSED, FUTURE }

    private fun plusDays(key: String, days: Long): String = java.time.LocalDate.parse(key).plusDays(days).toString()

    /** Where a day sits in the fair calendar. Keys are "yyyy-MM-dd", so text order is date order. */
    fun dayState(key: String, today: String, start: String?): DayState {
        if (key > today) return DayState.FUTURE
        if (start != null && key < start) return DayState.BEFORE_START
        return if (key >= plusDays(today, -(EDIT_WINDOW_DAYS - 1).toLong())) DayState.OPEN else DayState.CLOSED
    }

    /** The latest day seen to keep: never more than a day ahead of the clock, so one wrong clock cannot lock real days. */
    fun nextLastSeen(clock: String, lastSeen: String?): String {
        if (lastSeen == null || lastSeen > plusDays(clock, 1)) return clock
        return if (lastSeen > clock) lastSeen else clock
    }

    /** The clock's day, but never earlier than a day already seen. */
    fun effectiveToday(clock: String, lastSeen: String?): String = nextLastSeen(clock, lastSeen)

    /** First day of the count: the first tick already made, or today for a new person. */
    fun startDay(existingKeys: Collection<String>, today: String): String = existingKeys.minOrNull()?.takeIf { it < today } ?: today

    /** One day's threads after the cap of 5 (only from [from]; earlier days keep what they wove). */
    fun cappedThreads(raw: Double, day: String, from: String?): Double = if (from != null && day >= from) minOf(THREADS_PER_DAY.toDouble(), raw) else raw

    /** Can a rest day be set on this day: inside the window or from today on. */
    fun canSetRest(state: DayState): Boolean = state == DayState.OPEN

    // Choosing the next rug

    /** The rug at a position: the person's own choice first, then the usual order skipping rugs already chosen. */
    fun atChosen(index: Int, order: List<Rug>, chosen: List<String>): Rug? {
        if (index < chosen.size) byId(chosen[index])?.let { return it }
        if (order.isEmpty()) return null
        if (chosen.isEmpty()) return order[index % order.size]
        val used = chosen.take(index).toSet()
        val rest = order.filter { it.id !in used }
        val slot = (index - chosen.size).coerceAtLeast(0)
        return if (rest.isEmpty()) order[index % order.size] else rest[slot % rest.size]
    }

    /** Home country rugs are open. Finishing one home country rug opens every country. A country with no rugs is all open. */
    fun isOpen(rug: Rug, home: String?, finished: List<Rug>, order: List<Rug>): Boolean {
        val cc = home?.uppercase().orEmpty()
        if (order.none { it.country == cc }) return true
        if (finished.any { it.country == cc }) return true
        return rug.country == cc
    }

    /** New choices after picking [pick] for position [index]. Earlier positions are frozen as they are now. */
    fun choosing(pick: String, index: Int, order: List<Rug>, chosen: List<String>): List<String> =
        (0 until index).mapNotNull { atChosen(it, order, chosen)?.id } + pick

    /** A random open rug that is not finished and not weaving now. Null when nothing is left. */
    fun surprise(open: List<Rug>, finished: List<Rug>, current: Rug?, pick: (Int) -> Int): Rug? {
        val done = finished.map { it.id }.toSet()
        val pool = open.filter { it.id !in done && it.id != current?.id }
        return if (pool.isEmpty()) null else pool[pick(pool.size).coerceIn(0, pool.size - 1)]
    }
}
