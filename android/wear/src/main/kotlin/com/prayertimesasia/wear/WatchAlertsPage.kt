package com.prayertimesasia.wear

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.PositionIndicator

/**
 * The last page: "Alerts on this watch", one switch. On, the watch buzzes at each prayer by
 * itself (WatchAlerts) and the phone's prayer alerts stop coming to this watch.
 */
@Composable
fun WatchAlertsPage(look: Look) {
    val context = LocalContext.current
    var on by remember { mutableStateOf(WatchAlerts.isOn(context)) }
    var canNotify by remember { mutableStateOf(notifyAllowed(context)) }
    val askNotify = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        canNotify = granted
    }
    val title = stringResource(R.string.watch_alerts_title)
    val state = stringResource(if (on) R.string.watch_alerts_on else R.string.watch_alerts_off)
    val scroll = rememberScrollState()

    Box(
        Modifier.fillMaxSize().background(WatchBlack),
        contentAlignment = Alignment.Center,
    ) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(scroll, enabled = scroll.maxValue in 1 until Int.MAX_VALUE).padding(horizontal = 26.dp, vertical = 40.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(
                Modifier.fillMaxWidth().heightIn(min = 48.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .background(look.rowHighlight)
                    .clickable(role = Role.Switch) {
                        on = !on
                        WatchAlerts.setOn(context, on)
                        if (on && !canNotify && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            askNotify.launch(android.Manifest.permission.POST_NOTIFICATIONS)
                        }
                    }
                    .padding(horizontal = 12.dp, vertical = 10.dp)
                    .semantics(mergeDescendants = true) {
                        contentDescription = title
                        stateDescription = state
                    },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(title, look.fg, 14.sp, Modifier.weight(1f), FontWeight.SemiBold, maxLines = 4)
                Box(
                    Modifier.clip(RoundedCornerShape(12.dp))
                        .background(if (on) look.accent else look.rowHighlight)
                        .padding(horizontal = 8.dp, vertical = 3.dp),
                ) {
                    Text(state, if (on) WatchBlack else look.fg2, 12.sp, weight = FontWeight.Bold, maxLines = 1)
                }
            }
            Text(stringResource(R.string.watch_alerts_note), look.fg2, 12.sp, textAlign = TextAlign.Center, maxLines = 14)
            if (on && !canNotify) {
                Text(stringResource(R.string.watch_alerts_no_notify), look.accent, 12.sp, textAlign = TextAlign.Center, maxLines = 10)
            }
            if (on && !WatchAlerts.canExact(context) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val label = stringResource(R.string.watch_alerts_exact)
                Row(
                    Modifier.heightIn(min = 48.dp).clip(RoundedCornerShape(24.dp))
                        .background(look.rowHighlight)
                        .clickable(role = Role.Button, onClickLabel = label) {
                            runCatching {
                                context.startActivity(
                                    Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:" + context.packageName))
                                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                                )
                            }
                        }
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Box(Modifier.size(6.dp).clip(CircleShape).background(look.accent))
                    Text(label, look.fg, 12.sp, weight = FontWeight.SemiBold, maxLines = 1)
                }
            }
        }
        PositionIndicator(scrollState = scroll)
    }
}

private fun notifyAllowed(context: android.content.Context): Boolean =
    Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
        context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
