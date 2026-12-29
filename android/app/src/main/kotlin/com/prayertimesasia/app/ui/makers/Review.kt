package com.prayertimesasia.app.ui.makers

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.outlined.Email
import androidx.compose.material.icons.outlined.Place
import androidx.compose.material.icons.outlined.StarOutline
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import com.google.android.play.core.review.ReviewManagerFactory
import com.prayertimesasia.app.AppState
import com.prayertimesasia.app.BuildConfig
import com.prayertimesasia.app.ui.components.Dims
import com.prayertimesasia.app.ui.theme.Palette
import com.prayertimesasia.app.ui.theme.Txt
import com.prayertimesasia.app.ui.today.AppSheet
import com.prayertimesasia.core.DetailLine
import com.prayertimesasia.core.DeviceDetails
import com.prayertimesasia.core.Reviews
import com.prayertimesasia.app.R
import com.prayertimesasia.app.ui.components.tr
import android.os.Build
import java.util.Locale
import kotlinx.coroutines.delay
import java.time.Instant

private fun Context.open(url: String) {
    runCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
}

private fun Context.copy(text: String) {
    (getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager)?.setPrimaryClip(ClipData.newPlainText("Review", text))
}

private tailrec fun Context.activity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.activity()
    else -> null
}

/** "Rate and review": write once, each button copies the words, paste in each place. */
@Composable
fun ReviewContent(state: AppState, openNote: () -> Unit) {
    val context = LocalContext.current
    var words by remember { mutableStateOf(state.prefs.reviewDraft) }
    var copiedFor by remember { mutableStateOf<String?>(null) }
    // Demo `--ez reviewstores true` (screenshots): show the Google Play button before the app is live.
    val links = Reviews.links(Reviews.ON_GOOGLE_PLAY || state.demoShowsStores)
    fun save() { if (state.prefs.reviewDraft != words) state.update { it.copy(reviewDraft = words) } }

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(Dims.gutter), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text("Rate and review", style = Txt.headline, color = Palette.primary)
        Text("A few honest words help other Muslims find the app, and help Ustaz Aarif and the team keep going. Jazakallahu khairan.",
            style = Txt.subheadline, color = Palette.primary)
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Palette.primary.copy(alpha = 0.06f)).padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Step(1, "Write once", "in the box below, in your own words.")
            Step(2, "Tap a place", "to review. We copy your words for you.")
            Step(3, "Tap and hold", "in their review box, then Paste. Come back and do the same for the next one.")
        }
        OutlinedTextField(words, { words = it; copiedFor = null }, Modifier.fillMaxWidth(), minLines = 4, maxLines = 8,
            placeholder = { Text("What has the app helped you with?") })
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Palette.primary.copy(alpha = 0.06f))) {
            links.forEach { link ->
                Row(
                    Modifier.fillMaxWidth().clickable {
                        val text = words.trim()
                        if (text.isNotEmpty()) { context.copy(text); copiedFor = link.id }
                        save()
                        state.update { it.copy(reviewTappedAt = System.currentTimeMillis()) }
                        state.usageAction("tapReview")
                        context.open(link.url)
                    }.padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Icon(if (link.id == "google") Icons.Outlined.Place else Icons.Outlined.StarOutline, null, Modifier.size(22.dp), tint = Palette.sunArc)
                    Column(Modifier.weight(1f)) {
                        Text(link.title, style = Txt.body, color = Palette.primary)
                        Text(if (copiedFor == link.id) "Copied. Tap and hold in the review box, then Paste." else link.subtitle,
                            style = Txt.footnote, color = Palette.secondary)
                    }
                    Icon(Icons.Filled.ChevronRight, null, Modifier.size(20.dp), tint = Palette.secondary)
                }
            }
        }
        Row(
            Modifier.fillMaxWidth().clip(CircleShape).background(Palette.primary.copy(alpha = 0.08f)).clickable { save(); openNote() }
                .padding(vertical = 12.dp),
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Outlined.Email, null, Modifier.size(18.dp), tint = Palette.primary)
            Spacer(Modifier.size(8.dp))
            Text("Something not right? Send a private note", style = Txt.subheadlineSemibold, color = Palette.primary)
        }
        Spacer(Modifier.height(8.dp))
    }
}

@Composable
private fun Step(n: Int, bold: String, rest: String) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("$n.", style = Txt.subheadline.copy(fontWeight = FontWeight.ExtraBold), color = Palette.sunArc)
        Text(buildAnnotatedString {
            withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(bold) }
            append(" ")
            append(rest)
        }, style = Txt.subheadline, color = Palette.primary)
    }
}

