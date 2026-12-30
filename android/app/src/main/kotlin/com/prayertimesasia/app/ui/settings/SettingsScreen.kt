package com.prayertimesasia.app.ui.settings

import com.prayertimesasia.app.widget.WidgetUpdater
import com.prayertimesasia.app.widget.WidgetChoices
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.prayertimesasia.app.AppState
import com.prayertimesasia.core.Sunnah
import com.prayertimesasia.core.OpeningMove
import com.prayertimesasia.app.ui.theme.OpeningScreen
import com.prayertimesasia.app.ui.theme.Brand
import com.prayertimesasia.app.ui.today.nowLineText
import com.prayertimesasia.app.ui.today.NowLineChip
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.runtime.LaunchedEffect
import com.prayertimesasia.app.BuildConfig
import com.prayertimesasia.app.CalendarFile
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.AppWords
import com.prayertimesasia.app.ui.components.BrandIcons
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.components.LineIcons
import com.prayertimesasia.app.ui.components.tr
import com.prayertimesasia.app.ui.components.trCount
import com.prayertimesasia.app.ui.makers.MakersCard
import com.prayertimesasia.app.ui.makers.PICKS_NAME
import com.prayertimesasia.app.ui.theme.AppCard
import com.prayertimesasia.app.ui.theme.AppIcons
import com.prayertimesasia.app.ui.theme.LocalLook
import com.prayertimesasia.app.ui.theme.LocalSkyScheme
import com.prayertimesasia.app.ui.theme.Look
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.theme.display
import com.prayertimesasia.core.Appearance
import com.prayertimesasia.core.AsrSchool
import com.prayertimesasia.core.CalculationMethod
import com.prayertimesasia.core.CommunityCard
import com.prayertimesasia.core.FunMode
import com.prayertimesasia.core.FunLines
import com.prayertimesasia.core.Preferences
import com.prayertimesasia.core.ReminderMix
import com.prayertimesasia.core.AlertLines
import com.prayertimesasia.core.RamadanContent
import com.prayertimesasia.core.JakimZones
import com.prayertimesasia.core.Nudge
import com.prayertimesasia.core.NamingStyle
import com.prayertimesasia.core.Official
import com.prayertimesasia.core.Prayer
import com.prayertimesasia.core.SeasonPreview
import com.prayertimesasia.core.TodayStyle
import com.prayertimesasia.core.alertMode
import java.time.LocalDate

/**
 * Inside Settings the form parts (Section and the rows) take the look's colours and shapes,
 * as the web's `.v12st` does. Elsewhere (the Alerts sheet) they keep their own.
 */
internal val LocalLookForm = staticCompositionLocalOf { false }

/** Colour Bands main page: rows straight on the page, icons in the six band colours. */
private val LocalBandsMain = staticCompositionLocalOf { false }

/** Colour Bands main page icon colours, by group (odd or even, from 1) and row (from 0), as the web's nth-of-type rules. */
private val BAND_ICONS_ODD = listOf(0xFF3A6F63, 0xFF8A9A52, 0xFFAB8D3A, 0xFFCD7D38, 0xFFD3705C, 0xFFC9565D).map { Color(it) }
private val BAND_ICONS_EVEN = listOf(0xFFCD7D38, 0xFFD3705C, 0xFFC9565D, 0xFF3A6F63, 0xFF8A9A52, 0xFFAB8D3A).map { Color(it) }
private fun bandIcon(group: Int, row: Int) = (if (group % 2 == 1) BAND_ICONS_ODD else BAND_ICONS_EVEN)[row % 6]

/** The six Colour Bands stripe colours, left to right. */
private val STRIPE = listOf(0xFF3A6F63, 0xFF8A9A52, 0xFFAB8D3A, 0xFFCD7D38, 0xFFD3705C, 0xFFC9565D).map { Color(it) }

@Composable
fun SettingsScreen(
    state: AppState,
    openPlaces: () -> Unit,
    openWidgetPreview: () -> Unit,
    openCredits: () -> Unit,
    listState: LazyListState = rememberLazyListState(),
    openMoveOut: () -> Unit = {},
    openMoveIn: () -> Unit = {},
    openGuide: () -> Unit = {},
    openReview: () -> Unit = {},
    openNote: () -> Unit = {},
    openProblem: () -> Unit = {},
    openTime: () -> Unit = {},
    openTimeNote: () -> Unit = {},
) {
    // Apple style: a short main page of rows that show the current choice, and every
    // detail one tap deeper. Same groups as iOS SettingsView.swift and web ui/Settings.tsx.
    // The page behind (Living Sky, or the flat Bands and Gold page) comes from the root.
    var page by rememberSaveable { mutableStateOf<String?>(null) }
    var searching by rememberSaveable { mutableStateOf(false) }
    var query by rememberSaveable { mutableStateOf("") }
    BackHandler(enabled = page == null && searching) { searching = false; query = "" }
    BackHandler(enabled = page != null) {
        page = when (page) {
            "accuracy" -> "times"
            "helpfixReport" -> "noteProblem"
            "helpfixStored" -> "privacy"
            else -> null
        }
    }
    val settingsWord = tr(R.string.settings_title)
    CompositionLocalProvider(LocalLookForm provides true) {
        Box(Modifier.fillMaxSize()) {
            when (page) {
                "location" -> SettingsPage(tr(R.string.settings_location), settingsWord, { page = null }) { LocationPage(state, openPlaces) }
                "times" -> SettingsPage(tr(R.string.settings_prayerTimes), settingsWord, { page = null }) { PrayerTimesPage(state, openTimeNote) { page = "accuracy" } }
                "accuracy" -> SettingsPage(tr(R.string.settings_howAccurate), tr(R.string.settings_prayerTimes), { page = "times" }) { AccuracyPage() }
                "look" -> SettingsPage(tr(R.string.settings_textTime), settingsWord, { page = null }) { LookPage(state) }
                "language" -> SettingsPage(tr(R.string.settings_language), settingsWord, { page = null }) { LanguagePage(state) }
                "home" -> SettingsPage(tr(R.string.phone_settings_devicesRowWear), settingsWord, { page = null }) { HomeScreenPage(state, openWidgetPreview) }
                "ramadan" -> SettingsPage(tr(R.string.settings_ramadan), settingsWord, { page = null }) { RamadanPage(state) }
                "tracker" -> SettingsPage(tr(R.string.settings_trackerOn), settingsWord, { page = null }) { TrackerPage(state) }
                "hadith" -> SettingsPage(tr(R.string.settings_hadith), settingsWord, { page = null }) { HadithPage(state) }
                "fun" -> SettingsPage(tr(R.string.reminder_title), settingsWord, { page = null }) { FunPage(state) }
                "move" -> SettingsPage(tr(R.string.settings_movePhone), settingsWord, { page = null }) { MovePage(openMoveOut, openMoveIn) }
                "privacy" -> SettingsPage(tr(R.string.settings_privacyStored), settingsWord, { page = null }) { PrivacyPage(state) { page = "helpfixStored" } }
                "help" -> SettingsPage(tr(R.string.settings_helpQuestions), settingsWord, { page = null }) { HelpPage(state, openGuide) }
                "noteProblem" -> SettingsPage(tr(R.string.settings_sendNoteProblem), settingsWord, { page = null }) {
                    NoteProblemPage(openTime, openProblem, openNote) { page = "helpfixReport" }
                }
                "helpfixReport" -> SettingsPage(tr(R.string.helpfix_report_title), settingsWord, { page = "noteProblem" }) { ProblemReportPage(state) }
                "helpfixStored" -> SettingsPage(tr(R.string.helpfix_stored_title), settingsWord, { page = "privacy" }) { StoredDataPage(state) }
                "picks" -> SettingsPage(PICKS_NAME, settingsWord, { page = null }) { PicksPage(state) }
                "follow" -> SettingsPage(tr(R.string.settings_followUs), settingsWord, { page = null }) { FollowPage() }
                "about" -> SettingsPage(tr(R.string.settings_aboutCredits), settingsWord, { page = null }) { AboutPage(state, openCredits) }
                else -> if (searching) {
                    SettingsSearch(state, query, { query = it }, { searching = false; query = "" },
                        go = { page = it }, openPlaces = openPlaces)
                } else {
                    SettingsMain(state, listState, { page = it }, openReview, onSearch = { searching = true })
                }
            }
        }
    }
}

private object SettingsLinks {
    /** One link for iPhone and Android; the site sends each phone to its store. */
    const val APP_PAGE = "https://prayertimes.asia"
    const val FAQ = "https://prayertimes.asia/#faq"
    const val PRIVACY = "https://prayertimes.asia/privacy.html"
    const val TERMS = "https://prayertimes.asia/terms.html"
    const val JOIN = "https://prayertimes.asia/join?from=android-app"
    const val VERIFY = "https://prayertimes.asia/verify.html?from=android-app"
    const val NEW_LOOK = "https://prayertimes.asia/new-look.html"
    const val WHATS_NEW = "https://prayertimes.asia/whatsnew.html"
    const val PICKS_RULES = "https://prayertimes.asia/barakah-picks.html"
}

/** One of our accounts on the Follow us page. [handle] empty means the row says Message us. */
private class FollowLink(val brand: String, val name: String, val handle: String, val color: Color, val url: String)

/** Our accounts, in the order the Follow us page shows them. Same list as web Settings.tsx and iOS SettingsLinks. */
private val FOLLOW_LINKS = listOf(
    FollowLink("instagram", "Instagram", "@prayertimesasia", Color(0xFFE1306C), "https://www.instagram.com/prayertimesasia"),
    FollowLink("facebook", "Facebook", "Prayer Times Asia", Color(0xFF1877F2), "https://www.facebook.com/profile.php?id=61597134915436"),
    FollowLink("threads", "Threads", "@prayertimesasia", Color(0xFF000000), "https://www.threads.com/@prayertimesasia"),
    FollowLink("tiktok", "TikTok", "@prayertimesasia", Color(0xFF000000), "https://www.tiktok.com/@prayertimesasia"),
    FollowLink("youtube", "YouTube", "@PrayerTimesAsia", Color(0xFFFF0000), "https://www.youtube.com/@PrayerTimesAsia"),
    FollowLink("whatsapp", "WhatsApp", "", Color(0xFF25D366), "https://wa.me/message/TZGPNQR3MDUVF1"),
)

/** The look's name in the app's language (Side Dial and Day Dial show as Centre Dial, as on the web). */
@Composable
internal fun lookName(style: TodayStyle): String = when (style.look) {
    TodayStyle.SUN_PATH -> tr(R.string.style_sunPath)
    TodayStyle.BANDS -> tr(R.string.style_bands)
    TodayStyle.SIMPLE -> tr(R.string.style_simple)
    TodayStyle.GOLD -> tr(R.string.style_gold)
    else -> tr(R.string.style_centre)
}

/**
 * Top of Settings: Auto, Light or Dark, and the five looks as pictures of the top two thirds of the screen.
 * Settings, then a look: two taps. The full Look and feel page stays below.
 */
