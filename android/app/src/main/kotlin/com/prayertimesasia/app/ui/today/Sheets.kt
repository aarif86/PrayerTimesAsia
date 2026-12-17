package com.prayertimesasia.app.ui.today

import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountBalance
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Functions
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.MyLocation
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Language
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.VerifiedUser
import androidx.compose.material.icons.filled.WbSunny
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.quietClick
import com.prayertimesasia.app.ui.theme.LocalSkyScheme
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.theme.tint
import com.prayertimesasia.core.AsrSchool
import com.prayertimesasia.core.AuthorityPage
import com.prayertimesasia.core.CalendarAnnouncement
import com.prayertimesasia.core.CalendarSanad
import com.prayertimesasia.core.Nudge
import com.prayertimesasia.core.Place
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.PrayerDay
import com.prayertimesasia.core.Resolver
import com.prayertimesasia.core.TimeKind
import com.prayertimesasia.core.TimesSource
import com.prayertimesasia.core.SourceGrade
import kotlinx.coroutines.delay
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.R

val SourceGrade.icon: ImageVector
    get() = when (this) {
        SourceGrade.OFFICIAL -> Icons.Filled.VerifiedUser
        SourceGrade.MASJID -> Icons.Filled.AccountBalance
        SourceGrade.COMMUNITY -> Icons.Filled.People
        SourceGrade.CALCULATED -> Icons.Filled.Functions
        SourceGrade.FALAK -> Icons.Filled.WbSunny
    }

/** The plain source line: "Times from JAKIM, 2026 timetable · Grade A, Official". Same words as the web and iPhone apps. */
@Composable
fun sourceLineText(r: Resolver, d: PrayerDay): String {
    val authority = when (d.grade) {
        SourceGrade.OFFICIAL -> r.officialSource?.authority ?: r.method.shortName
        SourceGrade.MASJID, SourceGrade.COMMUNITY -> d.mosqueName ?: r.method.shortName
        else -> r.method.shortName
    }
    val base = when (r.timeKind(d)) {
        TimeKind.PUBLISHED -> tr(R.string.source_line_published, "authority" to authority, "year" to d.year)
        TimeKind.MASJID -> tr(R.string.source_line_masjid, "authority" to authority)
        TimeKind.CALCULATED -> tr(R.string.source_line_worked, "authority" to r.method.name)
        else -> tr(R.string.source_line_worked, "authority" to authority)
    }
    val missing = missingTableAuthority(r, d)
    if (missing != null) return "$base · ${tr(R.string.source_noTable, "authority" to missing)}"
    if (d.grade == SourceGrade.CALCULATED) return "$base · ${tr(R.string.source_notChecked)}"
    return "$base · ${tr(R.string.source_gradeWord, "grade" to d.grade.code, "name" to gradeName(d.grade))}"
}

/**
 * The authority whose published timetable doesn't cover this day yet (not published,
 * or not downloaded), so the day is worked out with its method. Null otherwise.
 */
fun missingTableAuthority(r: Resolver, d: PrayerDay): String? =
    if (d.grade == SourceGrade.CALCULATED) r.officialSource?.authority else null

/** The grade's title in the app's words: Official, Masjid confirmed, Community verified, Calculated, Falak (observed). */
@Composable
fun gradeName(g: SourceGrade): String = tr(when (g) {
    SourceGrade.OFFICIAL -> R.string.source_gradeA
    SourceGrade.MASJID -> R.string.source_gradeB
    SourceGrade.COMMUNITY -> R.string.source_gradeC
    SourceGrade.CALCULATED -> R.string.source_gradeD
    SourceGrade.FALAK -> R.string.source_gradeF
})

/** "Maghrib +2 min, set by you" for each prayer the person moved. */
@Composable
fun nudgeNotes(r: Resolver, d: PrayerDay): List<String> =
    Nudge.prayers.mapNotNull { p ->
        val m = d.nudged[p] ?: return@mapNotNull null
        tr(R.string.nudge_line, "name" to p.name(r.naming), "n" to Nudge.label(m))
    }