/** "A note to the makers": a private note that opens the site's note page, filled in. Device details are off until switched on. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun NoteContent(state: AppState, start: Reviews.NoteKind = Reviews.NoteKind.KIND) {
    val context = LocalContext.current
    var kind by remember { mutableStateOf(start) }
    var text by remember { mutableStateOf("") }
    var sendDetails by remember { mutableStateOf(false) }
    var withCity by remember { mutableStateOf(false) }
    var reply by remember { mutableStateOf(false) }
    var mayShare by remember { mutableStateOf(false) }
    fun yn(b: Boolean) = if (b) "Yes" else "No"
    val lines = deviceLines(state, withCity)
    val shown = if (sendDetails) lines else emptyList()
    val mail = Reviews.noteEmail(kind, text, if (sendDetails) DeviceDetails.text(lines) else null, mayShare, reply)

    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(Dims.gutter), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(tr(R.string.feedback_title), style = Txt.headline, color = Palette.primary)
        Text(tr(R.string.feedback_intro), style = Txt.subheadline, color = Palette.primary)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Reviews.NoteKind.entries.forEach { k ->
                val on = k == kind
                Text(kindLabel(k), style = Txt.subheadlineSemibold, color = if (on) Color.Black.copy(alpha = 0.85f) else Palette.primary,
                    modifier = Modifier.clip(CircleShape).background(if (on) Palette.sunArc else Palette.primary.copy(alpha = 0.06f))
                        .border(1.dp, if (on) Palette.sunArc else Palette.primary.copy(alpha = 0.15f), CircleShape)
                        .clickable { kind = k }.padding(horizontal = 14.dp, vertical = 8.dp))
            }
        }
        OutlinedTextField(text, { text = it }, Modifier.fillMaxWidth(), minLines = 5, maxLines = 10,
            placeholder = { Text(kindHint(kind)) })
        SwitchLine(tr(R.string.feedback_deviceTitle), tr(R.string.feedback_deviceSub), sendDetails) { sendDetails = it }
        if (sendDetails) SwitchLine(tr(R.string.feedback_deviceCity), tr(R.string.feedback_deviceCitySub), withCity) { withCity = it }
        SwitchLine(tr(R.string.feedback_replyTitle), tr(R.string.feedback_replySub), reply) { reply = it }
        if (kind == Reviews.NoteKind.KIND) SwitchLine(tr(R.string.feedback_mayShare), tr(R.string.feedback_mayShareSub), mayShare) { mayShare = it }
        var seeing by remember { mutableStateOf(false) }
        Text(tr(R.string.feedback_deviceSee), style = Txt.subheadlineSemibold, color = Palette.primary,
            modifier = Modifier.clickable { seeing = !seeing }.padding(vertical = 4.dp))
        if (seeing) {
            Text(tr(R.string.feedback_deviceNever), style = Txt.footnote, color = Palette.secondary)
            if (sendDetails) shown.forEach { l ->
                Text(buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(l.label) }
                    append(" ${l.value}")
                }, style = Txt.footnote, color = Palette.primary)
            } else Text(tr(R.string.feedback_deviceOff), style = Txt.footnote, color = Palette.secondary)
        }
        Box(Modifier.fillMaxWidth().clip(CircleShape).background(Palette.sunArc).clickable {
            state.usageAction("tapNote")
            val fields = shown.associate { it.key to it.value } +
                mapOf("note_reply_wanted" to yn(reply), "note_reply_line" to if (reply) DeviceDetails.REPLY_YES else DeviceDetails.REPLY_NO)
            val uri = Reviews.noteUrl(Reviews.about(kind), mail.second, fields = fields)
            runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(uri)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
        }.padding(vertical = 14.dp), contentAlignment = Alignment.Center) {
            Text(tr(R.string.feedback_sendNote), style = Txt.bodySemibold, color = Color.Black.copy(alpha = 0.85f))
        }
        Text(tr(R.string.feedback_goesToForm), style = Txt.footnote, color = Palette.secondary)
        Spacer(Modifier.height(8.dp))
    }
}

@Composable
private fun kindLabel(k: Reviews.NoteKind): String = tr(when (k) {
    Reviews.NoteKind.KIND -> R.string.feedback_kind
    Reviews.NoteKind.IDEA -> R.string.feedback_idea
    Reviews.NoteKind.TIME -> R.string.feedback_time
    Reviews.NoteKind.BROKE -> R.string.feedback_broke
})

@Composable
private fun kindHint(k: Reviews.NoteKind): String = tr(when (k) {
    Reviews.NoteKind.KIND -> R.string.feedback_kindHint
    Reviews.NoteKind.IDEA -> R.string.feedback_ideaHint
    Reviews.NoteKind.TIME -> R.string.feedback_timeHint
    Reviews.NoteKind.BROKE -> R.string.feedback_brokeHint
})

@Composable
private fun SwitchLine(label: String, sub: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().clickable { onChange(!checked) }, verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(label, style = Txt.body, color = Palette.primary)
            Text(sub, style = Txt.footnote, color = Palette.secondary)
        }
        Switch(checked, onChange)
    }
}

/**
 * One small quiet line at the bottom of Prayer, Qibla and Masjid. It opens the same note form as
 * Settings, Tell us, already pointed at the right choice.
 */
@Composable
fun TellUsLine(state: AppState, kind: Reviews.NoteKind, color: Color = Palette.primary.copy(alpha = 0.75f)) {
    var show by remember { mutableStateOf(false) }
    val label = tr(R.string.settings_looksWrongTellUs)
    Box(Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable(onClickLabel = label) { show = true }, contentAlignment = Alignment.Center) {
        Text(label, style = Txt.footnote.copy(fontWeight = FontWeight.SemiBold), color = color, textAlign = TextAlign.Center)
    }
    if (show) AppSheet({ show = false }) { NoteContent(state, kind) }
}

