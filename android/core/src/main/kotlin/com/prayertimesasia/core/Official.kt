package com.prayertimesasia.core

import java.time.LocalDate
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import java.text.Normalizer

/** "yyyy-MM-dd" → prayer raw value → "HH:mm". */
typealias OfficialTable = Map<String, Map<String, String>>

/**
 * Exact official timetables when online: MUIS for Singapore, JAKIM e-Solat for
 * Malaysia and Kemenag for Indonesia. Requests carry only a year, a zone code or a
 * regency name, never coordinates. This file holds the pure parts (which source
 * applies, the parsers); the app downloads and caches.
 */
sealed class OfficialSource {
    data object Muis : OfficialSource()
    data class Jakim(val zone: String) : OfficialSource()
    /** Kemenag regency/city, by the name the geocoder gives for where you are. */
    data class Kemenag(val regency: String) : OfficialSource()
    /**
     * London Unified Prayer Timetable (East London Mosque), from the app's own
     * published copy, so the API key stays in the repo's Actions secrets.
     */
    data object London : OfficialSource()
    /**
     * Brunei's Ministry of Religious Affairs (KHEU) timetable for one zone, from the
     * app's own published copy (tools/fetch_brunei.py, via ruqqq/prayertimes-database).
     */
    data class Brunei(val zone: String) : OfficialSource()
    /**
     * New Zealand's FIANZ timetable for one city, from the app's own published copy
     * (tools/publish_fianz.py, from data/fianz/).
     */
    data class Fianz(val city: String) : OfficialSource()

    val label: String
        get() = when (this) {
            Muis -> "MUIS official timetable"
            is Jakim -> if (Official.isMuftiZone(zone)) "Jabatan Mufti Sarawak · Zon ${zone.drop(3).toInt()}" else "JAKIM e-Solat · zone $zone"
            is Kemenag -> "Kemenag · $regency"
            London -> "London Unified Prayer Timetable"
            is Brunei -> "Ministry of Religious Affairs, Brunei · zone $zone"
            is Fianz -> "FIANZ timetable · $city"
        }

    /** Authority name for the source badge. */
    val authority: String
        get() = when (this) {
            Muis -> "MUIS"
            is Jakim -> if (Official.isMuftiZone(zone)) "Mufti Sarawak" else "JAKIM"
            is Kemenag -> "Kemenag"
            London -> "London Unified"
            is Brunei -> "KHEU"
            is Fianz -> "FIANZ"
        }

    /**
     * The authority's own public timetable page, checked by hand Dec 2026.
     * Zone or area is what the reader picks on that page, since none of them
     * take it in the address.
     */
    data class Page(val url: String, val name: String, val site: String, val zone: String? = null, val area: String? = null)

    val page: Page
        get() = when (this) {
            Muis -> Page("https://www.muis.gov.sg/resources/islamic-calendar/", "MUIS", "muis.gov.sg")
            is Jakim ->
                if (Official.isMuftiZone(zone)) Page("https://muftinegeri.sarawak.gov.my/web/home/index/", "Jabatan Mufti Sarawak", "muftinegeri.sarawak.gov.my", zone = "Zon ${zone.drop(3).toInt()}")
                else Page("https://www.e-solat.gov.my/index.php?siteId=24&pageId=24", "JAKIM e-Solat", "e-solat.gov.my", zone = zone)
            is Kemenag -> Page("https://bimasislam.kemenag.go.id/", "Bimas Islam", "bimasislam.kemenag.go.id", area = regency)
            London -> Page("https://www.londonprayertimes.com/", "London Prayer Times", "londonprayertimes.com")
            is Brunei -> Page("https://www.mufti.gov.bn/", "Brunei State Mufti", "mufti.gov.bn")
            is Fianz -> Page("https://fianz.com/prayer-times/", "FIANZ", "fianz.com", area = city)
        }

    /** Subscribable calendar feed built by the iOS repo's feeds workflow from the same official table. */
    val calendarFeed: String?
        get() {
            val name = when (this) {
                Muis -> "sg-muis"
                is Jakim -> if (Official.isMuftiZone(zone)) return null else "my-${zone.lowercase()}"
                is Kemenag, London, is Brunei, is Fianz -> return null
            }
            return "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/$name.ics"
        }