@Composable
private fun LookStrip(state: AppState) {
    val look = LocalLook.current
    val col = com.prayertimesasia.app.ui.today.pageColors()
    val p = state.prefs
    val dark = look.dark
    val chosen = p.todayStyle.look
    Column(Modifier.padding(top = 6.dp, bottom = 16.dp)) {
        // Big text: stack the title above the switch, so neither is squeezed or cut.
        val big = androidx.compose.ui.platform.LocalDensity.current.fontScale > 1.15f
        val title: @Composable (Modifier) -> Unit = { m ->
            Text(tr(R.string.settings_groupThemes), fontSize = 15.sp, fontWeight = FontWeight.Bold, color = look.c.tx2,
                modifier = m.semantics { heading() })
        }
        val switch: @Composable (Modifier) -> Unit = { m ->
            Box(m) {
                com.prayertimesasia.app.ui.today.Segmented(
                    listOf(Appearance.SYSTEM to tr(R.string.menu_auto), Appearance.LIGHT to tr(R.string.menu_light), Appearance.DARK to tr(R.string.menu_dark)),
                    p.appearance,
                ) { a -> state.update { it.copy(appearance = a) } }
            }
        }
        if (big) {
            Column(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter).padding(bottom = 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                title(Modifier.fillMaxWidth())
                switch(Modifier.fillMaxWidth())
            }
        } else {
            Row(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter).padding(bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                title(Modifier.weight(1f))
                switch(Modifier.width(190.dp))
            }
        }
        Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = Dims.gutter), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            TodayStyle.looks.forEach { style ->
                val on = style == chosen
                val name = lookName(style)
                val picture = when (style) {
                    TodayStyle.SUN_PATH -> if (dark) R.drawable.look_sunpath_dark else R.drawable.look_sunpath_light
                    TodayStyle.BANDS -> if (dark) R.drawable.look_bands_dark else R.drawable.look_bands_light
                    TodayStyle.SIMPLE -> if (dark) R.drawable.look_simple_dark else R.drawable.look_simple_light
                    TodayStyle.GOLD -> if (dark) R.drawable.look_gold_dark else R.drawable.look_gold_light
                    else -> if (dark) R.drawable.look_centre_dark else R.drawable.look_centre_light
                }
                val shape = RoundedCornerShape(14.dp)
                Column(Modifier.width(132.dp).clickable(role = Role.RadioButton) { state.update { it.copy(todayStyle = style) } }
                    .semantics(mergeDescendants = true) { selected = on; contentDescription = name }) {
                    Image(painterResource(picture), null, contentScale = androidx.compose.ui.layout.ContentScale.Crop,
                        modifier = Modifier.fillMaxWidth().aspectRatio(390f / 560f).clip(shape)
                            .border(3.dp, if (on) col.accent else Color.Transparent, shape))
                    Text(name, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = look.c.tx,
                        modifier = Modifier.padding(start = 3.dp, top = 5.dp))
                }
            }
        }
    }
}

private val versionText get() = "${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})"

@Composable
private fun SettingsMain(state: AppState, listState: LazyListState, go: (String) -> Unit, openReview: () -> Unit, onSearch: () -> Unit = {}) {
    val r = state.resolver
    val p = state.prefs
    val context = LocalContext.current
    val look = LocalLook.current
    val notify = Prayer.all.count { p.alertMode(it) == com.prayertimesasia.core.AlertMode.NOTIFY }
    val alarm = Prayer.all.count { p.alertMode(it) == com.prayertimesasia.core.AlertMode.ALARM }
    val alerts = if (notify + alarm == 0) tr(R.string.settings_nothingOn) else listOfNotNull(
        if (notify > 0) tr(R.string.settings_nNotify, "n" to notify) else null,
        if (alarm > 0) trCount(R.string.settings_nAlarms, R.string.settings_nAlarms_one, alarm) else null,
    ).joinToString(", ")
    val language = AppWords.LANGUAGES.firstOrNull { it.first == AppWords.picked(context) }?.second ?: tr(R.string.common_automatic)
    val onOff = @Composable { on: Boolean -> if (on) tr(R.string.common_on) else tr(R.string.common_off) }
    CompositionLocalProvider(LocalBandsMain provides look.bands) {
        LazyColumn(Modifier.fillMaxSize(), state = listState) {
            item {
                Text(tr(R.string.settings_title), style = display(if (look.simple) 38.sp else 34.sp, FontWeight.Bold), color = look.c.tx,
                    modifier = Modifier.padding(start = Dims.gutter, top = 24.dp, bottom = 4.dp).semantics { heading() })
            }
            item {
                // The search bar sits under the title. Tapping it opens the full search.
                Row(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter, vertical = 8.dp).heightIn(min = 48.dp)
                    .clip(if (look.bands) RoundedCornerShape(0.dp) else CircleShape).background(look.c.tint)
                    .clickable(onClickLabel = tr(R.string.search_settings), onClick = onSearch).padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Icon(Icons.Filled.Search, null, Modifier.size(22.dp), tint = look.c.tx2)
                    Text(tr(R.string.search_settings), fontSize = 17.sp, color = look.c.tx2)
                }
            }
            item { LookStrip(state) }
            item { SettingsAppCard(versionText) { go("about") } }
            item {
                Section(tr(R.string.settings_groupPrayer), tr(R.string.settings_footPrayer) + " " + tr(R.string.settings_funMoved)) {
                    NavRow(tr(R.string.settings_location), "map-pin", bandIcon(1, 0), r.activePlace?.name ?: tr(R.string.settings_notSet)) { go("location") }
                    NavRow(tr(R.string.settings_prayerTimes), "clock", bandIcon(1, 1), r.method.shortName) { go("times") }
                    NavRow(tr(R.string.settings_alertsAlarms), "alarm-clock", bandIcon(1, 2), alerts) { state.openAlerts() }
                }
            }
            item {
                Section(tr(R.string.settings_groupTextLang), tr(R.string.settings_footTextLang)) {
                    NavRow(tr(R.string.settings_textTime), "clock", bandIcon(2, 0), if (p.largeText) tr(R.string.settings_biggerText) else "") { go("look") }
                    NavRow(tr(R.string.settings_language), "globe", bandIcon(2, 1), language) { go("language") }
                }
            }
            item {
                Section(tr(R.string.settings_groupWorship), tr(R.string.settings_footWorship)) {
                    NavRow(tr(R.string.settings_ramadan), "moon-star", bandIcon(3, 0),
                        if (p.seasonPreview == SeasonPreview.OFF) tr(R.string.settings_ramadanStarts) else tr(R.string.settings_pretendOn)) {
                        // One door, not two: the row opens the Ramadan page itself. The extra page only exists
                        // for test builds, which have the pretend date switch.
                        if (BuildConfig.DEBUG || TesterUnlock.on || p.seasonPreview != SeasonPreview.OFF) go("ramadan") else state.showRamadan = true
                    }
                    NavRow(tr(R.string.settings_trackerOn), "circle-check", bandIcon(3, 1), onOff(p.trackerEnabled)) { go("tracker") }
                    NavRow(tr(R.string.settings_hadith), "book-open", bandIcon(3, 2), onOff(p.showHadith || p.hadithInAlerts)) { go("hadith") }
                }
            }
            item {
                // On your devices: widgets and the Wear OS watch on one page, and moving to a new phone.
                Section(tr(R.string.settings_groupDevices), tr(R.string.settings_footDevices)) {
                    NavRow(tr(R.string.phone_settings_devicesRowWear), "tablet-smartphone", bandIcon(2, 2), tr(R.string.settings_widgets)) { go("home") }
                    NavRow(tr(R.string.settings_movePhone), "arrow-right-left", bandIcon(4, 0)) { go("move") }
                }
            }
            item {
                Section(tr(R.string.settings_groupData), tr(R.string.settings_footData)) {
                    NavRow(tr(R.string.settings_privacyStored), "hand", bandIcon(4, 1)) { go("privacy") }
                }
            }
            item {
                Section(tr(R.string.settings_help), tr(R.string.helpfix_footer)) {
                    NavRow(tr(R.string.settings_helpQuestions), "circle-question-mark", bandIcon(4, 2)) { go("help") }
                    NavRow(tr(R.string.settings_sendNoteProblem), "mail", bandIcon(4, 5)) { go("noteProblem") }
                }
            }
            item {
                val shareText = tr(R.string.settings_shareText)
                Section(tr(R.string.settings_groupShareAbout)) {
                    NavRow(tr(R.string.settings_share), "share-2", bandIcon(5, 0)) { shareApp(context, shareText) }
                    NavRow(tr(R.string.settings_followUs), "user-plus", bandIcon(5, 1)) { go("follow") }
                    NavRow(tr(R.string.settings_rateApp), "star", bandIcon(5, 2), onClick = openReview)
                    NavRow(PICKS_NAME, "gift", bandIcon(5, 3), onOff(p.showOffers)) { go("picks") }
                    NavRow(tr(R.string.settings_aboutCredits), "info", bandIcon(5, 4)) { go("about") }
                }
            }
            item {
                Text(tr(R.string.settings_versionN, "v" to versionText), fontSize = 13.sp, color = look.c.tx2,
                    textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 18.dp, bottom = 32.dp))
            }
        }
    }
}

/**
 * The app's own card at the top of Settings, in the look (the web's `.app-card` per look).
 * Centre Dial keeps the icon's navy ring, batik and stitching. The logo never changes.
 */
@Composable
private fun SettingsAppCard(version: String, onClick: () -> Unit) {
    val look = LocalLook.current
    val c = look.c
    val aboutLabel = tr(R.string.settings_aboutVersion, "v" to version)
    val a11y = Modifier.semantics(mergeDescendants = true) { contentDescription = aboutLabel; role = Role.Button }
    if (look.centre) {
        AppCard(version, onClick, Modifier.padding(start = Dims.gutter, end = Dims.gutter, top = 10.dp, bottom = 6.dp))
        return
    }
    val shape = RoundedCornerShape(if (look.bands) 0.dp else 22.dp)
    val lightSun = look.sunPath && !look.dark
    val nameColor = when {
        look.bands -> Color.White
        look.sunPath -> if (lightSun) Color(0xFF151A45) else Color.White
        else -> c.tx
    }
    val lineColor = when {
        look.bands -> Color.White.copy(alpha = 0.85f)
        look.sunPath -> if (lightSun) Color(0xFF4A5080) else Color(0xFFEEF0FA).copy(alpha = 0.88f)
        else -> c.tx2
    }
    val box = when {
        look.bands -> Modifier.fillMaxWidth().padding(top = 10.dp, bottom = 6.dp).background(Color(0xFF3A6F63))
        look.sunPath -> Modifier.fillMaxWidth().padding(horizontal = Dims.gutter).padding(top = 10.dp, bottom = 6.dp).clip(shape)
            .background(Brush.linearGradient(if (lightSun) listOf(Color(0xFFBFD9F2), Color(0xFFF6E9D5)) else listOf(Color(0xFF3A3480), Color(0xFF1D1F55))))
        look.simple -> Modifier.fillMaxWidth().padding(horizontal = Dims.gutter).padding(top = 10.dp, bottom = 6.dp).clip(shape)
            .background(c.card).border(2.dp, c.accent, shape)
        else -> Modifier.fillMaxWidth().padding(horizontal = Dims.gutter).padding(top = 10.dp, bottom = 6.dp).clip(shape)
            .background(c.card).border(1.dp, c.accent, shape)
    }
    Box(box.clickable(onClick = onClick).then(a11y)) {
        if (look.sunPath) {
            // The sun's path across the card, with the sun on it (the web's ::after picture).
            val arc = if (look.dark) Color(0xFFF7BD8F) else Color(0xFFC9622A)
            Canvas(Modifier.matchParentSize()) {
                val sx = size.width / 342f
                val sy = size.height / 90f
                val path = Path().apply { moveTo(-10 * sx, 84 * sy); quadraticTo(171 * sx, -40 * sy, 352 * sx, 84 * sy) }
                drawPath(path, arc.copy(alpha = 0.55f * 0.8f), style = Stroke(3.dp.toPx()))
                drawCircle(arc.copy(alpha = 0.8f), 6.dp.toPx(), Offset(250 * sx, 18 * sy))
            }
        }
        if (look.bands) Row(Modifier.fillMaxWidth().height(8.dp)) { STRIPE.forEach { Box(Modifier.weight(1f).fillMaxSize().background(it)) } }
        Row(
            Modifier.fillMaxWidth().padding(
                start = if (look.bands) 24.dp else 18.dp, end = if (look.bands) 24.dp else 18.dp,
                top = if (look.bands) 24.dp else 18.dp, bottom = if (look.bands) 16.dp else 18.dp,
            ),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(if (look.simple) 16.dp else 14.dp),
        ) {
            val icon = if (look.simple) 76.dp else 64.dp
            Image(painterResource(R.drawable.app_icon_card), null,
                Modifier.size(icon).shadow(7.dp, RoundedCornerShape(15.dp)).clip(RoundedCornerShape(15.dp)))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text("Prayer Times Asia", color = nameColor, fontWeight = FontWeight.Bold,
                    style = if (look.simple) display(26.sp, FontWeight.Bold) else display(19.sp, FontWeight.Bold).copy(fontFamily = null))
                if (!look.simple) Text(tr(R.string.settings_builtIn), color = lineColor, fontSize = 14.sp)
                Text(tr(R.string.settings_versionN, "v" to version), color = lineColor, fontSize = if (look.simple) 15.sp else 13.sp)
            }
            Icon(LineIcons.of("chevron-right"), null, Modifier.size(18.dp), tint = lineColor)
        }
    }
}