/** The plain label for a kind of time, from the app words. */
@Composable
fun timeKindTitle(k: TimeKind): String = tr(when (k) {
    TimeKind.PUBLISHED -> R.string.source_kindPublished
    TimeKind.FORMULA -> R.string.source_kindFormula
    TimeKind.MASJID -> R.string.source_kindMasjid
    TimeKind.CALCULATED -> R.string.source_kindCalculated
})

@Composable
fun timeKindExplanation(k: TimeKind): String = tr(when (k) {
    TimeKind.PUBLISHED -> R.string.source_kindExplainPublished
    TimeKind.FORMULA -> R.string.source_kindExplainFormula
    TimeKind.MASJID -> R.string.source_kindExplainMasjid
    TimeKind.CALCULATED -> R.string.source_kindExplainCalculated
})

/** "Every time has a source. We show it." - "Published timetable · MUIS ⓘ" */
@Composable
fun SourceBadge(state: AppState, day: PrayerDay, compact: Boolean = true, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val r = state.resolver
    val kind = timeKindTitle(r.timeKind(day))
    val short = when (day.grade) {
        SourceGrade.OFFICIAL -> "$kind · ${r.officialSource?.authority ?: r.method.shortName}"
        SourceGrade.MASJID, SourceGrade.COMMUNITY -> day.mosqueName ?: kind
        else -> "$kind · ${r.method.shortName}"
    }
    val full = "$kind · ${day.officialSource ?: "${r.method.shortName} method"}"
    Row(
        modifier
            .clip(CircleShape)
            .background(Palette.primary.copy(alpha = if (compact) 0.1f else 0.12f), CircleShape)
            .clickable(onClick = onClick)
            .semantics { contentDescription = "Source: grade ${day.grade.code}, $full" }
            .padding(horizontal = if (compact) 9.dp else 12.dp, vertical = if (compact) 5.dp else 9.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Box(Modifier.size(if (compact) 18.dp else 20.dp).clip(CircleShape).background(day.grade.tint.copy(alpha = 0.9f)),
            contentAlignment = Alignment.Center) {
            Text(day.grade.code, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, color = Color.Black.copy(alpha = 0.8f))
        }
        Text(if (compact) short else full, style = if (compact) Txt.captionSemibold else Txt.footnoteSemibold,
            color = Palette.primary, maxLines = 1, modifier = if (compact) Modifier else Modifier.weight(1f, fill = false))
        Icon(Icons.Outlined.Info, null, Modifier.size(if (compact) 12.dp else 15.dp), tint = Palette.primary.copy(alpha = 0.7f))
    }
}

/** A bottom sheet with the app's own colours. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AppSheet(onDismiss: () -> Unit, content: @Composable () -> Unit) {
    val dark = LocalSkyScheme.current.dark
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = if (dark) Color(0xFF15182E) else Color(0xFFF5F5F9),
        contentColor = if (dark) Color.White else Color(0xFF111114),
    ) { content() }
}

@Composable
fun SectionHeader(text: String) {
    Text(text.uppercase(), style = Txt.captionSemibold.copy(letterSpacing = 0.5.sp), color = Palette.secondary,
        modifier = Modifier.padding(top = 18.dp, bottom = 6.dp))
}

/** Where today's times come from, the grades, and how to help verify them. */
@Composable
fun SanadSheetContent(state: AppState, day: PrayerDay) {
    val r = state.resolver
    val uri = LocalUriHandler.current
    val detail = when (day.grade) {
        SourceGrade.OFFICIAL -> if (day.officialSource != null) "Downloaded once a year from the authority and kept on your phone, so it works offline."
        else r.sourceSummary
        SourceGrade.MASJID, SourceGrade.COMMUNITY -> r.nearbyMosque?.method?.note ?: day.grade.explanation
        else -> r.sourceSummary
    }
    // Only when today's times really are the authority's table, not a masjid's.
    val page = r.officialSource?.takeIf { day.grade == SourceGrade.OFFICIAL && day.officialSource == it.label }?.page
    // Where the app works the times out with a named authority's own method, link that authority to compare.
    val methodPage = if (page == null && day.grade == SourceGrade.CALCULATED && r.profile.source == TimesSource.AUTHORITY &&
        r.method.id == r.profile.methodId) AuthorityPage.forCountry(r.profile.code) else null
    LazyColumn(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter)) {
        item {
            Text(tr(R.string.source_title), style = Txt.headline, color = Palette.primary, modifier = Modifier.fillMaxWidth().padding(bottom = 4.dp))
            SectionHeader("Where today's times come from")
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Icon(day.grade.icon, null, Modifier.size(28.dp), tint = day.grade.tint)
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(timeKindTitle(r.timeKind(day)), style = Txt.headline, color = Palette.primary)
                    Text(day.officialSource ?: r.method.name, style = Txt.subheadline, color = Palette.primary)
                    Text(timeKindExplanation(r.timeKind(day)), style = Txt.footnote, color = Palette.secondary)
                    Text(detail, style = Txt.footnote, color = Palette.secondary)
                    val missing = missingTableAuthority(r, day)
                    Text(if (missing != null) tr(R.string.source_noTableDetail, "authority" to missing) else "Grade ${day.grade.code} · ${day.grade.title}",
                        style = Txt.footnote, color = Palette.secondary)
                    Text(tr(R.string.settings_followAuthority), style = Txt.footnote, color = Palette.secondary)
                    if (r.selangorNotice(day.time(Prayer.DHUHR))) {
                        Text(tr(R.string.source_selangor2027), style = Txt.footnoteSemibold, color = Palette.primary)
                    }
                }
            }
            val link: Triple<String, String, String>? = if (page != null) {
                val opens = page.zone?.let { tr(R.string.source_officialOpensZone, "site" to page.site, "zone" to it) }
                    ?: page.area?.let { tr(R.string.source_officialOpensArea, "site" to page.site, "area" to it) }
                    ?: tr(R.string.source_officialOpens, "site" to page.site)
                Triple(page.url, tr(R.string.source_officialLink, "name" to page.name), opens)
            } else methodPage?.let {
                Triple(it.url, tr(R.string.source_methodLink, "name" to it.name),
                    tr(if (it.pickCity) R.string.source_methodOpensCity else R.string.source_methodOpens, "site" to it.site))
            }
            if (link != null) {
                // Opens in the phone's browser, so the authority's page is never inside our app.
                Row(Modifier.fillMaxWidth().padding(top = 12.dp).clickable { runCatching { uri.openUri(link.first) } },
                    horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Icon(Icons.Filled.Language, null, Modifier.size(28.dp), tint = Palette.accent)
                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(link.second, style = Txt.subheadlineSemibold, color = Palette.accentText)
                        Text(link.third, style = Txt.footnote, color = Palette.secondary)
                    }
                }
            }
        }
        if (day.alternateSource != null && day.alternate.isNotEmpty()) {
            item {
                SectionHeader("${day.officialSource ?: "Official"} · ${day.alternateSource}")
                Prayer.obligatory.filter { day.alternate[it] != null }.forEach { p ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                        Text(r.prayerName(p, day.time(Prayer.DHUHR)), style = Txt.body, color = Palette.primary, modifier = Modifier.weight(1f))
                        Text("${r.formatted(day.time(p))} · ${r.formatted(day.alternate.getValue(p))}", style = Txt.body, color = Palette.secondary)
                    }
                }
                Text("These two sources differ by more than 2 minutes. We show both rather than silently pick one; follow your local masjid's practice.",
                    style = Txt.footnote, color = Palette.secondary)
            }
        }
        if (day.mosqueName != null && day.jamaah.isNotEmpty()) {
            item {
                SectionHeader("Jamaah at ${day.mosqueName}")
                Prayer.obligatory.filter { day.jamaah[it] != null }.forEach { p ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                        Text(r.prayerName(p, day.time(Prayer.DHUHR)), style = Txt.body, color = Palette.primary, modifier = Modifier.weight(1f))
                        Text(r.formatted(day.jamaah.getValue(p)), style = Txt.body, color = Palette.secondary)
                    }
                }
                Text("Prayer time begins at the times on the Prayer screen; these are when the congregation prays.",
                    style = Txt.footnote, color = Palette.secondary)
            }
        }
        item {
            SectionHeader("The grades")
            listOf(SourceGrade.OFFICIAL, SourceGrade.MASJID, SourceGrade.COMMUNITY, SourceGrade.CALCULATED, SourceGrade.FALAK).forEach { g ->
                Row(Modifier.padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Box(Modifier.size(22.dp).clip(CircleShape).background(g.tint), contentAlignment = Alignment.Center) {
                        Text(g.code, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Color.Black.copy(alpha = 0.8f))
                    }
                    Column {
                        Text(g.title, style = Txt.subheadlineSemibold, color = Palette.primary)
                        Text(g.explanation, style = Txt.footnote, color = Palette.secondary)
                    }
                }
            }
        }
        item {
            SectionHeader("Help verify times here")
            Text(tr(R.string.verify_sendAll),
                style = Txt.subheadline, color = Palette.primary)
            Text(tr(R.string.verify_howTo), style = Txt.subheadlineSemibold, color = Palette.accentText,
                modifier = Modifier.padding(vertical = 10.dp).clickable {
                    runCatching { uri.openUri("https://prayertimes.asia/verify.html") }
                })
            Text("Submissions are checked by a person before they change anyone's times, and shared openly under CC-BY 4.0.",
                style = Txt.footnote, color = Palette.secondary)
            Spacer(Modifier.height(32.dp))
        }
    }
}