    fun cacheKey(year: Int): String = when (this) {
        Muis -> "muis-$year"
        is Jakim -> "jakim-$zone-$year"
        is Kemenag -> "kemenag-${Official.kemenagCore(regency).core}-$year"
        London -> "london-$year"
        is Brunei -> "brunei-$zone-$year"
        is Fianz -> "fianz-${Official.fianzSlug(city)}-$year"
    }
}

object Official {
    /**
     * data.gov.sg publishes one MUIS dataset per year. Years after release are
     * read from config/official-sources.json in the GitHub repo.
     */
    val muisDatasets: Map<Int, String> = mapOf(2026 to "d_d441e7242e78efc566024dd5b0d9829c")
    const val REMOTE_CONFIG = "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/main/config/official-sources.json"

    fun muisUrl(dataset: String) = "https://data.gov.sg/api/action/datastore_search?resource_id=$dataset&limit=400"
    fun jakimUrl(zone: String) = "https://www.e-solat.gov.my/index.php?r=esolatApi/takwimsolat&period=year&zone=$zone"
    const val KEMENAG_CITIES_URL = "https://api.myquran.com/v2/sholat/kota/semua"
    fun kemenagUrl(id: String, year: Int, month: Int) =
        "https://api.myquran.com/v2/sholat/jadwal/$id/$year/${month.toString().padStart(2, '0')}"

    /**
     * Which official table applies, if any. Only when the method in use is that
     * authority's own - a user who pinned another method gets that method.
     * [year] matters only for Selangor: whose code to ask e-Solat for on a day in that year.
     */
    fun source(place: Place, method: CalculationMethod, zoneOverride: String?, year: Int = LocalDate.now().year): OfficialSource? {
        val country = place.countryCode?.uppercase()
        // Choosing MUIS or JAKIM near (not only inside) its country uses that
        // authority's own table too, e.g. JAKIM's Johor zone from Singapore.
        if (method.id == "muis" && (country == "SG" || Geo.distanceKm(place.coordinates, SINGAPORE_CENTRE) <= NEARBY_KM)) {
            return OfficialSource.Muis
        }
        if (method.id == "jakim") {
            val pinned = zoneOverride?.let { jakimPinZone(it, place.coordinates) }
            if (country == "MY") return OfficialSource.Jakim(jakimZoneInYear(pinned ?: nearestJakimZone(place.coordinates), year))
            // A pinned zone only counts near Malaysia: its table holds Malaysian clock times.
            val near = nearestJakimZoneAndDistance(place.coordinates)
            return if (near != null && near.second <= NEARBY_KM) OfficialSource.Jakim(jakimZoneInYear(pinned ?: near.first, year)) else null
        }
        return when (country to method.id) {
            "ID" to "kemenag" -> {
                val name = place.district ?: place.region ?: (if (place.name == "Current location") null else place.name)
                name?.let { OfficialSource.Kemenag(it) }
            }
            "BN" to "sea" -> OfficialSource.Brunei(nearestBruneiZone(place.coordinates))
            "NZ" to "fianz" -> OfficialSource.Fianz(nearestFianzCity(place.coordinates))
            "GB" to "moonsighting" ->
                if (Geo.distanceKm(place.coordinates, LONDON_CENTRE) <= LONDON_RADIUS_KM) OfficialSource.London else null
            else -> null
        }
    }

    /**
     * Sarawak's twelve zones from 1 January 2027 (Jabatan Mufti Sarawak, Zon 1 to Zon 12), as our codes
     * SWM01 to SWM12. e-Solat still lists the old nine, so these come from the app's own published copy
     * (tools/publish_sarawak.py), in the same format as gb-london.json. See docs/sarawak-2027.md.
     */
    fun isMuftiZone(zone: String): Boolean = Regex("^SWM\\d{2}$").matches(zone)
    fun muftiFeed(zone: String) = "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/my-${zone.lowercase()}.json"