/** An inner page: Back to the page before, its title, and its groups (the web's settings-back and h-title). */
@Composable
private fun SettingsPage(title: String, backTo: String, back: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val look = LocalLook.current
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = 32.dp)) {
        Row(
            Modifier.padding(start = Dims.gutter - 6.dp, top = 14.dp).heightIn(min = 48.dp).clip(RoundedCornerShape(10.dp))
                .clickable(onClickLabel = tr(R.string.settings_back), onClick = back).padding(horizontal = 8.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Icon(LineIcons.of("chevron-left"), null, Modifier.size(20.dp), tint = look.c.accentText)
            Text(backTo, fontSize = 17.sp, color = look.c.accentText)
        }
        Text(title, style = display(if (look.simple) 38.sp else 34.sp, FontWeight.Bold), color = look.c.tx,
            modifier = Modifier.padding(start = Dims.gutter, end = Dims.gutter, top = 4.dp, bottom = 4.dp).semantics { heading() })
        content()
    }
}

/** A main-page row: a small tinted icon, the name, and the current choice on the right. */
@Composable
private fun NavRow(label: String, icon: String, bandColor: Color, value: String = "", onClick: () -> Unit) {
    val look = LocalLook.current
    val bandsMain = LocalBandsMain.current
    val simple = look.simple
    RowShell(onClick, if (value.isEmpty()) label else "$label, $value") {
        val box = if (simple) 36.dp else 30.dp
        Box(Modifier.size(box).clip(RoundedCornerShape(if (look.bands) 0.dp else 8.dp)).background(if (bandsMain) bandColor else look.c.tint),
            contentAlignment = Alignment.Center) {
            Icon(LineIcons.of(icon), null, Modifier.size(if (simple) 20.dp else 17.dp), tint = if (bandsMain) Color.White else look.c.accentText)
        }
        Text(label, fontSize = if (simple) 21.sp else 17.sp, color = look.c.tx, modifier = Modifier.weight(1f))
        if (value.isNotEmpty()) Text(value, fontSize = if (simple) 17.sp else 15.sp, color = look.c.tx2, textAlign = TextAlign.End,
            maxLines = 2, modifier = Modifier.widthIn(max = 170.dp))
        Icon(LineIcons.of("chevron-right"), null, Modifier.size(16.dp), tint = look.c.tx3)
    }
}

@Composable
private fun LocationPage(state: AppState, openPlaces: () -> Unit) {
    val p = state.prefs
    Section(null, tr(R.string.settings_placeFoot)) {
        ValueRow(tr(R.string.settings_place), state.resolver.activePlace?.name ?: tr(R.string.settings_notSet), onClick = openPlaces, chevron = true)
    }
    Section(tr(R.string.settings_travel), tr(R.string.settings_travelAsk) + (if (com.prayertimesasia.app.data.TRAVEL_FOLLOW_AVAILABLE) " " + tr(R.string.travel_followRecommend) else "")) {
        SwitchRow(tr(R.string.settings_musafirMode), p.musafirEnabled, tr(R.string.settings_musafirModeSub)) { on -> state.update { it.copy(musafirEnabled = on) } }
        if (p.musafirEnabled) LinkRow(tr(R.string.settings_myJourneys), AppIcons.journey) { state.showJourney = true }
        FollowTravelRows(state)
    }
}

/** "Follow me when I travel", with the plain notice before the phone asks for location with the app closed.
 *  It sits on the Location page, next to Musafir mode. Hidden while the build ships without background location. */
@Composable
private fun FollowTravelRows(state: AppState) {
    if (!com.prayertimesasia.app.data.TRAVEL_FOLLOW_AVAILABLE) return
    SwitchRow(tr(R.string.travel_followTitle), state.prefs.followTravel, sub = tr(R.string.travel_followSub)) { on ->
        // Google Play rule: say plainly, before the phone asks, that location is used with the app closed.
        if (on && !state.location.hasBackgroundPermission) state.showTravelAsk = true else state.setFollowTravel(on)
    }
    if (state.prefs.followTravel && !(state.location.hasPermission && state.location.hasBackgroundPermission)) {
        val context = androidx.compose.ui.platform.LocalContext.current
        LinkRow(tr(R.string.travel_followNeedsAlways), LineIcons.of("map-pin")) {
            context.startActivity(android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                android.net.Uri.fromParts("package", context.packageName, null)))
        }
    }
}

@Composable
private fun PrayerTimesPage(state: AppState, openTimeNote: () -> Unit, openAccuracy: () -> Unit) {
    val r = state.resolver
    val p = state.prefs
    val context = LocalContext.current
    val uri = LocalUriHandler.current
    val source = r.officialSource
    // Masjidil Haram, Masjid Nabawi and Masjid Quba only (no first call is known at Quba): the jamaah card and its two alerts, each on its own switch.
    val haram = r.activePlace?.let { com.prayertimesasia.core.HaramJamaah.site(it.coordinates) }
    if (haram != null) {
        Section(tr(R.string.haram_setGroup), tr(R.string.haram_setFoot)) {
            SwitchRow(tr(R.string.haram_setCard), p.haramCard, tr(R.string.haram_setCardNote)) { on -> state.update { it.copy(haramCard = on) } }
            if (haram != com.prayertimesasia.core.HaramJamaah.Site.QUBA) SwitchRow(tr(R.string.haram_setFirst), p.haramFirstCallAlert, tr(R.string.haram_setFirstNote)) { on -> state.setRamadanAlert(on) { q, v -> q.copy(haramFirstCallAlert = v) } }
            SwitchRow(tr(R.string.haram_setSoon), p.haramSoonAlert, tr(R.string.haram_setSoonNote)) { on -> state.setRamadanAlert(on) { q, v -> q.copy(haramSoonAlert = v) } }
        }
    }
    Section(tr(R.string.settings_groupSource), "${r.sourceShort} ${tr(R.string.settings_followAuthority)}") {
        ValueRow(tr(R.string.settings_countryRules), if (r.profile.code.isEmpty()) r.profile.name else "${r.profile.flag} ${r.profile.name}")
        ValueRow(tr(R.string.settings_timesFrom), r.method.shortName)
        ValueRow(tr(R.string.settings_timetable), when {
            source == null -> tr(R.string.settings_calculated)
            state.official.hasTable(source, LocalDate.now(r.zone).year) -> tr(R.string.settings_officialDownloaded)
            else -> tr(R.string.settings_officialLater)
        })
        if (source != null) LinkRow(tr(R.string.settings_downloadAgain), LineIcons.of("download"), chevron = false) { state.refreshOfficialTimetable() }
        LinkRow(tr(R.string.settings_howAccurate), null, onClick = openAccuracy)
    }
    val automatic = @Composable { name: String -> tr(R.string.common_automaticWith, "name" to name) }
    Section(tr(R.string.settings_groupWorkedOut), tr(R.string.settings_calcFootShort)) {
        val autoMethod = automatic(r.profile.method.shortName)
        val customAngles = CalculationMethod.customAngles(p.methodOverrideId)
        val customWord = tr(R.string.settings_methodCustom)
        PickerRow(tr(R.string.settings_method), if (p.methodOverrideId == null) autoMethod else if (customAngles != null) customWord else r.method.name,
            listOf<Pair<String, String?>>(autoMethod to null) + CalculationMethod.all.map { it.name to it.id } + (customWord to "custom"),
            if (customAngles != null) "custom" else p.methodOverrideId) { id ->
            // Start from the angles the person uses now (snapped to half degrees).
            val picked = if (id == "custom") CalculationMethod.customId(r.method.fajrAngle, r.method.ishaAngle ?: 17.0) else id
            state.update { it.copy(methodOverrideId = picked) }
        }
        if (customAngles != null) {
            val degrees = CalculationMethod.customAngleChoices.map { d -> tr(R.string.settings_customDegrees, "n" to (if (d % 1.0 == 0.0) d.toInt().toString() else d.toString())) to d }
            PickerRow(tr(R.string.settings_customFajr), degrees.first { it.second == customAngles.first }.first, degrees, customAngles.first) { d ->
                state.update { it.copy(methodOverrideId = CalculationMethod.customId(d, customAngles.second)) }
            }
            PickerRow(tr(R.string.settings_customIsha), degrees.first { it.second == customAngles.second }.first, degrees, customAngles.second) { d ->
                state.update { it.copy(methodOverrideId = CalculationMethod.customId(customAngles.first, d)) }
            }
        }
        val school = if (r.profile.asr == AsrSchool.HANAFI) tr(R.string.settings_hanafi) else tr(R.string.settings_shafii)
        val autoAsr = automatic(school)
        val asrName = @Composable { a: AsrSchool -> if (a == AsrSchool.HANAFI) tr(R.string.settings_hanafi) else tr(R.string.settings_shafiiStandard) }
        PickerRow(tr(R.string.settings_asr), p.asrOverride?.let { asrName(it) } ?: autoAsr,
            listOf<Pair<String, AsrSchool?>>(autoAsr to null) + AsrSchool.entries.map { asrName(it) to it },
            p.asrOverride) { a -> state.update { it.copy(asrOverride = a) } }
        val place = r.activePlace
        if (r.method.id == "jakim" && place != null) {
            val autoZone = automatic(Official.jakimZoneInYear(Official.nearestJakimZone(place.coordinates), LocalDate.now(r.zone).year))
            val pinned = p.jakimZoneOverride?.let { Official.jakimPin(Official.jakimPinZone(it, place.coordinates)) }
            PickerRow(tr(R.string.settings_jakimZone), pinned?.removeSuffix("-2027") ?: autoZone,
                listOf<Pair<String, String?>>(autoZone to null) + JakimZones.zones.map { "${it.id} · ${it.areas}" to Official.jakimPin(it.id) },
                pinned) { z -> state.update { it.copy(jakimZoneOverride = z) } }
        }
    }
    if (r.nudgeAvailable) {
        Section(tr(R.string.nudge_title), tr(R.string.nudge_foot)) {
            Nudge.prayers.forEach { prayer ->
                val v = p.prayerNudge[prayer.raw] ?: 0
                fun set(n: Int) = state.update { it.copy(prayerNudge = Nudge.clean(it.prayerNudge + (prayer.raw to n))) }
                StepperRow(prayer.name(r.naming), if (v == 0) tr(R.string.nudge_zero) else tr(R.string.nudge_min, "n" to Nudge.label(v)),
                    canDown = v > -Nudge.MAX_MINUTES, canUp = v < Nudge.MAX_MINUTES,
                    onDown = { set(v - 1) }, onUp = { set(v + 1) })
            }
            if (p.prayerNudge.isNotEmpty()) {
                LinkRow(tr(R.string.nudge_reset), null) { state.update { it.copy(prayerNudge = emptyMap()) } }
            }
        }
    }
    Section(tr(R.string.settings_dates), tr(R.string.settings_hijriFoot)) {
        val n = p.hijriAdjustment
        val days = trCount(R.string.settings_days, R.string.settings_days_one, kotlin.math.abs(n))
        StepperRow(tr(R.string.settings_hijriDate), if (n == 0) tr(R.string.settings_sameDay) else (if (n > 0) "+" else "−") + days,
            canDown = n > -2, canUp = n < 2,
            onDown = { state.update { it.copy(hijriAdjustment = it.hijriAdjustment - 1) } },
            onUp = { state.update { it.copy(hijriAdjustment = it.hijriAdjustment + 1) } })
    }
    Section(tr(R.string.settings_addToCalendar)) {
        val feed = source?.calendarFeed
        if (source != null && feed != null) {
            LinkRow(tr(R.string.settings_subscribe), LineIcons.of("calendar-plus"), chevron = false,
                sub = tr(R.string.settings_subscribeSub, "name" to source.authority)) { openFeed(context, feed) }
        }
        LinkRow(tr(R.string.settings_add30), LineIcons.of("download"), chevron = false,
            sub = tr(R.string.settings_add30Sub, "place" to (r.activePlace?.name ?: tr(R.string.settings_yourPlace)))) {
            CalendarFile.share(context, state, Prayer.obligatory)
        }
        LinkRow(tr(R.string.settings_workCalendar, "names" to "${Prayer.DHUHR.name(r.naming)} ${tr(R.string.common_and)} ${Prayer.ASR.name(r.naming)}"),
            LineIcons.of("briefcase"), chevron = false, sub = tr(R.string.settings_workCalendarSub)) {
            CalendarFile.share(context, state, listOf(Prayer.DHUHR, Prayer.ASR))
        }
    }
    Section(tr(R.string.settings_somethingWrong)) {
        LinkRow(tr(R.string.settings_timeWrong), LineIcons.of("clock"), onClick = openTimeNote)
        LinkRow(tr(R.string.settings_helpVerify), null) { state.usageAction("tapVerify"); runCatching { uri.openUri(SettingsLinks.VERIFY) } }
    }
}