/** Ramadan, Eid and the new year with a source for every date. */
@Composable
fun CalendarSheetContent(state: AppState, onShowDay: ((Int) -> Unit)? = null) {
    val r = state.resolver
    val uri = LocalUriHandler.current
    val mine = r.communityAuthority
    var picking by remember { mutableStateOf(false) }
    val fmt = DateTimeFormatter.ofPattern("EEE d MMM yyyy", Locale.ENGLISH)
    LaunchedEffect(Unit) { if (state.sideEffects) state.directories.refreshIfStale() }
    LazyColumn(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter)) {
        item {
            Text(tr(R.string.calendar_title), style = Txt.headline, color = Palette.primary)
            HijriMonthCard(state, onShowDay)
            SectionHeader("My community follows")
            Row(Modifier.fillMaxWidth().clickable { picking = !picking }.padding(vertical = 8.dp)) {
                Text(if (state.prefs.communityAuthority == null) "Automatic · ${mine?.let(CalendarSanad::authorityName) ?: "none"}"
                    else CalendarSanad.authorityName(state.prefs.communityAuthority!!),
                    style = Txt.body, color = Palette.accent)
            }
            if (picking) {
                (listOf<String?>(null) + CalendarSanad.authorities.map { it.id }).forEach { id ->
                    Row(Modifier.fillMaxWidth().clickable { state.update { it.copy(communityAuthority = id) }; picking = false }.padding(vertical = 8.dp)) {
                        Text(id?.let(CalendarSanad::authorityName) ?: "Automatic", style = Txt.body, color = Palette.primary, modifier = Modifier.weight(1f))
                        if (state.prefs.communityAuthority == id) Icon(Icons.Filled.Check, null, tint = Palette.accent)
                    }
                }
            }
            Text(tr(R.string.calendar_explain),
                style = Txt.footnote, color = Palette.secondary)
        }
        items(CalendarSanad.upcoming(state.now, r.zone)) { item ->
            SectionHeader("${item.event.title(r.appLang)} ${item.hijriYear} AH")
            CalendarSanad.expected(item.event, item.hijriYear)?.let {
                CalendarRow("Expected", it.format(fmt), "Astronomical estimate (Umm al-Qura calendar). Local dates may differ by a day.", null, false)
            }
            val entries = state.directories.calendar.announcements(item.event, item.hijriYear)
                .sortedWith(compareBy({ if (it.authority == mine) 0 else 1 }, { it.authority }))
            entries.forEach { a ->
                a.gregorian?.let { d ->
                    CalendarRow(CalendarSanad.authorityName(a.authority), d.format(fmt), a.basisLabel, a.status, a.authority == mine,
                        a.sourceUrl?.let { url -> { runCatching { uri.openUri(url) }; Unit } })
                }
            }
            if (mine != null && entries.none { it.authority == mine && it.status == CalendarAnnouncement.Status.ANNOUNCED }) {
                Text("${CalendarSanad.authorityName(mine)} hasn't announced yet. It usually does the evening before; this page updates within a few hours.",
                    style = Txt.footnote, color = Palette.secondary)
            }
        }
        item {
            Text("Every date shows who set it and how: moon sighting, calculation, or following another authority. Dates are shared openly under CC-BY 4.0.",
                style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(top = 18.dp))
            Spacer(Modifier.height(32.dp))
        }
    }
}