    /** The mufti zones, and the e-Solat zone each was in until 31 Dec 2026 (Zon 1 is Bario and Ba'kelalan, Zon 2 Merapok). */
    private val SARAWAK_BEFORE_2027 = mapOf(
        "SWM01" to "SWK02", "SWM02" to "SWK01", "SWM03" to "SWK01", "SWM04" to "SWK03", "SWM05" to "SWK02", "SWM06" to "SWK03",
        "SWM07" to "SWK04", "SWM08" to "SWK04", "SWM09" to "SWK05", "SWM10" to "SWK06", "SWM11" to "SWK07", "SWM12" to "SWK08",
    )

    /** The old e-Solat zone for a mufti zone: where the app goes if the mufti's copy cannot be read. */
    fun jakimZoneBefore2027(zone: String): String = SARAWAK_BEFORE_2027[zone] ?: zone

    /**
     * Selangor's nine district zones, and the larger zone each was in until 31 Dec 2026.
     * JAKIM reused SGR01 to SGR03, so the same code is another area from 1 January 2027.
     */
    private val SELANGOR_BEFORE_2027 = mapOf(
        "SGR01" to "SGR01", "SGR02" to "SGR01", "SGR03" to "SGR01", "SGR04" to "SGR01", "SGR05" to "SGR01",
        "SGR06" to "SGR02", "SGR07" to "SGR02", "SGR08" to "SGR03", "SGR09" to "SGR03",
    )
    private val REUSED = setOf("SGR01", "SGR02", "SGR03")

    /** The code e-Solat uses in [year] for one of the app's zones (JakimZones uses the 2027 codes). */
    fun jakimZoneInYear(zone: String, year: Int): String = if (year < 2027) SELANGOR_BEFORE_2027[zone] ?: SARAWAK_BEFORE_2027[zone] ?: zone else zone

    /** What the zone list saves: SGR01 to SGR03 carry "-2027", so a pin made before then is never read as the new district. */
    fun jakimPin(zone: String): String = if (zone in REUSED) "$zone-2027" else zone

    /**
     * The zone (2027 codes) a saved pin means. A plain SGR01 to SGR03 is one of the old, larger zones: the
     * nearest of its districts. A plain SWK01 to SWK09 is an old Sarawak zone: the nearest mufti zone that was in it.
     */
    fun jakimPinZone(pin: String, c: Coordinates): String =
        if (pin in REUSED) nearestJakimZoneAndDistance(c) { SELANGOR_BEFORE_2027[it] == pin }?.first ?: pin
        else if (Regex("^SWK0[1-9]$").matches(pin)) nearestJakimZoneAndDistance(c) { SARAWAK_BEFORE_2027[it] == pin }?.first ?: pin
        else pin.removeSuffix("-2027")

    /** Central Singapore, and how far from an authority's area its own table is still used when you choose it. */
    val SINGAPORE_CENTRE = Coordinates(1.3521, 103.8198)
    const val NEARBY_KM = 40.0
    /** MUIS years published as a PDF but not yet on data.gov.sg (tools/publish_muis.py). */
    const val MUIS_FEED = "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/sg-muis.json"
    /** e-Solat's period=year is only the current year; another year is asked for as a date range (POST datestart, dateend). */
    fun jakimRangeUrl(zone: String) = "https://www.e-solat.gov.my/index.php?r=esolatApi/takwimsolat&period=duration&zone=$zone"

    const val LONDON_FEED = "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/gb-london.json"
    /** Central London; the timetable is for Greater London. */
    val LONDON_CENTRE = Coordinates(51.5074, -0.1278)
    const val LONDON_RADIUS_KM = 35.0