@Composable
private fun AccuracyPage() {
    Section(null) {
        Text(tr(R.string.settings_accuracyPhone), fontSize = 13.sp, lineHeight = 18.sp, color = LocalLook.current.c.tx,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp))
    }
}

@Composable
private fun LookPage(state: AppState) {
    val p = state.prefs
    val look = LocalLook.current
    Section(tr(R.string.settings_groupText)) {
        SwitchRow(tr(R.string.settings_biggerText), p.largeText, tr(R.string.settings_biggerTextSub)) { on -> state.update { it.copy(largeText = on) } }
    }
    Section(tr(R.string.settings_groupTime)) {
        SwitchRow(tr(R.string.settings_hour24), p.use24Hour) { on -> state.update { it.copy(use24Hour = on) } }
    }
    // One preview open at a time under its switch, so the page stays calm.
    var open by rememberSaveable { mutableStateOf<String?>(null) }
    fun flip(which: String) { open = if (open == which) null else which }
    Section(tr(R.string.settings_groupOtherTabs)) {
        SwitchRow(tr(R.string.settings_showNowPill), p.showNowPill, tr(R.string.settings_showNowPillSub)) { on -> state.update { it.copy(showNowPill = on) } }
        SeeItRow(open == "now") { flip("now") }
        if (open == "now") NowLinePreview(state)
    }
    Section(tr(R.string.settings_groupOnScreen), tr(R.string.settings_lookTip)) {
        SwitchRow(tr(R.string.settings_showSunnah), p.showSunnah, tr(R.string.settings_showSunnahSub)) { on -> state.update { it.copy(showSunnah = on) } }
        SeeItRow(open == "sunnah") { flip("sunnah") }
        if (open == "sunnah") SunnahPreview(state)
        SwitchRow(tr(R.string.settings_openingDial), p.showOpening, tr(R.string.settings_openingDialSub)) { on ->
            state.update { it.copy(showOpening = on) }
        }
        SeeItRow(open == "dial") { flip("dial") }
        if (open == "dial") OpeningPreview()
        SwitchRow(tr(R.string.settings_surprises), p.littleSurprises, tr(R.string.settings_surprisesSub)) { on ->
            state.update { it.copy(littleSurprises = on) }
        }
        SeeItRow(open == "surprises") { flip("surprises") }
        if (open == "surprises") SurprisesPreview(state)
    }
}

/** "See it" under a switch, or "Hide" when its preview is open. */
@Composable
internal fun SeeItRow(isOpen: Boolean, onClick: () -> Unit) {
    val accent = if (LocalLookForm.current) LocalLook.current.c.accentText else Palette.sunArc
    Text(
        tr(if (isOpen) R.string.settings_hidePreview else R.string.settings_seeIt),
        fontSize = subText(), fontWeight = FontWeight.SemiBold, color = accent,
        modifier = Modifier.clickable(onClick = onClick).padding(horizontal = 16.dp, vertical = 8.dp).semantics { role = Role.Button },
    )
}

@Composable
internal fun PreviewBox(content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, bottom = 12.dp).clip(RoundedCornerShape(14.dp))
            .background(fg().copy(alpha = 0.05f)).padding(14.dp),
        horizontalAlignment = Alignment.CenterHorizontally, content = content,
    )
}

// The real line, ticking with the app's clock.
@Composable
private fun NowLinePreview(state: AppState) = PreviewBox {
    NowLineChip(nowLineText(state) ?: tr(R.string.tab_prayer))
    Spacer(Modifier.height(8.dp))
    Box(Modifier.fillMaxWidth(0.8f).height(10.dp).clip(RoundedCornerShape(6.dp)).background(fg().copy(alpha = 0.06f)))
}

// A Zohor row as it looks with Show more open: the time, and the sunnah chips under it.
@Composable
private fun SunnahPreview(state: AppState) = PreviewBox {
    val r = state.resolver
    val accent = LocalLook.current.appAccent
    val time = r.day(state.now)?.let { it.times[Prayer.DHUHR] }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(Prayer.DHUHR.name(r.naming), fontSize = rowText(), fontWeight = FontWeight.SemiBold, color = fg(), modifier = Modifier.weight(1f))
        if (time != null) Text(r.formatted(time), fontSize = rowText(), fontWeight = FontWeight.SemiBold, color = fg())
    }
    Row(Modifier.fillMaxWidth().padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Sunnah.forPrayer(Prayer.DHUHR).forEach { g ->
            Text(
                tr(if (g.before) R.string.sunnah_before else R.string.sunnah_after, "n" to g.rakaat),
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = accent,
                modifier = Modifier.border(1.5.dp, accent, RoundedCornerShape(50)).padding(horizontal = 9.dp, vertical = 2.dp),
            )
        }
    }
}

// The opening dial, small, playing once, with Play again.
@Composable
private fun OpeningPreview() {
    val context = LocalContext.current
    val reduceMotion = remember { Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
    var round by remember { mutableStateOf(0) }
    var playing by remember { mutableStateOf(true) }
    Box(
        Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, bottom = 12.dp).height(240.dp)
            .clip(RoundedCornerShape(14.dp)).background(Brand.nightNavy),
        contentAlignment = Alignment.Center,
    ) {
        if (playing) {
            val move = remember(round) { OpeningMove.entries.random() }
            Box(Modifier.requiredSize(width = 360.dp, height = 400.dp).graphicsLayer { scaleX = 0.6f; scaleY = 0.6f }) {
                OpeningScreen(move, reduceMotion) { playing = false }
            }
        } else {
            Text(
                tr(R.string.settings_playAgain), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Color.White,
                modifier = Modifier.clip(RoundedCornerShape(50)).background(Color.White.copy(alpha = 0.15f))
                    .clickable { round++; playing = true }.padding(horizontal = 16.dp, vertical = 8.dp).semantics { role = Role.Button },
            )
        }
    }
}

// One little surprise at a time, moving on every few seconds, with dots to tap.
@Composable
private fun SurprisesPreview(state: AppState) {
    val n = state.resolver.naming
    val fajr = Prayer.FAJR.name(n)
    val items = listOf(
        tr(R.string.settings_surpriseQibla) to tr(R.string.qibla_lockedLine),
        tr(R.string.settings_surpriseFriday) to tr(R.string.today_jumuahLine),
        tr(R.string.settings_surpriseAlert, "name" to fajr) to tr(R.string.alerts_fajrSet, "name" to fajr),
        tr(R.string.settings_surpriseRamadan) to tr(R.string.settings_surpriseIftar, "name" to Prayer.MAGHRIB.name(n)),
    )
    var index by remember { mutableStateOf(0) }
    LaunchedEffect(index) { kotlinx.coroutines.delay(3500); index = (index + 1) % items.size }
    PreviewBox {
        Text(items[index].first, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = fg2(), textAlign = TextAlign.Center)
        Text(items[index].second, fontSize = 15.sp, color = fg(), textAlign = TextAlign.Center, modifier = Modifier.padding(top = 4.dp).heightIn(min = 44.dp))
        Row(Modifier.padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            items.indices.forEach { i ->
                Box(Modifier.size(22.dp).clickable { index = i }.semantics { contentDescription = items[i].first }, contentAlignment = Alignment.Center) {
                    Box(Modifier.size(7.dp).clip(CircleShape).background(if (i == index) Palette.goldFill else fg().copy(alpha = 0.2f)))
                }
            }
        }
    }
}

