package com.prayertimesasia.wear

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.wear.compose.material.PositionIndicator

/**
 * Shown until the watch has times. The watch can set itself up with no phone: from its own
 * location, or a city picked here. With the phone app paired, the phone's times take over.
 */
@Composable
internal fun SetupPage(context: Context) {
    val look = lookOf("centre")
    var finding by remember { mutableStateOf(false) }
    var failed by remember { mutableStateOf(false) }
    val nearWord = stringResource(R.string.setup_near)
    val cities = remember { LocalTimes.cityChoices() }
    val listState = rememberLazyListState()

    fun findMe() {
        finding = true
        failed = false
        LocalTimes.locate(context) { c ->
            finding = false
            if (c == null) failed = true else LocalTimes.use(context, LocalTimes.placeFor(c, nearWord))
        }
    }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) findMe() else failed = true
    }

    Box(Modifier.fillMaxSize().background(WatchBlack)) {
        LazyColumn(
            Modifier.fillMaxSize(),
            state = listState,
            contentPadding = PaddingValues(horizontal = 26.dp, vertical = 30.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            item { Text(stringResource(R.string.setup_title), look.fg, 16.sp, weight = FontWeight.Bold, textAlign = TextAlign.Center) }
            item {
                Chip(
                    if (finding) stringResource(R.string.setup_finding) else stringResource(R.string.setup_use_location),
                    look, primary = true,
                ) {
                    if (finding) return@Chip
                    val has = ContextCompat.checkSelfPermission(context, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
                    if (has) findMe() else ask.launch(Manifest.permission.ACCESS_COARSE_LOCATION)
                }
            }
            if (failed) item {
                Text(stringResource(R.string.setup_no_location), look.fg2, 12.sp, textAlign = TextAlign.Center, maxLines = 8)
            }
            item {
                Text(stringResource(R.string.setup_pick_city), look.fg2, 12.sp, Modifier.padding(top = 6.dp), textAlign = TextAlign.Center)
            }
            items(cities, key = { "${it.name}-${it.country}" }) { city ->
                val country = city.place().countryName ?: city.country
                Chip("${city.name}, $country", look) { LocalTimes.use(context, city.place()) }
            }
            item {
                Text(stringResource(R.string.setup_phone_note), look.fg2, 12.sp, Modifier.padding(top = 8.dp), textAlign = TextAlign.Center, maxLines = 10)
            }
        }
        PositionIndicator(lazyListState = listState)
    }
}

@Composable
internal fun Chip(label: String, look: Look, primary: Boolean = false, onClick: () -> Unit) {
    Box(
        Modifier.fillMaxWidth().heightIn(min = 48.dp)
            .clip(RoundedCornerShape(24.dp))
            .background(if (primary) look.accent else look.rowHighlight)
            .clickable(role = Role.Button, onClickLabel = label, onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 8.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, if (primary) WatchBlack else look.fg, 14.sp, weight = if (primary) FontWeight.SemiBold else FontWeight.Normal, textAlign = TextAlign.Center)
    }
}