    /**
     * New Zealand's FIANZ city timetables, published by the feeds workflow
     * (tools/publish_fianz.py). The city nearest to you, the same city whose
     * angles the fianz method uses.
     */
    val FIANZ_CITIES: List<Triple<String, Double, Double>> = listOf(
        Triple("Whangarei", -35.7251, 174.3237), Triple("Auckland", -36.8485, 174.7633), Triple("Tauranga", -37.6878, 176.1651),
        Triple("Hamilton", -37.787, 175.279), Triple("Rotorua", -38.1368, 176.2497), Triple("Taupo", -38.6857, 176.0702),
        Triple("New Plymouth", -39.0556, 174.0752), Triple("Napier", -39.4928, 176.912), Triple("Hawera", -39.5917, 174.2833),
        Triple("Taihape", -39.6764, 175.7975), Triple("Palmerston North", -40.3523, 175.6082), Triple("Masterton", -40.9597, 175.6575),
        Triple("Nelson", -41.2706, 173.284), Triple("Wellington", -41.2865, 174.7762), Triple("Blenheim", -41.5134, 173.9612),
        Triple("Christchurch", -43.5321, 172.6362), Triple("Queenstown", -45.0312, 168.6626), Triple("Dunedin", -45.8788, 170.5028),
        Triple("Gore", -46.0988, 168.9456), Triple("Invercargill", -46.4132, 168.3538),
    )
    fun fianzSlug(city: String) = city.lowercase().replace(' ', '-')
    fun fianzFeed(city: String) = "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/nz-${fianzSlug(city)}.json"
    fun nearestFianzCity(c: Coordinates): String =
        FIANZ_CITIES.minByOrNull { (_, lat, lng) -> Geo.distanceKm(c, Coordinates(lat, lng)) }!!.first

    fun bruneiFeed(zone: String) = "https://raw.githubusercontent.com/aarif86/PrayerTimesAsia/feeds/bn-${zone.lowercase()}.json"
    /** KHEU's zones: BRN01 Brunei-Muara and Temburong, BRN02 Tutong (+1 min), BRN03 Belait (+3 min). */
    val BRUNEI_POINTS: List<Triple<String, Double, Double>> = listOf(
        Triple("BRN01", 4.9031, 114.9398), Triple("BRN01", 5.0267, 115.0658), Triple("BRN01", 4.7086, 115.0717),
        Triple("BRN02", 4.8028, 114.6497),
        Triple("BRN03", 4.5836, 114.2312), Triple("BRN03", 4.6069, 114.3217),
    )

    fun nearestBruneiZone(c: Coordinates): String {
        var best = "BRN01" to Double.MAX_VALUE
        for ((zone, lat, lng) in BRUNEI_POINTS) {
            val d = Geo.distanceKm(c, Coordinates(lat, lng))
            if (d < best.second) best = zone to d
        }
        return best.first
    }

    /** Plain words for the source line when a table other than the country's own applies. */
    fun summary(source: OfficialSource?, short: Boolean = false): String? {
        if (source != OfficialSource.London) return null
        return if (short) "London Unified Prayer Timetable from East London Mosque, followed by many London masjids."
        else "London Unified Prayer Timetable from East London Mosque, followed by many London masjids. " +
            "When it can't be downloaded, the app uses the Moonsighting Committee method. Your local masjid may differ by a few minutes."
    }

    /** gb-london.json (tools/fetch_london.py), also bn-<zone>.json (tools/fetch_brunei.py): {"times":{"2026-11-11":{"fajr":"05:43","sunrise":"07:13",...}}} */
    fun parseLondon(text: String): OfficialTable {
        val days = json.parseToJsonElement(text).jsonObject["times"] as? JsonObject
            ?: throw IllegalArgumentException("Not a London timetable")
        val out = mutableMapOf<String, Map<String, String>>()
        for ((date, el) in days) {
            val r = el as? JsonObject ?: continue
            if (date.length != 10) continue
            val row = Prayer.all.mapNotNull { p -> r.string(p.raw)?.let(::hhmm)?.let { p.raw to it } }.toMap()
            if (row.size == 6) out[date] = row
        }
        return out
    }

    fun nearestJakimZone(c: Coordinates): String = nearestJakimZoneAndDistance(c)?.first ?: "WLY01"

    fun nearestJakimZoneAndDistance(c: Coordinates, only: (String) -> Boolean = { true }): Pair<String, Double>? {
        var best: Pair<String, Double>? = null
        for ((zone, lat, lng) in JakimZones.points) {
            if (!only(zone)) continue
            val d = Geo.distanceKm(c, Coordinates(lat, lng))
            if (d < (best?.second ?: Double.MAX_VALUE)) best = zone to d
        }
        return best
    }

    private val json = Json { ignoreUnknownKeys = true }