@Composable
private fun LanguagePage(state: AppState) {
    val r = state.resolver
    val p = state.prefs
    val context = LocalContext.current
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        Section(null, tr(R.string.settings_languageFoot)) {
            val picked = remember { mutableStateOf(AppWords.picked(context)) }
            val automatic = tr(R.string.common_automatic)
            PickerRow(tr(R.string.settings_language), AppWords.LANGUAGES.firstOrNull { it.first == picked.value }?.second ?: automatic,
                listOf<Pair<String, String?>>(automatic to null) + AppWords.LANGUAGES.map { it.second to it.first },
                picked.value) { lang -> picked.value = lang; AppWords.pick(context, lang) }
        }
    } else {
        Section(null, tr(R.string.settings_followsPhone)) { ValueRow(tr(R.string.settings_language), tr(R.string.settings_samePhone)) }
    }
    Section(tr(R.string.settings_names), tr(R.string.settings_namesFootPhone)) {
        val auto = tr(R.string.common_automaticWith, "name" to r.personalNaming.language)
        PickerRow(tr(R.string.settings_names), p.namingOverride?.language ?: auto,
            listOf<Pair<String, NamingStyle?>>(auto to null) + NamingStyle.entries.map { it.label to it },
            p.namingOverride) { n -> state.update { it.copy(namingOverride = n) } }
        SwitchRow(tr(R.string.settings_localNames), p.showLocalNames) { on -> state.update { it.copy(showLocalNames = on) } }
    }
}

@Composable
private fun HomeScreenPage(state: AppState, openWidgetPreview: () -> Unit) {
    Section(tr(R.string.settings_widgets), tr(R.string.settings_widgetsFoot)) {
        LinkRow(tr(R.string.settings_seeWidgets), LineIcons.of("tablet-smartphone"), onClick = openWidgetPreview)
    }
    // The same switches as each widget's own settings, for launchers that have no settings icon on a widget.
    val context = LocalContext.current
    val show = WidgetChoices.all(context)
    Section(null, tr(R.string.widget_datesWhere) + " " + tr(R.string.widget_allHint)) {
        SwitchRow(tr(R.string.widget_showPlace), show.place) { on -> WidgetChoices.setAll(context, place = on); WidgetUpdater.refresh(context) }
        SwitchRow(tr(R.string.widget_showDates), show.dates) { on -> WidgetChoices.setAll(context, dates = on); WidgetUpdater.refresh(context) }
    }
    Section(tr(R.string.phone_settings_wearTitle), tr(R.string.phone_settings_watchSends)) {
        Text(tr(R.string.phone_settings_wearHow), style = Txt.body, color = fg(), modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp))
    }
}

@Composable
private fun previewName(v: SeasonPreview): String = when (v) {
    SeasonPreview.OFF -> tr(R.string.preview_off)
    SeasonPreview.SIGHTING -> tr(R.string.preview_sighting)
    SeasonPreview.RAMADAN -> tr(R.string.preview_ramadan)
    SeasonPreview.LAST_TEN -> tr(R.string.preview_lastTen)
    SeasonPreview.RAYA -> tr(R.string.preview_raya)
    SeasonPreview.SYAWAL -> tr(R.string.preview_syawal)
}

@Composable
private fun RamadanPage(state: AppState) {
    val p = state.prefs
    Section(null, tr(R.string.settings_ramadanFootShort)) {
        LinkRow(tr(R.string.settings_ramadanPage), LineIcons.of("moon-star"), sub = tr(R.string.settings_ramadanPageSub)) { state.showRamadan = true }
    }
    // Test builds only, or if it is somehow still on, so it can be turned off. Play testers get
    // the same release build as everyone, so tapping the version in About 7 times shows it too.
    if (BuildConfig.DEBUG || TesterUnlock.on || p.seasonPreview != SeasonPreview.OFF) {
        Section(tr(R.string.settings_forTesters),
            if (p.seasonPreview == SeasonPreview.OFF) tr(R.string.settings_pretendFoot) else tr(R.string.settings_pretendOnFoot)) {
            PickerRow(tr(R.string.settings_tryRamadan), previewName(p.seasonPreview),
                SeasonPreview.entries.map { previewName(it) to it }, p.seasonPreview) { v -> state.update { it.copy(seasonPreview = v) } }
        }
    }
}

@Composable
private fun TrackerPage(state: AppState) {
    val p = state.prefs
    Section(null, tr(R.string.settings_trackerFootPhone) + if (p.trackerEnabled) " " + tr(R.string.settings_trackerNudgeNote) else "") {
        SwitchRow(tr(R.string.settings_trackerOn), p.trackerEnabled) { on -> state.update { it.copy(trackerEnabled = on) } }
    }
}

@Composable
internal fun funLabel(mode: FunMode): String = tr(when (mode) {
    FunMode.SURPRISE -> R.string.settings_funSurprise
    FunMode.PLAIN -> R.string.settings_funPlain
    FunMode.RHYME -> R.string.settings_funRhyme
    FunMode.BULLETIN -> R.string.settings_funBulletin
    FunMode.SUN -> R.string.settings_funSun
    FunMode.BARAKAH -> R.string.settings_funBarakah
    FunMode.ARABIC -> R.string.settings_funArabic
})

/** The name of a voice or a style, as the page shows it. */
@Composable
internal fun reminderPickName(key: String): String = when (key) {
    "classic" -> tr(R.string.reminder_voice_classic)
    "gentle" -> tr(R.string.reminder_voice_gentle)
    "encouraging" -> tr(R.string.reminder_voice_encouraging)
    "mindful" -> tr(R.string.reminder_voice_mindful)
    "loving" -> tr(R.string.reminder_voice_loving)
    "caring" -> tr(R.string.reminder_voice_caring)
    else -> funLabel(FunMode.of(key) ?: FunMode.RHYME)
}

/** What the Reminders row says: the one pick, or Mix it up every day. */
@Composable
internal fun reminderSummary(p: Preferences): String {
    val picks = FunLines.cleanPicks(p.reminderPicks, p.reminderMixOn)
    return if (p.reminderMixOn && picks.size > 1) tr(R.string.reminder_mix) else reminderPickName(picks[0])
}

private val PET_PRESETS = listOf("Habibi", "Sayang", "Dear", "Mon cœur", "Canım", "Priyo", "Jaan")

/**
 * How should we remind you? A live preview, Mix it up every day, voices and styles, and pet names.
 * The names page opens inside this page, so Alerts and Settings both reach it.
 */
@Composable
internal fun FunPage(state: AppState) {
    val p = state.prefs
    val r = state.resolver
    val today = r.day(state.now)
    var showStyles by rememberSaveable { mutableStateOf(false) }
    var names by rememberSaveable { mutableStateOf(false) }
    if (today == null) {
        Section(null, tr(R.string.settings_funFoot)) {
            SwitchRow(tr(R.string.reminder_mix), p.reminderMixOn) { on -> state.update { it.copy(reminderMixOn = on, reminderPicks = FunLines.cleanPicks(it.reminderPicks, on)) } }
        }
        return
    }
    // The next of the five prayers today, or Asar once they have all passed.
    val prayer = Prayer.obligatory.firstOrNull { today.time(it) > state.now } ?: Prayer.ASR
    val time = today.time(prayer)
    val name = r.prayerName(prayer, time)
    val friday = r.isFriday(time)
    val ramadan = r.isRamadanConfirmed(time)
    val plain = AlertLines.line(r.appLang, prayer, friday, today.year, today.month, today.day, name)
    // The same lines the real alert uses (AlarmScheduler).
    fun sample(mix: ReminderMix, lang: RamadanContent.Lang): String {
        if (prayer == Prayer.MAGHRIB && r.isRamadanDay(time) && lang == r.appLang) {
            return (if (FunLines.mixHasStyle(mix) && ramadan) FunLines.line(FunMode.SURPRISE, lang, prayer, false, true, r.hijriOf(time).day, today.year, today.month, today.day, name) else null)
                ?: com.prayertimesasia.core.NotifyWords.line(r.appLang, "notify.breakFast")
        }
        return FunLines.reminderLine(mix, lang, prayer, friday, ramadan, r.hijriOf(time).day, today.year, today.month, today.day, name, classic = { plain })
    }
    if (names) {
        PetNamesPage(state, { names = false }, { mix -> sample(mix, r.appLang) })
        return
    }
    val picks = FunLines.cleanPicks(p.reminderPicks, p.reminderMixOn)
    fun toggle(key: String) {
        state.update {
            val now = FunLines.cleanPicks(it.reminderPicks, it.reminderMixOn)
            val next = when {
                !it.reminderMixOn -> listOf(key)
                key in now -> if (now.size > 1) now - key else now
                else -> now + key
            }
            it.copy(reminderPicks = next)
        }
    }
    Section(tr(R.string.settings_funNext)) {
        FunBanner(name, sample(p.reminderMix, r.appLang))
    }
    Section(null) {
        SwitchRow(tr(R.string.reminder_mix), p.reminderMixOn,
            if (p.reminderMixOn) tr(R.string.reminder_mixOnSub) else tr(R.string.reminder_mixOffSub)) { on ->
            state.update { it.copy(reminderMixOn = on, reminderPicks = FunLines.cleanPicks(it.reminderPicks, on)) }
        }
    }
    Section(null, tr(R.string.settings_funFoot)) {
        Row(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter, vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(false to R.string.reminder_tabVoices, true to R.string.reminder_tabStyles).forEach { (styles, word) ->
                val on = showStyles == styles
                Text(tr(word), fontSize = rowText(), fontWeight = FontWeight.SemiBold, color = if (on) Color(0xFF151A45) else fg(),
                    textAlign = TextAlign.Center,
                    modifier = Modifier.weight(1f).heightIn(min = 44.dp).clip(RoundedCornerShape(12.dp))
                        .background(if (on) Color(0xFFE2B65A) else fg().copy(alpha = 0.06f))
                        .semantics { role = Role.Tab; selected = on }
                        .clickable { showStyles = styles }.padding(vertical = 10.dp))
            }
        }
        (if (showStyles) FunLines.styles else FunLines.voices).forEach { key ->
            // Each row shows its own English line (the footer says why).
            FunStyleRow(reminderPickName(key), sample(ReminderMix(false, listOf(key)), RamadanContent.Lang.EN), key in picks) { toggle(key) }
        }
    }
    Section(null) {
        SwitchRow(tr(R.string.reminder_pets), p.petNamesOn,
            if (p.petNames.isEmpty()) tr(R.string.reminder_petsSub) else p.petNames.joinToString(", ")) { on -> state.update { it.copy(petNamesOn = on) } }
        LinkRow(tr(R.string.reminder_choosePets), null) { names = true }
    }
}