@Composable
private fun CalendarRow(title: String, date: String, detail: String, status: CalendarAnnouncement.Status?, highlight: Boolean, link: (() -> Unit)? = null) {
    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
        Column(Modifier.weight(1f)) {
            Text(title, style = if (highlight) Txt.subheadlineSemibold.copy(fontWeight = FontWeight.Bold) else Txt.subheadlineSemibold, color = Palette.primary)
            Text(detail, style = Txt.caption, color = Palette.secondary)
            if (link != null) Text(tr(R.string.source_title), style = Txt.caption, color = Palette.accentText, modifier = Modifier.clickable { link() })
        }
        Column(horizontalAlignment = Alignment.End) {
            Text(date, style = Txt.subheadlineSemibold, color = Palette.primary)
            Text(
                when (status) { CalendarAnnouncement.Status.ANNOUNCED -> "Announced"; CalendarAnnouncement.Status.EXPECTED -> "Expected"; null -> "Estimate" },
                fontSize = 11.sp, fontWeight = FontWeight.ExtraBold,
                color = if (status == CalendarAnnouncement.Status.ANNOUNCED) SourceGrade.OFFICIAL.tint else Palette.secondary,
            )
        }
    }
}

/** Current location, saved places and search (built-in cities worldwide, then the phone's geocoder). */
@Composable
fun PlacesSheetContent(state: AppState, forHome: Boolean = false, onPickPlace: ((Place) -> Unit)? = null, onDone: () -> Unit) {
    // Home: the picked place becomes home. onPickPlace: the place only goes to the caller (the flight planner's destination).
    // Otherwise it is where times are shown.
    val pick: (Place) -> Unit = { place ->
        if (onPickPlace != null) onPickPlace(place) else if (forHome) state.setHome(place) else state.choose(place)
        onDone()
    }
    var query by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<Place>>(emptyList()) }
    LaunchedEffect(query) {
        if (query.isBlank()) { results = emptyList(); return@LaunchedEffect }
        delay(250)
        results = state.location.search(query)
    }
    Column(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter)) {
        Text(if (onPickPlace != null) tr(R.string.flight_chooseTo) else if (forHome) "Where is home?" else "Location", style = Txt.headline, color = Palette.primary)
        Spacer(Modifier.height(10.dp))
        OutlinedTextField(
            value = query, onValueChange = { query = it }, singleLine = true,
            leadingIcon = { Icon(Icons.Filled.Search, null) },
            placeholder = { Text(tr(R.string.phone_cityOrPlace)) },
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
            colors = OutlinedTextFieldDefaults.colors(focusedTextColor = Palette.primary, unfocusedTextColor = Palette.primary,
                focusedBorderColor = Palette.accent, cursorColor = Palette.accent),
            modifier = Modifier.fillMaxWidth(),
        )
        LazyColumn(Modifier.fillMaxWidth()) {
            if (query.isBlank() && onPickPlace != null) {
                item { Text(tr(R.string.flight_searchHint), style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(vertical = 16.dp)) }
            } else if (query.isBlank() && forHome) {
                (state.gpsPlace ?: state.resolver.activePlace)?.let { here ->
                    item {
                        Row(Modifier.fillMaxWidth().clickable { pick(here) }.padding(vertical = 14.dp),
                            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Icon(Icons.Filled.MyLocation, null, tint = Palette.accent)
                            Column(Modifier.weight(1f)) {
                                Text(tr(R.string.places_whereNow), style = Txt.body, color = Palette.primary)
                                Text(here.name + (here.countryName?.let { ", $it" } ?: ""), style = Txt.caption, color = Palette.secondary)
                            }
                        }
                        HorizontalDivider(color = Palette.primary.copy(alpha = 0.1f))
                    }
                }
                val saved = state.prefs.savedPlaces.filter { it.name != "Current location" }
                if (saved.isNotEmpty()) {
                    item { SectionHeader("Saved places") }
                    items(saved, key = { it.id }) { place ->
                        PlaceRow(place, selected = state.prefs.home?.isNear(place) == true, onRemove = null) { pick(place) }
                    }
                }
                item {
                    Text(tr(R.string.places_homeHelp),
                        style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(vertical = 16.dp))
                }
            } else if (query.isBlank()) {
                item {
                    Row(Modifier.fillMaxWidth().clickable { state.useGPS(); onDone() }.padding(vertical = 14.dp),
                        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Icon(Icons.Filled.MyLocation, null, tint = Palette.accent)
                        Column(Modifier.weight(1f)) {
                            Text(tr(R.string.places_current), style = Txt.body, color = Palette.primary)
                            state.gpsPlace?.let { Text(it.name, style = Txt.caption, color = Palette.secondary) }
                        }
                        if (state.prefs.useGPS) Text(tr(R.string.common_on), style = Txt.subheadline, color = Palette.secondary)
                    }
                    HorizontalDivider(color = Palette.primary.copy(alpha = 0.1f))
                    // Checking the location again belongs with the current location, not with the nearest cities.
                    if (state.location.hasPermission) {
                        Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable { state.recheckLocation() }.padding(vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            Icon(Icons.Filled.Refresh, null, tint = Palette.accent)
                            Text(tr(R.string.places_checkAgain), style = Txt.body, color = Palette.primary)
                        }
                        HorizontalDivider(color = Palette.primary.copy(alpha = 0.1f))
                    }
                }
                item { HomeAndTravelCard(state) }
                if (state.location.hasPermission) {
                    state.gpsPlace?.let { here ->
                        item { SectionHeader(tr(R.string.places_nearby)) }
                        items(com.prayertimesasia.core.Cities.all
                            .map { it to com.prayertimesasia.core.Geo.distanceKm(here.coordinates, com.prayertimesasia.core.Coordinates(it.lat, it.lng)) }
                            .sortedBy { it.second }.take(3), key = { it.first.name + it.first.country }) { (city, km) ->
                            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                Box(Modifier.weight(1f)) { PlaceRow(city.place(), selected = false, onRemove = null) { pick(city.place()) } }
                                Text(tr(R.string.places_kmAway, "km" to maxOf(1, Math.round(km).toInt())), style = Txt.caption, color = Palette.secondary)
                            }
                        }
                    }
                }
                if (!state.prefs.useGPS) {
                    item {
                        Text(tr(R.string.places_autoOff), style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(top = 12.dp))
                        Text(tr(R.string.places_autoOffSwitch), style = Txt.subheadlineSemibold, color = Palette.accentText,
                            modifier = Modifier.heightIn(min = 48.dp).clickable { state.useGPS(); onDone() }.padding(vertical = 14.dp))
                    }
                }
                if (state.prefs.savedPlaces.isNotEmpty()) {
                    item { SectionHeader("Saved places") }
                    items(state.prefs.savedPlaces, key = { it.id }) { place ->
                        PlaceRow(place, selected = !state.prefs.useGPS && state.prefs.manualPlace?.isNear(place) == true,
                            onRemove = { state.update { p -> p.copy(savedPlaces = p.savedPlaces.filter { it.id != place.id }) } }) {
                            state.choose(place); onDone()
                        }
                    }
                }
                item {
                    Text(tr(R.string.phone_searchCity),
                        style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(vertical = 16.dp))
                }
            } else {
                items(results, key = { it.id }) { place -> PlaceRow(place, false, null) { pick(place) } }
            }
            item { Spacer(Modifier.height(40.dp)) }
        }
    }
}