    private fun JsonObject.string(key: String): String? = (this[key] as? JsonPrimitive)?.contentOrNull

    /**
     * e-Solat: {"prayerTime":[{"date":"01-Jan-2026","fajr":"06:06:00","syuruk":"07:18:00",
     * "dhuhr":"13:19:00","asr":"16:42:00","maghrib":"19:17:00","isha":"20:31:00",...}],...}
     * Month abbreviations are Malay ("Mac", "Ogos", "Dis").
     */
    fun parseJakim(text: String, year: Int): OfficialTable {
        val root = json.parseToJsonElement(text).jsonObject
        val rows = (root["prayerTime"] as? JsonArray) ?: return emptyMap()
        val out = mutableMapOf<String, Map<String, String>>()
        for (el in rows) {
            val r = el as? JsonObject ?: continue
            val date = r.string("date")?.let(::jakimDate) ?: continue
            if (!date.startsWith("$year-")) continue
            val values = mapOf(Prayer.FAJR to "fajr", Prayer.SUNRISE to "syuruk", Prayer.DHUHR to "dhuhr",
                Prayer.ASR to "asr", Prayer.MAGHRIB to "maghrib", Prayer.ISHA to "isha")
            val row = values.mapNotNull { (p, k) -> r.string(k)?.let(::hhmm)?.let { p.raw to if (p in AFTERNOON) afternoon(it) else it } }.toMap()
            if (row.size == 6) out[date] = row
        }
        return out
    }

    /** Asar, Maghrib and Isyak are never before noon: "06:28" there is a typing slip for 18:28. */
    private val AFTERNOON = setOf(Prayer.ASR, Prayer.MAGHRIB, Prayer.ISHA)
    private fun afternoon(t: String): String {
        val h = t.take(2).toInt()
        return if (h < 12) "${h + 12}${t.drop(2)}" else t
    }

    private val malayMonths = mapOf(
        "jan" to 1, "feb" to 2, "mac" to 3, "mar" to 3, "apr" to 4, "mei" to 5, "may" to 5, "jun" to 6, "jul" to 7,
        "ogos" to 8, "ogo" to 8, "aug" to 8, "sep" to 9, "okt" to 10, "oct" to 10, "nov" to 11, "dis" to 12, "dec" to 12,
    )

    fun jakimDate(s: String): String? {
        val parts = s.split("-")
        if (parts.size != 3) return null
        val d = parts[0].toIntOrNull() ?: return null
        val y = parts[2].toIntOrNull() ?: return null
        val m = malayMonths[parts[1].lowercase()] ?: return null
        return fmt("%04d-%02d-%02d", y, m, d)
    }

    /**
     * data.gov.sg: {"result":{"records":[{"Date":"2026-01-01","Subuh":"05:44","Syuruk":"07:08",
     * "Zohor":"13:10","Asar":"16:34","Maghrib":"19:11","Isyak":"20:25"},...]}}
     */
    fun parseMuis(text: String): OfficialTable {
        val root = json.parseToJsonElement(text).jsonObject
        val records = root["result"]?.jsonObject?.get("records")?.jsonArray
            ?: throw IllegalArgumentException("Not a data.gov.sg response")
        val columns = listOf(
            Prayer.FAJR to listOf("subuh"), Prayer.SUNRISE to listOf("syuruk"), Prayer.DHUHR to listOf("zohor", "zuhur"),
            Prayer.ASR to listOf("asar"), Prayer.MAGHRIB to listOf("maghrib"), Prayer.ISHA to listOf("isyak"),
        )
        val out = mutableMapOf<String, Map<String, String>>()
        for (el in records) {
            val record = el as? JsonObject ?: continue
            val lower = mutableMapOf<String, String>()
            for ((k, v) in record) {
                val s = (v as? JsonPrimitive)?.contentOrNull ?: continue
                lower.putIfAbsent(k.lowercase(), s)
            }
            val date = lower["date"]?.take(10) ?: continue
            val row = mutableMapOf<String, String>()
            for ((prayer, names) in columns) {
                val raw = names.firstNotNullOfOrNull { lower[it] } ?: continue
                var t = hhmm(raw) ?: continue
                // Guard against a 12-hour afternoon value ("1:10" for 13:10).
                val h = t.take(2).toInt()
                if (prayer != Prayer.FAJR && prayer != Prayer.SUNRISE && h < 11) {
                    t = fmt("%02d", h + 12) + t.drop(2)
                }
                row[prayer.raw] = t
            }
            if (row.size == 6) out[date] = row
        }
        return out
    }

