package com.wasimaster.wmkeyboard.core.media.eq

import android.os.Build
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.FilterChip
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.TextButton
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.padding
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.wasimaster.wmkeyboard.content.R
import kotlin.math.roundToInt

@Composable
fun MediaEqControls(
    accent: Color,
    textColor: Color,
    advanced: Boolean,
    openSettings: () -> Unit = {},
) {
    val context = LocalContext.current
    LaunchedEffect(context) { MediaEqState.load(context); MediaEqState.refresh?.invoke() }
    val bands by MediaEqState.bands.collectAsState()
    val playing by MediaEqState.playing.collectAsState()
    val favorite by MediaEqState.favorite.collectAsState()
    val status by MediaEqState.status.collectAsState()
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        if (Build.VERSION.SDK_INT < 28) {
            Text(stringResource(R.string.wm_eq_android), color = textColor)
            return@Column
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(if (playing && status == MediaEqStatus.WAITING) R.string.wm_eq_playback else status.label()), color = textColor, modifier = Modifier.weight(1f))
            EqPower(accent)
        }
        if (!advanced) {
            TextButton(onClick = openSettings) { Text(stringResource(R.string.wm_eq_settings), color = accent) }
        }
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            for (preset in MediaEqPreset.entries) {
                val presetBands = MediaEqProfile.preset(preset)
                val quick = bands.filter { it.hz in MediaEqProfile.quickFrequencies }
                FilterChip(
                    selected = presetBands == quick,
                    onClick = { MediaEqState.update(context, MediaEqProfile.withPreset(bands, preset)) },
                    label = { Text(stringResource(when (preset) {
                        MediaEqPreset.FLAT -> R.string.wm_eq_flat
                        MediaEqPreset.BASS -> R.string.wm_eq_bass
                        MediaEqPreset.SOFT -> R.string.wm_eq_soft
                    })) },
                )
            }
            if (favorite != null) {
                FilterChip(
                    selected = favorite == bands,
                    onClick = { favorite?.let { MediaEqState.update(context, it) } },
                    label = { Text(stringResource(R.string.wm_eq_mine)) },
                )
            }
        }
        for ((index, hz) in MediaEqProfile.quickFrequencies.withIndex()) {
            val band = bands.first { it.hz == hz }
            val label = when (index) {
                0 -> R.string.wm_eq_lows
                1 -> R.string.wm_eq_mids
                else -> R.string.wm_eq_highs
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(label), color = textColor)
                Slider(
                    band.db.toFloat(),
                    onValueChange = { gain -> MediaEqState.update(context, bands.map {
                        if (it.hz == hz) it.copy(db = gain.roundToInt()) else it
                    }) },
                    valueRange = -6f..6f,
                    steps = 11,
                    colors = SliderDefaults.colors(thumbColor = accent, activeTrackColor = accent),
                    modifier = Modifier.weight(1f),
                )
                Text(stringResource(R.string.wm_eq_db, band.db), color = textColor)
            }
        }
        if (advanced) {
            TextButton(onClick = { MediaEqState.savePreset(context) }, enabled = favorite != bands) {
                Text(stringResource(if (favorite == bands) R.string.wm_eq_saved else R.string.wm_eq_save_preset))
            }
            Text(stringResource(R.string.wm_eq_custom), color = textColor)
            val custom = bands.filterNot { it.hz in MediaEqProfile.quickFrequencies }
            for (band in custom) {
                EqBandEditor(band, bands, textColor, accent) { replacement ->
                    MediaEqState.update(context, bands.filter { it.hz != band.hz } + listOfNotNull(replacement))
                }
            }
            if (custom.size == MediaEqProfile.MAX_CUSTOM) Text(stringResource(R.string.wm_eq_full), color = textColor)
            if (custom.size < MediaEqProfile.MAX_CUSTOM) EqBandEditor(null, bands, textColor, accent) { added ->
                if (added != null) MediaEqState.update(context, bands + added)
            }
        }
    }
}

@Composable
private fun EqBandEditor(
    band: MediaEqBand?,
    bands: List<MediaEqBand>,
    textColor: Color,
    accent: Color,
    commit: (MediaEqBand?) -> Unit,
) {
    var hz by remember(band) { mutableStateOf(band?.hz?.toString().orEmpty()) }
    var db by remember(band) { mutableStateOf(band?.db?.toString() ?: "0") }
    val error = MediaEqProfile.validate(hz, db, bands, band?.hz)
    val next = if (error == null) MediaEqBand(hz.toInt(), db.toInt()) else null
    Column {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            OutlinedTextField(hz, { hz = it.take(5) }, modifier = Modifier.weight(1f), singleLine = true,
                label = { Text(stringResource(R.string.wm_eq_hz), color = textColor) },
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number))
            OutlinedTextField(db, { db = it.take(3) }, modifier = Modifier.weight(1f), singleLine = true,
                label = { Text(stringResource(R.string.wm_eq_gain), color = textColor) })
        }
        if (error != null) Text(stringResource(error.label()), color = textColor)
        Row {
            TextButton(enabled = next != null && next != band, onClick = {
                next?.let { commit(it); if (band == null) { hz = ""; db = "0" } }
            }) { Text(stringResource(if (band == null) R.string.wm_eq_add else R.string.wm_eq_save), color = if (next != null && next != band) accent else textColor.copy(alpha = .42f)) }
            if (band != null) TextButton(onClick = { commit(null) }) {
                Text(stringResource(R.string.wm_eq_remove), color = accent)
            }
        }
    }
}

internal fun MediaEqStatus.label(): Int = when (this) {
    MediaEqStatus.OFF -> R.string.wm_eq_off
    MediaEqStatus.STARTING -> R.string.wm_eq_starting
    MediaEqStatus.WAITING -> R.string.wm_eq_waiting
    MediaEqStatus.ATTACHED -> R.string.wm_eq_attached
    MediaEqStatus.EFFECT_UNAVAILABLE -> R.string.wm_eq_unavailable
    MediaEqStatus.START_FAILED -> R.string.wm_eq_start_failed
}

internal fun MediaEqProfile.InvalidBand.label(): Int = when (this) {
    MediaEqProfile.InvalidBand.EMPTY -> R.string.wm_eq_empty
    MediaEqProfile.InvalidBand.FREQUENCY -> R.string.wm_eq_invalid_hz
    MediaEqProfile.InvalidBand.GAIN -> R.string.wm_eq_invalid_db
    MediaEqProfile.InvalidBand.DUPLICATE -> R.string.wm_eq_duplicate
    MediaEqProfile.InvalidBand.FULL -> R.string.wm_eq_full
}

@Composable
fun EqPower(accent: Color) {
    val context = LocalContext.current
    val status by MediaEqState.status.collectAsState()
    val off = status == MediaEqStatus.OFF || status == MediaEqStatus.START_FAILED
    val description = stringResource(if (off) R.string.wm_eq_start else R.string.wm_eq_stop)
    Switch(
        checked = !off,
        onCheckedChange = { if (it) MediaEqState.start(context) else MediaEqState.stop(context) },
        enabled = status != MediaEqStatus.STARTING && Build.VERSION.SDK_INT >= 28,
        colors = SwitchDefaults.colors(checkedTrackColor = accent),
        modifier = Modifier.padding(horizontal = 4.dp).semantics { contentDescription = description },
    )
}