/** Home and Musafir mode, right in the Location sheet so they are not buried in Settings. */
@Composable
private fun HomeAndTravelCard(state: AppState) {
    var pickingHome by remember { mutableStateOf(false) }
    val home = state.prefs.home
    val status = state.resolver.musafirStatus(state.now)
    val check = status?.let { com.prayertimesasia.core.Musafir.distanceCheck(it, state.resolver.musafirRules) }
    if (pickingHome) AppSheet(onDismiss = { pickingHome = false }) { PlacesSheetContent(state, forHome = true) { pickingHome = false } }
    Column(Modifier.fillMaxWidth()) {
        SectionHeader(tr(R.string.home_homeAndTravel))
        Row(Modifier.fillMaxWidth().heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Icon(Icons.Filled.Home, null, tint = Palette.accent)
            Column(Modifier.weight(1f)) {
                Text(tr(R.string.journey_home), style = Txt.body, color = Palette.primary)
                Text(home?.let { "${it.profile.flag} ${it.name}" } ?: tr(R.string.settings_notSet), style = Txt.caption, color = Palette.secondary)
            }
            Text(if (home == null) tr(R.string.journey_setHomeButton) else tr(R.string.journey_changeHome),
                style = Txt.subheadlineSemibold, color = Palette.accentText,
                modifier = Modifier.heightIn(min = 48.dp).clickable { pickingHome = true }.padding(horizontal = 8.dp, vertical = 14.dp))
        }
        if (home != null && !state.prefs.homeConfirmed) {
            Box(Modifier.padding(vertical = 6.dp)) { com.prayertimesasia.app.ui.journey.HomeQuestionCard(state) }
        }
        HorizontalDivider(color = Palette.primary.copy(alpha = 0.1f))
        Row(Modifier.fillMaxWidth().heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Column(Modifier.weight(1f)) {
                Text(tr(R.string.settings_musafirMode), style = Txt.body, color = Palette.primary)
                Text(tr(R.string.settings_musafirModeSub), style = Txt.caption, color = Palette.secondary)
            }
            androidx.compose.material3.Switch(
                checked = state.prefs.musafirEnabled && home != null,
                enabled = home != null,
                onCheckedChange = { on -> state.update { it.copy(musafirEnabled = on) } },
                colors = androidx.compose.material3.SwitchDefaults.colors(checkedTrackColor = Palette.accent, checkedThumbColor = Color.White),
            )
        }
        if (home == null) {
            Text(tr(R.string.home_needHome), style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(bottom = 8.dp))
        } else {
            check?.let { Text(it.second, style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(bottom = 8.dp)) }
            Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable { state.showJourney = true },
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(tr(R.string.home_planEach), style = Txt.body, color = Palette.primary, modifier = Modifier.weight(1f))
                Text("›", style = Txt.body, color = Palette.secondary)
            }
        }
        HorizontalDivider(color = Palette.primary.copy(alpha = 0.1f))
    }
}

@Composable
private fun PlaceRow(place: Place, selected: Boolean, onRemove: (() -> Unit)?, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(if (place.isInAsia) place.profile.flag else "🌏", fontSize = 22.sp)
        Column(Modifier.weight(1f)) {
            Text(place.name, style = Txt.body, color = Palette.primary)
            if (place.subtitle.isNotEmpty()) Text(place.subtitle, style = Txt.caption, color = Palette.secondary)
        }
        if (selected) Icon(Icons.Filled.Check, null, tint = Palette.accent)
        if (onRemove != null) {
            Text(tr(R.string.common_remove), style = Txt.caption, color = Palette.secondary, modifier = Modifier.quietClick(onRemove).padding(6.dp))
        }
    }
}

/** For the Hijri line: "14 Jamadilawal 1448". */
fun LocalDate.isToday(other: LocalDate) = this == other