/** The names page: a live preview, a list to pick from, your own words in any language, up to 3. */
@Composable
private fun PetNamesPage(state: AppState, back: () -> Unit, sample: (ReminderMix) -> String) {
    val p = state.prefs
    val pets = FunLines.cleanPets(p.petNames)
    val full = pets.size >= FunLines.MAX_PET_NAMES
    var text by rememberSaveable { mutableStateOf("") }
    fun set(next: List<String>) = state.update {
        val clean = FunLines.cleanPets(next)
        it.copy(petNames = clean, petNamesOn = if (clean.isNotEmpty()) true else it.petNamesOn)
    }
    fun toggle(n: String) {
        if (pets.any { it.lowercase() == n.lowercase() }) set(pets.filter { it.lowercase() != n.lowercase() })
        else if (!full) set(pets + n)
    }
    fun add() {
        val t = text.trim()
        if (t.isNotEmpty() && !full) { set(pets + t); text = "" }
    }
    val name = state.resolver.day(state.now)?.let { today ->
        val prayer = Prayer.obligatory.firstOrNull { today.time(it) > state.now } ?: Prayer.ASR
        state.resolver.prayerName(prayer, today.time(prayer))
    } ?: ""
    Section(null) { LinkRow(tr(R.string.reminder_title), null, onClick = back) }
    Section(tr(R.string.settings_funNext)) {
        FunBanner(name, sample(ReminderMix(p.reminderMixOn, p.reminderPicks, pets.isNotEmpty(), pets)))
    }
    Section(tr(R.string.reminder_petsPresets)) {
        PET_PRESETS.forEach { n ->
            val on = pets.any { it.lowercase() == n.lowercase() }
            FunStyleRow(n, "", on) { if (on || !full) toggle(n) }
        }
    }
    Section(tr(R.string.reminder_petsOwn), tr(R.string.reminder_petsCount, "n" to pets.size) + " " + tr(R.string.reminder_petsRotate) + " " + tr(R.string.reminder_petsFoot)) {
        pets.filter { n -> PET_PRESETS.none { it.lowercase() == n.lowercase() } }.forEach { n ->
            RowShell({ toggle(n) }) {
                Text(n, fontSize = rowText(), color = fg(), modifier = Modifier.weight(1f))
                Text(tr(R.string.reminder_petsRemove), fontSize = subText(), color = fg2())
            }
        }
        Row(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            androidx.compose.material3.OutlinedTextField(
                value = text, onValueChange = { if (it.codePointCount(0, it.length) <= FunLines.MAX_PET_LENGTH) text = it },
                singleLine = true, enabled = !full,
                placeholder = { Text(tr(R.string.reminder_petsPlaceholder)) },
                modifier = Modifier.weight(1f),
            )
            Text(tr(R.string.reminder_petsAdd), fontSize = rowText(), fontWeight = FontWeight.SemiBold, color = Color(0xFF151A45),
                modifier = Modifier.heightIn(min = 48.dp).clip(RoundedCornerShape(12.dp))
                    .background(if (full || text.isBlank()) Color(0xFFE2B65A).copy(alpha = 0.45f) else Color(0xFFE2B65A))
                    .clickable(enabled = !full && text.isNotBlank(), onClick = ::add).padding(horizontal = 16.dp, vertical = 12.dp))
        }
    }
}

/** The next alert as a notification banner: the app's icon, the prayer's name in bold, and the line. */
@Composable
private fun FunBanner(name: String, line: String) {
    Row(
        Modifier.fillMaxWidth().padding(12.dp).clip(RoundedCornerShape(16.dp)).background(fg().copy(alpha = 0.06f))
            .padding(12.dp).semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Image(painterResource(R.drawable.app_icon_card), null, Modifier.size(24.dp).clip(RoundedCornerShape(6.dp)))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(name, fontSize = subText(), fontWeight = FontWeight.Bold, color = fg())
            Text(line, fontSize = subText(), color = fg())
        }
    }
}

/** One style: its name, a sample line under it, and a check mark when it is the one picked. */
@Composable
private fun FunStyleRow(label: String, sample: String, picked: Boolean, onClick: () -> Unit) {
    val accent = if (LocalLookForm.current) LocalLook.current.c.accentText else Palette.sunArc
    RowShell(onClick, modifier = Modifier.semantics(mergeDescendants = true) { role = Role.RadioButton; selected = picked }) {
        Column(Modifier.weight(1f)) {
            Text(label, fontSize = rowText(), color = fg())
            if (sample.isNotEmpty()) Text(sample, fontSize = subText(), color = fg2(), modifier = Modifier.padding(top = 2.dp))
        }
        Icon(LineIcons.of("check"), null, Modifier.size(20.dp), tint = if (picked) accent else Color.Transparent)
    }
}

@Composable
private fun HadithPage(state: AppState) {
    val p = state.prefs
    Section(null, tr(R.string.settings_hadithFoot)) {
        SwitchRow(tr(R.string.settings_showHadith), p.showHadith, tr(R.string.settings_showHadithSub)) { on ->
            state.update { it.copy(showHadith = on, hiddenHadith = if (on) emptyList() else it.hiddenHadith) }
        }
        SwitchRow(tr(R.string.settings_wakeHadith), p.hadithInAlerts, tr(R.string.settings_wakeHadithSub)) { on -> state.update { it.copy(hadithInAlerts = on) } }
    }
}

@Composable
private fun MovePage(openMoveOut: () -> Unit, openMoveIn: () -> Unit) {
    Section(null, tr(R.string.settings_movingFootPhone)) {
        LinkRow(tr(R.string.move_title), LineIcons.of("arrow-right-left"), onClick = openMoveOut)
        LinkRow(tr(R.string.move_bringIn), LineIcons.of("download"), onClick = openMoveIn)
    }
}

@Composable
private fun PrivacyPage(state: AppState, openStored: () -> Unit) {
    val p = state.prefs
    val context = LocalContext.current
    val uri = LocalUriHandler.current
    val notificationsOn = remember { androidx.core.app.NotificationManagerCompat.from(context).areNotificationsEnabled() }
    Section(null) {
        NavRow(tr(R.string.helpfix_stored_title), "download", bandIcon(4, 4), onClick = openStored)
    }
    Section(tr(R.string.settings_promise)) {
        LabelRow(LineIcons.of("hand"), tr(R.string.settings_privacy1))
        LabelRow(LineIcons.of("map-pin-off"), tr(R.string.settings_privacyPhone))
        LabelRow(LineIcons.of("map"), tr(R.string.settings_privacyMasjid))
    }
    Section(null) {
        SwitchRow(tr(R.string.settings_usage), p.shareUsage, tr(R.string.settings_usageSub)) { on -> state.update { it.copy(shareUsage = on) } }
    }
    Section(tr(R.string.settings_phonePermissions), tr(R.string.settings_phonePermissionsFoot)) {
        ValueRow(tr(R.string.settings_location), if (state.location.hasPermission) tr(R.string.settings_allowed) else if (p.useGPS) tr(R.string.settings_notAllowed) else tr(R.string.settings_pickedPlace))
        ValueRow(tr(R.string.settings_notificationsWord), if (notificationsOn) tr(R.string.settings_allowed) else tr(R.string.common_off))
        LinkRow(tr(R.string.settings_openPhoneSettings), null) {
            runCatching {
                context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${context.packageName}"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
        }
    }
    Section(null) {
        LinkRow(tr(R.string.settings_privacyPolicy), null) { runCatching { uri.openUri(SettingsLinks.PRIVACY) } }
    }
}

/** One door for everything that sends us a message: a problem, a problem report, or a note. */
@Composable
private fun NoteProblemPage(openTime: () -> Unit, openProblem: () -> Unit, openNote: () -> Unit, openReport: () -> Unit) {
    Section(null, tr(R.string.helpfix_footer)) {
        NavRow(tr(R.string.feedback_time), "clock", bandIcon(4, 5), onClick = openTime)
        NavRow(tr(R.string.feedback_broke), "mail", bandIcon(4, 5), onClick = openProblem)
        NavRow(tr(R.string.helpfix_report_title), "info", bandIcon(4, 3), onClick = openReport)
        NavRow(tr(R.string.settings_sendUsNote), "mail", bandIcon(5, 2), onClick = openNote)
    }
}

@Composable
private fun HelpPage(state: AppState, openGuide: () -> Unit) {
    val uri = LocalUriHandler.current
    Section(null, tr(R.string.settings_helpFoot) + "\n\n" + tr(R.string.settings_helpOffline)) {
        LinkRow(tr(R.string.settings_showGuide), LineIcons.of("lightbulb"), onClick = openGuide)
        LinkRow(tr(R.string.settings_faq), null) { runCatching { uri.openUri(SettingsLinks.FAQ) } }
    }
}

@Composable
private fun PicksPage(state: AppState) {
    val p = state.prefs
    val uri = LocalUriHandler.current
    Section(null) {
        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            CommunityCard.ours(state.offerCountry).forEach { MakersCard(it, "settings", state = state) }
        }
    }
    Section(null, tr(R.string.settings_picksFoot)) {
        SwitchRow(tr(R.string.settings_showPicks), p.showOffers) { on -> state.update { it.copy(showOffers = on) } }
        LinkRow(tr(R.string.settings_picksRules), null) { runCatching { uri.openUri(SettingsLinks.PICKS_RULES) } }
    }
}

/** Follow us: one row per account, each with its own brand colour so people know it at a glance. */
@Composable
private fun FollowPage() {
    val uri = LocalUriHandler.current
    val look = LocalLook.current
    val simple = look.simple
    val messageUs = tr(R.string.settings_messageUs)
    Section(null, tr(R.string.settings_followFoot)) {
        FOLLOW_LINKS.forEach { f ->
            val value = f.handle.ifEmpty { messageUs }
            RowShell({ runCatching { uri.openUri(f.url) } }, "${f.name}, $value") {
                val box = if (simple) 36.dp else 30.dp
                Box(Modifier.size(box).clip(RoundedCornerShape(if (look.bands) 0.dp else 8.dp)).background(f.color),
                    contentAlignment = Alignment.Center) {
                    Icon(BrandIcons.of(f.brand), null, Modifier.size(if (simple) 20.dp else 17.dp), tint = Color.White)
                }
                Text(f.name, fontSize = if (simple) 21.sp else 17.sp, color = look.c.tx, modifier = Modifier.weight(1f))
                Text(value, fontSize = if (simple) 17.sp else 15.sp, color = look.c.tx2, textAlign = TextAlign.End,
                    maxLines = 1, modifier = Modifier.widthIn(max = 190.dp))
                Icon(LineIcons.of("chevron-right"), null, Modifier.size(16.dp), tint = look.c.tx3)
            }
        }
    }
}

@Composable
private fun AboutPage(state: AppState, openCredits: () -> Unit) {
    val uri = LocalUriHandler.current
    Section(null, tr(R.string.settings_motto)) {
        LinkRow(tr(R.string.settings_sources), null, onClick = openCredits)
        LinkRow(tr(R.string.settings_whatsNew), null) { runCatching { uri.openUri(SettingsLinks.WHATS_NEW) } }
    }
    Section(tr(R.string.settings_community), tr(R.string.settings_joinTimekeepersLine)) {
        LinkRow(tr(R.string.settings_joinTimekeepers), null) { state.usageAction("tapJoin"); runCatching { uri.openUri(SettingsLinks.JOIN) } }
        LinkRow(tr(R.string.settings_designLook), null) { runCatching { uri.openUri(SettingsLinks.NEW_LOOK) } }
    }
    Section(null, tr(R.string.settings_freeLine)) {
        LinkRow(tr(R.string.settings_privacyPolicy), null) { runCatching { uri.openUri(SettingsLinks.PRIVACY) } }
        LinkRow(tr(R.string.settings_terms), null) { runCatching { uri.openUri(SettingsLinks.TERMS) } }
        ValueRow(tr(R.string.settings_version), versionText,
            onClick = { TesterUnlock.taps += 1; if (TesterUnlock.taps >= 7) TesterUnlock.on = true })
    }
}