    /** "06:06:00" / "6:06" → "06:06" */
    fun hhmm(s: String): String? {
        val p = s.trim().split(":")
        if (p.size < 2) return null
        val h = p[0].toIntOrNull() ?: return null
        val m = p[1].toIntOrNull() ?: return null
        if (h !in 0..23 || m !in 0..59) return null
        return fmt("%02d:%02d", h, m)
    }

    /**
     * {"data":{"jadwal":[{"date":"2026-10-01","subuh":"04:23","terbit":"05:35","dzuhur":"11:46",
     * "ashar":"14:51","maghrib":"17:50","isya":"18:59",...}]}}
     */
    fun parseKemenag(text: String): OfficialTable {
        val root = json.parseToJsonElement(text).jsonObject
        val rows = root["data"]?.jsonObject?.get("jadwal")?.jsonArray
            ?: throw IllegalArgumentException("Not a Kemenag schedule")
        val out = mutableMapOf<String, Map<String, String>>()
        for (el in rows) {
            val r = el as? JsonObject ?: continue
            val date = r.string("date") ?: continue
            val values = mapOf(Prayer.FAJR to "subuh", Prayer.SUNRISE to "terbit", Prayer.DHUHR to "dzuhur",
                Prayer.ASR to "ashar", Prayer.MAGHRIB to "maghrib", Prayer.ISHA to "isya")
            val row = values.mapNotNull { (p, k) -> r.string(k)?.let(::hhmm)?.let { p.raw to it } }.toMap()
            if (row.size == 6) out[date.take(10)] = row
        }
        return out
    }

    /** The Kemenag city list: [(id, "KOTA BANDUNG")]. */
    fun parseKemenagCities(text: String): List<Pair<String, String>> {
        val root = json.parseToJsonElement(text).jsonObject
        return root["data"]?.jsonArray?.mapNotNull { el ->
            val o = el as? JsonObject ?: return@mapNotNull null
            val id = o.string("id") ?: return@mapNotNull null
            val name = o.string("lokasi") ?: return@mapNotNull null
            id to name
        } ?: emptyList()
    }

    enum class RegencyKind { CITY, REGENCY, UNKNOWN }
    data class RegencyKey(val core: String, val kind: RegencyKind)

    /**
     * "Kota Bandung" / "Bandung City" / "KOTA BANDUNG" → ("BANDUNG", CITY);
     * "Kabupaten Bogor" / "Bogor Regency" / "KAB. BOGOR" → ("BOGOR", REGENCY).
     */
    fun kemenagCore(name: String): RegencyKey {
        val folded = Normalizer.normalize(name, Normalizer.Form.NFD).replace(Regex("\\p{M}+"), "")
        val upper = folded.uppercase().replace(".", " ")
        val tokens = upper.split(Regex("[^\\p{L}\\p{N}]+")).filter { it.isNotEmpty() }.toMutableList()
        var kind = RegencyKind.UNKNOWN
        if (tokens.firstOrNull() == "KOTA" || tokens.lastOrNull() == "CITY") kind = RegencyKind.CITY
        if ((tokens.firstOrNull() ?: "") in setOf("KAB", "KABUPATEN") || tokens.lastOrNull() == "REGENCY") kind = RegencyKind.REGENCY
        val filler = setOf("KOTA", "KAB", "KABUPATEN", "ADMINISTRASI", "ADM", "REGENCY", "CITY", "OF")
        tokens.removeAll { it in filler }
        return RegencyKey(tokens.joinToString(" "), kind)
    }

