package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Surface
import androidx.compose.material3.TextButton
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.wasimaster.wmkeyboard.content.R
import kotlin.math.abs

@Composable
internal fun EqPreferences(bands: List<MediaEqBand>) {
    val context = LocalContext.current
    val limits by MediaEqOptions.limits.collectAsState()
    val inB by MediaEqOptions.inB.collectAsState()
    val preamp by MediaEqOptions.preamp.collectAsState()
    val caption = MaterialTheme.typography.bodySmall
    val heading = MaterialTheme.typography.titleSmall
    val spacing = Modifier.padding(top = 12.dp)
    val peak = bands.maxOf { abs(it.db) }

    Text(stringResource(R.string.wm_eq_compare), spacing, style = heading)
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        for (slot in listOf(false, true)) {
            FilterChip(
                selected = slot == inB,
                onClick = { MediaEqOptions.compare(context, slot) },
                label = { Text(if (slot) "B" else "A") },
            )
        }
    }
    Text(stringResource(R.string.wm_eq_compare_detail), style = caption)

    Text(stringResource(R.string.wm_eq_max_bands), spacing, style = heading)
    FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        for (n in MediaEqLimits.bandChoices) {
            FilterChip(
                selected = n == limits.maxBands,
                enabled = n >= bands.size,
                onClick = { MediaEqOptions.setLimits(context, limits.copy(maxBands = n)) },
                label = { Text(n.toString()) },
            )
        }
    }
    Text(stringResource(R.string.wm_eq_max_db), spacing, style = heading)
    FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        for (db in MediaEqLimits.gainChoices) {
            FilterChip(
                selected = db == limits.maxDb,
                enabled = db >= peak,
                onClick = { MediaEqOptions.setLimits(context, limits.copy(maxDb = db)) },
                label = { Text("±$db dB") },
            )
        }
    }
    Text(stringResource(R.string.wm_eq_limits_detail), style = caption)
    val preampLabel = stringResource(R.string.wm_eq_preamp)
    Text("$preampLabel   ${preamp.toInt()} dB", spacing, style = heading)
    // Commit once after a gesture, including when navigating away mid-edit.
    var pending by remember(context) { mutableStateOf(false) }
    val save = {
        if (pending) {
            MediaEqOptions.savePreamp(context)
            pending = false
        }
    }
    DisposableEffect(context) { onDispose { save() } }
    Slider(
        value = preamp,
        onValueChange = { MediaEqOptions.previewPreamp(it); pending = true },
        onValueChangeFinished = save,
        valueRange = -20f..0f,
        steps = 19,
        modifier = Modifier.semantics { contentDescription = preampLabel },
    )
    if (preamp != 0f) {
        TextButton(onClick = {
            MediaEqOptions.previewPreamp(0f)
            MediaEqOptions.savePreamp(context)
            pending = false
        }) { Text(stringResource(R.string.wm_eq_preamp_zero)) }
    }
    val compensation = MediaEqProfile.normalizedHeadroom(bands).toInt()
    Text(stringResource(R.string.wm_eq_headroom, compensation, compensation + preamp.toInt()), style = caption)
}

@Composable
internal fun EqRouteSettings() {
    val context = LocalContext.current
    val route by MediaEqOptions.route.collectAsState()
    val colors = MaterialTheme.colorScheme
    Surface(
        modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp),
        color = colors.primary.copy(alpha = .08f),
        shape = MaterialTheme.shapes.large,
    ) {
        Column(Modifier.padding(horizontal = 12.dp, vertical = 10.dp)) {
            Text(stringResource(R.string.wm_eq_route), style = MaterialTheme.typography.titleSmall, color = colors.primary)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (choice in EqRoute.entries) {
                    val label = when (choice) {
                        EqRoute.AUTO -> R.string.wm_eq_auto
                        EqRoute.SESSION -> R.string.wm_eq_direct
                        EqRoute.GLOBAL -> R.string.wm_eq_mix
                    }
                    FilterChip(
                        selected = route == choice,
                        onClick = { MediaEqOptions.selectRoute(context, choice) },
                        label = { Text(stringResource(label)) },
                    )
                }
            }
            Text(stringResource(when (route) {
                EqRoute.AUTO -> R.string.wm_eq_route_auto
                EqRoute.SESSION -> R.string.wm_eq_route_direct
                EqRoute.GLOBAL -> R.string.wm_eq_route_mix
            }), style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
        }
    }
}