/**
 * Once ever, after ten separate days of use and never close to a prayer: one quiet line
 * asking for a review. Closing it or using it ends it. Opens its own sheets.
 */
@Composable
fun ReviewLine(state: AppState, now: Instant, current: Instant?, next: Instant?) {
    var sheet by remember { mutableStateOf<String?>(null) }
    val p = state.prefs
    if (!p.noteCardDone && p.reviewTappedAt == 0L && Reviews.isCalm(p.openDayCount, 10, now, current, next)) {
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(24.dp)).background(Palette.primary.copy(alpha = 0.08f))
                .border(1.dp, Palette.primary.copy(alpha = 0.1f), RoundedCornerShape(24.dp))
                .padding(start = 14.dp, end = 8.dp, top = 8.dp, bottom = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Icon(Icons.Outlined.StarOutline, null, Modifier.size(20.dp), tint = Palette.sunArc)
            Text("Enjoying the app? A short review helps other Muslims find it.", style = Txt.subheadlineSemibold,
                color = Palette.primary, maxLines = 3, modifier = Modifier.weight(1f))
            Text("Review", style = Txt.subheadline.copy(fontWeight = FontWeight.Bold), color = Color.Black.copy(alpha = 0.8f),
                modifier = Modifier.clip(CircleShape).background(Palette.sunArc).clickable {
                    state.update { it.copy(noteCardDone = true) }; sheet = "review"
                }.padding(horizontal = 14.dp, vertical = 8.dp))
            Box(Modifier.size(24.dp).clip(CircleShape).clickable(onClickLabel = "Not now") {
                state.update { it.copy(noteCardDone = true) }
            }, contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Close, "Not now", Modifier.size(14.dp), tint = Palette.primary.copy(alpha = 0.6f))
            }
        }
    }
    when (sheet) {
        "review" -> AppSheet({ sheet = null }) { ReviewContent(state) { sheet = "note" } }
        "note" -> AppSheet({ sheet = null }) { NoteContent(state) }
    }
}

/** Google Play's own star box, at a calm moment, rarely (see Reviews.mayAskForStars). Play decides if it shows. */
@Composable
fun StarBoxAsker(state: AppState, current: Instant?, next: Instant?) {
    val context = LocalContext.current
    LaunchedEffect(Unit) {
        delay(6_000)
        if (!state.sideEffects) return@LaunchedEffect
        val now = Instant.now()
        if (!Reviews.mayAskForStars(state.prefs, now, current, next)) return@LaunchedEffect
        val activity = context.activity() ?: return@LaunchedEffect
        state.update { it.copy(starBoxAskedAt = now.toEpochMilli()) }
        // Phones without Google Play (Huawei) have no star box; skip quietly there.
        runCatching {
            val manager = ReviewManagerFactory.create(activity)
            manager.requestReviewFlow().addOnCompleteListener { task ->
                if (task.isSuccessful) runCatching { manager.launchReviewFlow(activity, task.result) }
            }
        }
    }
}

/** The device lines shown and sent. Also used by Settings, Help us fix things, so the report shows the very same lines. */
fun deviceLines(state: AppState, withCity: Boolean): List<DetailLine> {
    val context = state.context
    val p = state.prefs
    val r = state.resolver
    val metrics = context.resources.displayMetrics
    val lastProblem = LastProblem.read(context)
    fun yn(b: Boolean) = if (b) "Yes" else "No"
    return DeviceDetails.lines(DeviceDetails.Input(
        product = "Android app", version = BuildConfig.VERSION_NAME, system = "Android ${Build.VERSION.RELEASE}",
        language = Locale.getDefault().toLanguageTag(), screen = "${metrics.widthPixels} by ${metrics.heightPixels}",
        alerts = yn(androidx.core.app.NotificationManagerCompat.from(context).areNotificationsEnabled()),
        look = p.todayStyle.name.lowercase(), theme = p.appearance.name.lowercase(), largeText = p.largeText,
        countryCode = state.resolver.activePlace?.countryCode, city = if (withCity) state.resolver.activePlace?.name else null,
        lastProblem = lastProblem,
        more = listOf(
            DetailLine("device_alerts_on", "Alerts switched on", yn(p.notificationsEnabled)),
            DetailLine("device_alert_prayers", "Prayers with alerts", p.notifyPrayers.size.toString()),
            DetailLine("device_azan", "Azan", if (p.azanSound) "${p.azanVoice}, ${if (p.azanFull) "full" else "short"}" else "Off"),
            DetailLine("device_method", "Calculation", r.method.shortName),
            DetailLine("device_source", "Times from", r.sourceShort),
            DetailLine("device_place_zone", "Place time zone", r.zone.id),
            DetailLine("device_phone_zone", "Phone time zone", java.time.ZoneId.systemDefault().id),
            DetailLine("device_tracker", "Prayer tracker", yn(p.trackerEnabled)),
        )))
}