    /** Best Kemenag id for the given place names (most specific first). */
    fun matchKemenagCity(names: List<String>, list: List<Pair<String, String>>): String? {
        val entries = list.map { it.first to kemenagCore(it.second) }
        for (name in names) {
            val want = kemenagCore(name)
            if (want.core.isEmpty()) continue
            val exact = entries.filter { it.second.core == want.core }
            val hit = exact.firstOrNull { it.second.kind == want.kind }
                ?: exact.firstOrNull { it.second.kind == RegencyKind.CITY }
                ?: exact.firstOrNull()
            if (hit != null) return hit.first
            // "Jakarta Selatan" / "South Jakarta" → KOTA JAKARTA: whole-word containment, longest wins.
            val words = want.core.split(" ").toSet()
            val partial = entries.filter { e ->
                val w = e.second.core.split(" ").filter { it.isNotEmpty() }
                w.isNotEmpty() && words.containsAll(w)
            }
            val best = partial.maxWithOrNull(compareBy<Pair<String, RegencyKey>>({ it.second.core.length },
                { if (it.second.kind == RegencyKind.CITY) 1 else 0 }))
            if (best != null) return best.first
        }
        return null
    }
}

/**
 * The pages of the authorities whose method the app uses where it has no
 * official table. Each was read by hand Dec 2026. Iran, Jordan and Kuwait are
 * left out: their pages would not load or show no times.
 */
data class AuthorityPage(val url: String, val name: String, val site: String, val pickCity: Boolean) {
    companion object {
        fun forCountry(code: String?): AuthorityPage? = code?.let { PAGES[it.uppercase()] }

        private val PAGES = mapOf(
        "SA" to AuthorityPage("https://ummulqura.org.sa/en/prayer-times", "Umm al-Qura Calendar", "ummulqura.org.sa", pickCity = true),
        "AE" to AuthorityPage("https://www.awqaf.gov.ae/prayer-times", "UAE Awqaf", "awqaf.gov.ae", pickCity = true),
        "QA" to AuthorityPage("https://www.islam.gov.qa/", "Qatar Awqaf", "islam.gov.qa", pickCity = false),
        "EG" to AuthorityPage("https://www.esa.gov.eg/praytimes.aspx", "Egyptian Survey Authority", "esa.gov.eg", pickCity = true),
        "TR" to AuthorityPage("https://namazvakitleri.diyanet.gov.tr/en-US", "Diyanet", "namazvakitleri.diyanet.gov.tr", pickCity = true),
        "MA" to AuthorityPage("https://www.habous.gov.ma/", "Moroccan Ministry of Habous", "habous.gov.ma", pickCity = true),
        "DZ" to AuthorityPage("https://marw.gov.dz/%D9%85%D9%82%D8%A7%D9%84%D8%A7%D8%AA-%D9%88%D8%AF%D8%B1%D8%A7%D8%B3%D8%A7%D8%AA/%D9%85%D9%88%D8%A7%D9%82%D9%8A%D8%AA-%D8%A7%D9%84%D8%B5%D9%84%D8%A7%D8%A9", "Algerian Ministry of Religious Affairs", "marw.gov.dz", pickCity = true),
        "TN" to AuthorityPage("https://www.affaires-religieuses.tn/", "Tunisian Ministry of Religious Affairs", "affaires-religieuses.tn", pickCity = true),
        "ZA" to AuthorityPage("https://mjc.org.za/salaah-times/", "Muslim Judicial Council", "mjc.org.za", pickCity = false),
        "FR" to AuthorityPage("https://www.grandemosqueedeparis.fr/horaire-des-prieres-paris", "Grande Mosquée de Paris", "grandemosqueedeparis.fr", pickCity = false),
        "BA" to AuthorityPage("https://islamskazajednica.ba/vaktija", "Islamic Community of Bosnia", "islamskazajednica.ba", pickCity = true),
        "RU" to AuthorityPage("https://dumrf.ru/", "DUM RF", "dumrf.ru", pickCity = false),
        "KZ" to AuthorityPage("https://namaz.muftyat.kz/ru/", "QMDB", "namaz.muftyat.kz", pickCity = true),
        "AL" to AuthorityPage("https://www.kmsh.al/al", "KMSH", "kmsh.al", pickCity = false),
        "KG" to AuthorityPage("https://muftiyat.kg/ru/", "Muftiyat of Kyrgyzstan", "muftiyat.kg", pickCity = true),
        )
    }
}