private fun shareApp(context: Context, text: String) {
    val send = Intent(Intent.ACTION_SEND).setType("text/plain")
        .putExtra(Intent.EXTRA_TEXT, "$text ${SettingsLinks.APP_PAGE}")
    runCatching { context.startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

private fun openFeed(context: Context, https: String) {
    val webcal = https.replaceFirst("https://", "webcal://")
    for (u in listOf(webcal, https)) {
        try {
            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(u)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return
        } catch (_: Exception) {
        }
    }
}

// MARK: Form building blocks

/** Words in a row: the look's text colour inside Settings, the sky's elsewhere. */
@Composable private fun fg(): Color = if (LocalLookForm.current) LocalLook.current.c.tx else Palette.primary
@Composable private fun fg2(): Color = if (LocalLookForm.current) LocalLook.current.c.tx2 else Palette.secondary
@Composable private fun fg3(): Color = if (LocalLookForm.current) LocalLook.current.c.tx3 else Palette.secondary
@Composable private fun rowText(): TextUnit = if (LocalLookForm.current && LocalLook.current.simple) 21.sp else 17.sp
@Composable private fun valueText(): TextUnit = if (LocalLookForm.current) (if (LocalLook.current.simple) 17.sp else 15.sp) else 17.sp
@Composable private fun subText(): TextUnit = if (LocalLookForm.current && LocalLook.current.simple) 15.sp else 13.sp

@Composable
fun Section(title: String?, footer: String? = null, content: @Composable ColumnScope.() -> Unit) {
    if (LocalLookForm.current) {
        LookSection(title, footer, LocalLook.current, LocalBandsMain.current, content)
        return
    }
    val dark = LocalSkyScheme.current.dark
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp)) {
        if (title != null) {
            Text(title, style = Txt.subheadlineSemibold.copy(fontSize = 17.sp), color = Palette.primary.copy(alpha = 0.85f),
                modifier = Modifier.padding(start = 16.dp, top = 22.dp, bottom = 8.dp))
        } else {
            Spacer(Modifier.height(22.dp))
        }
        Column(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(26.dp))
                .background(if (dark) Color(0xFF1C1C24).copy(alpha = 0.82f) else Color.White.copy(alpha = 0.78f)),
            content = content,
        )
        if (footer != null) {
            Text(footer, style = Txt.footnote, color = Palette.secondary, modifier = Modifier.padding(start = 16.dp, end = 16.dp, top = 8.dp))
        }
    }
}

/**
 * A group in the look (the web's `.v12st .group`): the look's card, hairline border and corner.
 * Colour Bands runs edge to edge with square corners, and on the main page has no card at all.
 */
@Composable
private fun LookSection(title: String?, footer: String?, look: Look, bandsMain: Boolean, content: @Composable ColumnScope.() -> Unit) {
    val c = look.c
    val edge = if (look.bands) 0.dp else Dims.gutter
    val inset: Dp = if (look.bands) 24.dp else 16.dp
    Column(Modifier.fillMaxWidth().padding(horizontal = edge)) {
        if (title != null) {
            Text(title, fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = c.tx2,
                modifier = Modifier.padding(start = inset, end = inset, top = 22.dp, bottom = 8.dp).semantics { heading() })
        } else {
            Spacer(Modifier.height(22.dp))
        }
        val shape = RoundedCornerShape(c.radius)
        val card = when {
            bandsMain -> Modifier
            look.bands -> Modifier.background(c.card)
            else -> Modifier.clip(shape).background(c.card).border(1.dp, c.stroke, shape)
        }
        // Each row draws its hairline below; the last one is trimmed off, so lines sit only between rows.
        Column(
            Modifier.fillMaxWidth().then(card).clipToBounds().layout { m, k ->
                val p = m.measure(k)
                val cut = 1.dp.roundToPx()
                layout(p.width, (p.height - cut).coerceAtLeast(0)) { p.place(0, 0) }
            },
            content = content,
        )
        if (footer != null) {
            Text(footer, fontSize = 13.sp, lineHeight = 17.5.sp, color = c.tx2, modifier = Modifier.padding(start = inset, end = inset, top = 8.dp))
        }
    }
}

@Composable
private fun RowShell(onClick: (() -> Unit)?, description: String? = null, modifier: Modifier = Modifier, content: @Composable RowScope.() -> Unit) {
    val lookForm = LocalLookForm.current
    val look = LocalLook.current
    Column {
        Row(
            Modifier.fillMaxWidth().heightIn(min = if (lookForm && look.simple) 64.dp else 52.dp)
                // A spoken name for the whole row, so a row cut off at the screen's edge still has one.
                .then(if (description != null) Modifier.semantics { contentDescription = description } else Modifier)
                .then(modifier)
                .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
                .padding(horizontal = if (lookForm && look.bands) 24.dp else 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(if (lookForm) 12.dp else 10.dp),
        ) { content() }
        if (lookForm) HorizontalDivider(thickness = 1.dp, color = look.c.sep)
        else HorizontalDivider(Modifier.padding(start = 16.dp), color = Palette.primary.copy(alpha = 0.08f))
    }
}

@Composable
fun ValueRow(label: String, value: String, onClick: (() -> Unit)? = null) = ValueRow(label, value, onClick, chevron = false)

@Composable
internal fun ValueRow(label: String, value: String, onClick: (() -> Unit)?, chevron: Boolean) = RowShell(onClick) {
    Text(label, fontSize = rowText(), color = fg(), modifier = Modifier.weight(1f))
    Text(value, fontSize = valueText(), color = fg2(), maxLines = 2, textAlign = TextAlign.End, modifier = Modifier.widthIn(max = 200.dp))
    if (chevron) Icon(LineIcons.of("chevron-right"), null, Modifier.size(16.dp), tint = fg3())
}

@Composable
fun SwitchRow(label: String, checked: Boolean, sub: String? = null, onChange: (Boolean) -> Unit) = RowShell({ onChange(!checked) }) {
    Column(Modifier.weight(1f)) {
        Text(label, fontSize = rowText(), color = fg())
        if (sub != null) Text(sub, fontSize = subText(), color = fg2(), modifier = Modifier.padding(top = 2.dp))
    }
    // The web's switch: the app's accent when on (peach, or gold in Calm Gold).
    val on = if (LocalLookForm.current) LocalLook.current.appAccent else Palette.success
    Switch(checked, onChange, colors = SwitchDefaults.colors(checkedTrackColor = on, checkedThumbColor = Color.White, checkedBorderColor = Color.Transparent,
        uncheckedTrackColor = fg().copy(alpha = 0.16f), uncheckedThumbColor = Color.White, uncheckedBorderColor = Color.Transparent))
}

@Composable
fun LinkRow(label: String, icon: ImageVector?, onClick: () -> Unit) = LinkRow(label, icon, chevron = true, sub = null, onClick = onClick)

@Composable
private fun LinkRow(label: String, icon: ImageVector?, chevron: Boolean = true, sub: String? = null, onClick: () -> Unit) = RowShell(onClick) {
    if (icon != null) Icon(icon, null, Modifier.size(20.dp), tint = fg())
    Column(Modifier.weight(1f)) {
        Text(label, fontSize = rowText(), color = fg())
        if (sub != null) Text(sub, fontSize = subText(), color = fg2(), modifier = Modifier.padding(top = 2.dp))
    }
    if (chevron) Icon(LineIcons.of("chevron-right"), null, Modifier.size(16.dp), tint = fg3())
}

@Composable
private fun LabelRow(icon: ImageVector, label: String) = RowShell(null) {
    Icon(icon, null, Modifier.size(18.dp), tint = fg().copy(alpha = 0.85f))
    Text(label, fontSize = 13.sp, color = fg(), modifier = Modifier.weight(1f).padding(start = 2.dp))
}

@Composable
private fun StepperRow(label: String, value: String, canDown: Boolean, canUp: Boolean, onDown: () -> Unit, onUp: () -> Unit) = RowShell(null) {
    Text(label, fontSize = rowText(), color = fg(), modifier = Modifier.weight(1f))
    Text(value, fontSize = valueText(), color = fg2())
    Row(Modifier.clip(if (LocalLookForm.current && LocalLook.current.bands) RoundedCornerShape(0.dp) else CircleShape).background(fg().copy(alpha = 0.1f))) {
        Box(Modifier.size(44.dp, 32.dp).clickable(enabled = canDown, onClick = onDown), contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.Remove, tr(R.string.settings_dayEarlier), tint = fg().copy(alpha = if (canDown) 1f else 0.3f))
        }
        Box(Modifier.size(44.dp, 32.dp).clickable(enabled = canUp, onClick = onUp), contentAlignment = Alignment.Center) {
            Icon(Icons.Filled.Add, tr(R.string.settings_dayLater), tint = fg().copy(alpha = if (canUp) 1f else 0.3f))
        }
    }
}

/** A row that shows its value and opens a single-choice list. */
@Composable
fun <T> PickerRow(label: String, value: String, options: List<Pair<String, T>>, selected: T, onPick: (T) -> Unit) {
    var open by remember { mutableStateOf(false) }
    val accent = if (LocalLookForm.current) LocalLook.current.c.accentText else Palette.accent
    RowShell({ open = true }) {
        Text(label, fontSize = rowText(), color = fg())
        Text(value, fontSize = valueText(), color = fg2(), maxLines = 1, modifier = Modifier.weight(1f), textAlign = TextAlign.End)
        Icon(Icons.Filled.UnfoldMore, null, Modifier.size(18.dp), tint = fg3())
    }
    if (open) {
        AlertDialog(
            onDismissRequest = { open = false },
            title = { Text(label) },
            text = {
                LazyColumn {
                    items(options) { (name, v) ->
                        Row(Modifier.fillMaxWidth().clickable { onPick(v); open = false }.padding(vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            RadioButton(v == selected, { onPick(v); open = false }, colors = RadioButtonDefaults.colors(selectedColor = accent))
                            Text(name, style = Txt.subheadline)
                        }
                    }
                }
            },
            confirmButton = { TextButton({ open = false }) { Text(tr(R.string.common_close)) } },
        )
    }
}

/** Hidden switch for testers on a store build: 7 taps on the version in About, until the app closes. */
private object TesterUnlock {
    var taps = 0
    var on by mutableStateOf(false)
}

// MARK: Help us fix things

@Composable
private fun TwoLineRow(title: String, sub: String) = RowShell(null) {
    Column(Modifier.weight(1f)) {
        Text(title, fontSize = rowText(), color = fg())
        Text(sub, fontSize = valueText(), color = fg2())
    }
}

/** Everything a report would hold, shown first. Sent only when the person taps. */
@Composable
private fun ProblemReportPage(state: AppState) {
    val context = LocalContext.current
    androidx.compose.runtime.LaunchedEffect(Unit) {
        com.prayertimesasia.app.data.EventLog.record(context, com.prayertimesasia.app.data.EventLog.Event.REPORT_OPENED)
    }
    val lines = remember(state.prefs) { com.prayertimesasia.app.ui.makers.deviceLines(state, false) }
    val events = com.prayertimesasia.app.data.EventLog.lines(context)
    val report = (listOf(com.prayertimesasia.core.DeviceDetails.text(lines), "", tr(R.string.helpfix_report_events)) +
        events.ifEmpty { listOf(tr(R.string.helpfix_report_noEvents)) }).joinToString("\n")
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(tr(R.string.helpfix_report_intro), style = Txt.subheadline, color = Palette.primary)
        Text(report, style = Txt.footnote.copy(fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace), color = Palette.primary)
        Text(tr(R.string.helpfix_report_never), style = Txt.footnote, color = Palette.secondary)
    }
    Section(null) {
        LinkRow(tr(R.string.helpfix_report_send), null) {
            state.usageAction("tapNote")
            val fields = lines.associate { it.key to it.value }
            val uri = com.prayertimesasia.core.Reviews.noteUrl(
                com.prayertimesasia.core.Reviews.about(com.prayertimesasia.core.Reviews.NoteKind.BROKE), report, fields = fields)
            runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(uri)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
        }
        LinkRow(tr(R.string.helpfix_report_share), null) { shareText(context, report) }
    }
}

private fun shareText(context: android.content.Context, text: String) {
    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
    runCatching { context.startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

/** What lives on this phone, with a copy the person can keep and a way to clear it. */
@Composable
private fun StoredDataPage(state: AppState) {
    val context = LocalContext.current
    var ask by remember { mutableStateOf(false) }
    Section(null, tr(R.string.helpfix_stored_promise)) {
        TwoLineRow(tr(R.string.helpfix_stored_settings), tr(R.string.helpfix_stored_settingsSub))
        TwoLineRow(tr(R.string.helpfix_stored_tracker), tr(R.string.helpfix_stored_trackerSub, "n" to state.prefs.prayedLog.size))
        TwoLineRow(tr(R.string.helpfix_stored_log),
            tr(R.string.helpfix_stored_logSub, "n" to com.prayertimesasia.app.data.EventLog.count(context)))
    }
    Section(null) {
        // The person's own copy. It can hold their saved places, so it is only ever shared by them.
        LinkRow(tr(R.string.helpfix_stored_save), null) { shareText(context, state.prefs.encode()) }
        LinkRow(tr(R.string.helpfix_stored_clear), null) { ask = true }
    }
    if (ask) AlertDialog(
        onDismissRequest = { ask = false },
        title = { Text(tr(R.string.helpfix_stored_clearAsk)) },
        text = { Text(tr(R.string.helpfix_stored_clearBody)) },
        confirmButton = {
            TextButton({
                ask = false
                com.prayertimesasia.app.data.EventLog.clear(context)
                state.clearAllData()
            }) { Text(tr(R.string.helpfix_stored_clearYes)) }
        },
        dismissButton = { TextButton({ ask = false }) { Text(tr(R.string.helpfix_stored_keep)) } },
    )
}


// MARK: Search

private class SearchHit(val title: String, val page: String, val icon: String, val dest: String, val words: String)

private fun fold(s: String): String =
    java.text.Normalizer.normalize(s, java.text.Normalizer.Form.NFD).replace(Regex("\\p{M}+"), "").lowercase()

@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
/** Settings search: a full bar with Cancel, and every setting that matches by name or by common words. */
@Composable
private fun SettingsSearch(state: AppState, query: String, onQuery: (String) -> Unit, onCancel: () -> Unit, go: (String) -> Unit, openPlaces: () -> Unit) {
    val look = LocalLook.current
    val alertsPage = tr(R.string.settings_alertsAlarms)
    val timesPage = tr(R.string.settings_prayerTimes)
    val lookPage = tr(R.string.settings_textTime)
    val homePage = tr(R.string.phone_settings_devicesRowWear)
    val prayerScreen = tr(R.string.phone_settings_prayerScreenLocation)
    val privacyPage = tr(R.string.settings_privacy)
    val index = listOf(
        SearchHit(alertsPage, alertsPage, "alarm-clock", "alerts", "azan adhan athan sound voice notify alarm silent reminder before prayer friday jumaat wake up subuh fajr sahur"),
        SearchHit(tr(R.string.settings_azan), alertsPage, "alarm-clock", "alerts", "azan adhan athan sound voice tone muezzin"),
        SearchHit(tr(R.string.phone_azan_own), alertsPage, "music", "alerts", "azan adhan own recording voice sound"),
        SearchHit(tr(R.string.settings_location), tr(R.string.settings_location), "map-pin", "location", "place city gps auto"),
        SearchHit(tr(R.string.journey_home), prayerScreen, "map-pin", "places", "where is my home postcode set change travel distance"),
        SearchHit(tr(R.string.settings_musafirMode), prayerScreen, "map-pin", "places", "travel traveller shorten jamak qasar journey 81 89 km marhalah"),
        SearchHit(timesPage, timesPage, "clock", "times", "calculation method authority jakim muis kemenag asr shafii hanafi timetable download"),
        SearchHit(tr(R.string.settings_method), timesPage, "clock", "times", "calculation authority angles rules country"),
        SearchHit(tr(R.string.settings_names), timesPage, "clock", "times", "subuh fajr zohor dhuhr asar isyak"),
        SearchHit(tr(R.string.settings_hijriAdjust), timesPage, "clock", "times", "islamic calendar date moon sighting day"),
        SearchHit(tr(R.string.settings_addToCalendar), timesPage, "clock", "times", "calendar export"),
        SearchHit(lookPage, lookPage, "clock", "look", "look style picture theme"),
        SearchHit(tr(R.string.settings_appearance), lookPage, "clock", "look", "dark mode light auto night theme"),
        SearchHit(tr(R.string.settings_biggerText), lookPage, "clock", "look", "font size large readable accessibility"),
        SearchHit(tr(R.string.settings_hour24), lookPage, "clock", "look", "time format 12 hour am pm military"),
        SearchHit(tr(R.string.settings_language), tr(R.string.settings_language), "globe", "language", "english malay bahasa indonesia french turkish arabic urdu bengali"),
        SearchHit(homePage, homePage, "tablet-smartphone", "home", "widget widgets home screen lock screen countdown watch wear os"),
        SearchHit(tr(R.string.settings_funReminders), alertsPage, "sparkles", "alerts", "fun rhyme bulletin surprise playful lines notification text"),
        SearchHit(tr(R.string.travel_followTitle), tr(R.string.settings_location), "map-pin", "location", "location update border johor singapore automatic city change travel"),
        SearchHit(tr(R.string.settings_ramadan), tr(R.string.settings_ramadan), "moon-star", "ramadan", "fasting puasa sahur suhoor iftar berbuka imsak"),
        SearchHit(tr(R.string.settings_trackerOn), tr(R.string.settings_trackerOn), "circle-check", "tracker", "tick log prayed streak ring rest days rug haid nifas"),
        SearchHit(tr(R.string.settings_hadith), tr(R.string.settings_hadith), "book-open", "hadith", "hadith"),
        SearchHit(tr(R.string.settings_movePhone), tr(R.string.settings_movePhone), "arrow-right-left", "move", "transfer backup restore qr export import new phone"),
        SearchHit(privacyPage, privacyPage, "hand", "privacy", "data analytics permission"),
        SearchHit(tr(R.string.phone_settings_shareCounts), privacyPage, "hand", "privacy", "anonymous usage counts analytics telemetry switch off"),
        SearchHit(tr(R.string.settings_phonePermissions), privacyPage, "hand", "privacy", "location notifications allowed access"),
        SearchHit(tr(R.string.settings_help), tr(R.string.settings_help), "circle-question-mark", "help", "faq questions answers"),
        SearchHit(tr(R.string.settings_followUs), tr(R.string.settings_followUs), "user-plus", "follow", "social instagram facebook threads tiktok youtube whatsapp news"),
        SearchHit(tr(R.string.settings_aboutCredits), tr(R.string.settings_aboutCredits), "info", "about", "version credits thanks terms privacy policy"),
    )
    val q = fold(query).trim()
    val tokens = q.split(" ").filter { it.isNotEmpty() }
    val seen = HashSet<String>()
    val results = if (tokens.isEmpty()) emptyList() else index.mapNotNull { h ->
        val name = fold(h.title)
        val words = fold(h.words + " " + h.page)
        var score = 0
        for (t in tokens) {
            score += when {
                name.startsWith(t) -> 6
                name.contains(" $t") -> 5
                name.contains(t) -> 4
                words.split(" ").any { it.startsWith(t) } -> 2
                words.contains(t) -> 1
                else -> return@mapNotNull null
            }
        }
        if (!seen.add(name + h.page)) null else score to h
    }.sortedByDescending { it.first }.map { it.second }
    val suggestions = listOf(R.string.settings_azan, R.string.settings_appearance, R.string.journey_home, R.string.settings_language, R.string.settings_hour24, R.string.settings_widgets)
        .map { tr(it) }
    val focus = remember { androidx.compose.ui.focus.FocusRequester() }
    androidx.compose.runtime.LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }

    Column(Modifier.fillMaxSize()) {
        Row(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter).padding(top = 20.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            androidx.compose.material3.OutlinedTextField(
                value = query, onValueChange = onQuery, singleLine = true,
                leadingIcon = { Icon(Icons.Filled.Search, null) },
                trailingIcon = if (query.isNotEmpty()) {
                    { Icon(LineIcons.of("x"), tr(R.string.common_remove), Modifier.size(20.dp).clickable { onQuery("") }.padding(2.dp)) }
                } else null,
                placeholder = { Text(tr(R.string.search_settings)) },
                shape = if (look.bands) RoundedCornerShape(0.dp) else CircleShape,
                colors = androidx.compose.material3.OutlinedTextFieldDefaults.colors(
                    focusedTextColor = look.c.tx, unfocusedTextColor = look.c.tx, focusedBorderColor = look.c.accentText,
                    cursorColor = look.c.accentText, focusedContainerColor = look.c.tint, unfocusedContainerColor = look.c.tint),
                modifier = Modifier.weight(1f).focusRequester(focus),
            )
            Text(tr(R.string.phone_cancel), fontSize = 17.sp, color = look.c.accentText,
                modifier = Modifier.heightIn(min = 48.dp).clickable(onClick = onCancel).padding(horizontal = 6.dp, vertical = 12.dp))
        }
        LazyColumn(Modifier.fillMaxSize()) {
            if (tokens.isEmpty() || results.isEmpty()) {
                item {
                    if (tokens.isEmpty()) {
                        Text(tr(R.string.search_try), fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, color = look.c.tx2,
                            modifier = Modifier.padding(horizontal = Dims.gutter, vertical = 8.dp))
                    } else {
                        Column(Modifier.fillMaxWidth().padding(horizontal = Dims.gutter, vertical = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(tr(R.string.search_none, "q" to query.trim()), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = look.c.tx, textAlign = TextAlign.Center)
                            Text(tr(R.string.search_noneHelp), fontSize = 15.sp, color = look.c.tx2, textAlign = TextAlign.Center, modifier = Modifier.padding(top = 6.dp))
                        }
                    }
                    androidx.compose.foundation.layout.FlowRow(Modifier.padding(horizontal = Dims.gutter), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        suggestions.forEach { word ->
                            Text(word, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = look.c.tx,
                                modifier = Modifier.padding(bottom = 8.dp).heightIn(min = 48.dp).clip(if (look.bands) RoundedCornerShape(0.dp) else CircleShape)
                                    .background(look.c.tint).clickable { onQuery(word) }.padding(horizontal = 16.dp, vertical = 13.dp))
                        }
                    }
                    if (tokens.isEmpty()) Text(tr(R.string.search_help), fontSize = 13.sp, color = look.c.tx2,
                        modifier = Modifier.padding(horizontal = Dims.gutter, vertical = 12.dp))
                }
            } else {
                item {
                    Text(trCount(R.string.search_found, R.string.search_found_one, results.size),
                        fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, color = look.c.tx2,
                        modifier = Modifier.padding(horizontal = Dims.gutter, vertical = 8.dp))
                }
                item {
                    Section(null) {
                        results.forEachIndexed { i, h ->
                            NavRow(h.title, h.icon, bandIcon(1, i), h.page) {
                                when (h.dest) {
                                    "alerts" -> state.openAlerts()
                                    "places" -> openPlaces()
                                    else -> go(h.dest)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
