package com.wasimaster.wmkeyboard.core.media.eq

import android.os.Build
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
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
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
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

/** Keep continuous edits live. Commit only the final value, including when
 * the user leaves the panel before the slider can dispatch its finish event. */
internal class EqGainGesture(private val hz: Int, private val quick: Boolean, private val save: () -> Unit) {
    private var pending = false

    fun preview(gain: Float) {
        val current = MediaEqState.bands.value
        val i = current.indexOfFirst { it.hz == hz && it.quick == quick }
        val db = gain.roundToInt().coerceIn(-MediaEqProfile.MAX_DB, MediaEqProfile.MAX_DB)
        if (i < 0 || current[i].db == db) return
        val next = current.toMutableList()
        next[i] = current[i].copy(db = db)
        if (MediaEqState.previewMove(current, next)) pending = true
    }

    fun finish() {
        if (!pending) return
        pending = false
        save()
    }
}

@Composable
internal fun rememberEqGainGesture(band: MediaEqBand): EqGainGesture {
    val context = LocalContext.current
    val gesture = remember(context, band.hz, band.quick) {
        EqGainGesture(band.hz, band.quick) { MediaEqState.persist(context) }
    }
    DisposableEffect(gesture) { onDispose { gesture.finish() } }
    return gesture
}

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
            Text(
                stringResource(status.panelLabel(playing)),
                color = textColor,
                modifier = Modifier.weight(1f).semantics { liveRegion = LiveRegionMode.Polite },
            )
            EqPower(accent)
        }
        if (!advanced) {
            TextButton(onClick = openSettings) { Text(stringResource(R.string.wm_eq_settings), color = accent) }
        }
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            for (preset in MediaEqPreset.entries) {
                FilterChip(
                    selected = MediaEqProfile.matches(bands, preset),
                    onClick = {
                        MediaEqState.update(context, MediaEqProfile.withPreset(MediaEqState.bands.value, preset))
                    },
                    label = { Text(stringResource(when (preset) {
                        MediaEqPreset.FLAT -> R.string.wm_eq_flat
                        MediaEqPreset.BASS -> R.string.wm_eq_bass
                        MediaEqPreset.SOFT -> R.string.wm_eq_soft
                    })) },
                )
            }
            if (!advanced && favorite != null) {
                FilterChip(
                    selected = favorite == bands,
                    onClick = { favorite?.let { MediaEqState.update(context, it) } },
                    label = { Text(stringResource(R.string.wm_eq_mine)) },
                )
            }
        }
        if (!advanced) {
            for ((index, band) in bands.filter { it.quick }.withIndex()) {
                val hz = band.hz
                val label = when (index) {
                    0 -> R.string.wm_eq_lows
                    1 -> R.string.wm_eq_mids
                    else -> R.string.wm_eq_highs
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column {
                        Text(stringResource(label), color = textColor)
                        Text("$hz Hz", color = textColor, style = MaterialTheme.typography.labelSmall)
                    }
                    val gesture = rememberEqGainGesture(band)
                    Slider(
                        band.db.toFloat(),
                        onValueChange = gesture::preview,
                        onValueChangeFinished = gesture::finish,
                        valueRange = -6f..6f,
                        steps = 11,
                        colors = SliderDefaults.colors(thumbColor = accent, activeTrackColor = accent),
                        modifier = Modifier.weight(1f),
                    )
                    Text(stringResource(R.string.wm_eq_db, band.db), color = textColor)
                }
            }
        } else {
            NamedEqPresetSettings(bands, textColor)
            SettingsBandList(bands, textColor, accent) { MediaEqState.update(context, it) }
        }
    }
}

@Composable
private fun SettingsBandList(
    bands: List<MediaEqBand>,
    textColor: Color,
    accent: Color,
    update: (List<MediaEqBand>) -> Unit,
) {
    var editHz by rememberSaveable { mutableStateOf<Int?>(null) }
    var adding by rememberSaveable { mutableStateOf(false) }
    val editing = bands.firstOrNull { it.hz == editHz }
    val hasRoom = bands.count { !it.quick } < MediaEqProfile.MAX_CUSTOM
    val dismiss: () -> Unit = { editHz = null; adding = false }

    Text(stringResource(R.string.wm_eq_bands), color = textColor, style = MaterialTheme.typography.titleSmall)
    for (band in bands.sortedBy { it.hz }) {
        Row(
            modifier = Modifier.fillMaxWidth()
                .clickable(
                    role = Role.Button,
                    onClickLabel = stringResource(R.string.wm_eq_edit, band.hz),
                    onClick = { editHz = band.hz; adding = false },
                )
                .heightIn(min = 48.dp)
                .padding(horizontal = 12.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text("${band.hz} Hz", color = textColor)
            Text(stringResource(R.string.wm_eq_db, band.db), color = textColor)
        }
    }
    if (!hasRoom) Text(stringResource(R.string.wm_eq_full), color = textColor)
    TextButton(enabled = hasRoom, onClick = { editHz = null; adding = true }) {
        Text(stringResource(R.string.wm_eq_add), color = if (hasRoom) accent else textColor.copy(alpha = .42f))
    }
    if (adding || editing != null) {
        EqBandEditor(editing, bands, textColor, dismiss) commit@{ replacement ->
            val current = MediaEqState.bands.value
            if (editing != null && current.firstOrNull { it.hz == editing.hz } != editing) return@commit
            if (replacement != null && MediaEqProfile.validate(
                    replacement.hz.toString(), replacement.db.toString(), current, editing?.hz,
                ) != null
            ) return@commit
            val withoutPrevious = current.filterNot { it.hz == editing?.hz }
            update(withoutPrevious + listOfNotNull(replacement))
            dismiss()
        }
    }
}

@Composable
private fun EqBandEditor(
    band: MediaEqBand?,
    bands: List<MediaEqBand>,
    textColor: Color,
    dismiss: () -> Unit,
    commit: (MediaEqBand?) -> Unit,
) {
    var hz by rememberSaveable(band?.hz) { mutableStateOf(band?.hz?.toString().orEmpty()) }
    var db by rememberSaveable(band?.hz) { mutableStateOf(band?.db?.toString() ?: "0") }
    val initialDb = rememberSaveable(band?.hz) { band?.db ?: 0 }
    val changedElsewhere = band != null && band.db != initialDb
    var frequencyTouched by rememberSaveable(band?.hz) { mutableStateOf(false) }
    val fixed = band?.quick == true
    val candidate = if (band == null) {
        sequenceOf(500, 60, 3500, 250, 1000, 12000).firstOrNull { candidateHz -> bands.none { it.hz == candidateHz } }
    } else null
    val error = MediaEqProfile.validate(hz, db, bands, band?.hz)
    val next = if (error == null) MediaEqBand(hz.toInt(), db.toInt(), quick = fixed) else null
    val showError = error != null && (error != MediaEqProfile.InvalidBand.EMPTY || frequencyTouched)
    AlertDialog(
        onDismissRequest = dismiss,
        title = {
            Text(
                if (band == null) stringResource(R.string.wm_eq_add)
                else stringResource(R.string.wm_eq_edit, band.hz),
            )
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                if (band == null) Text(stringResource(R.string.wm_eq_custom), color = textColor)
                if (!fixed) {
                    OutlinedTextField(
                        value = hz,
                        onValueChange = { hz = it.take(5); frequencyTouched = true },
                        modifier = Modifier.fillMaxWidth(),
                        singleLine = true,
                        label = { Text(stringResource(R.string.wm_eq_hz)) },
                        supportingText = if (candidate != null && hz.isEmpty()) ({
                            Text(stringResource(R.string.wm_eq_frequency_example, candidate))
                        }) else null,
                        isError = showError && error != MediaEqProfile.InvalidBand.GAIN,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    )
                }
                OutlinedTextField(
                    value = db,
                    onValueChange = { db = it.take(3) },
                    modifier = Modifier.fillMaxWidth(),
                    singleLine = true,
                    label = { Text(stringResource(R.string.wm_eq_gain)) },
                    isError = error == MediaEqProfile.InvalidBand.GAIN,
                )
                if (error != null) {
                    Text(
                        stringResource(error.label()),
                        color = if (showError) MaterialTheme.colorScheme.error else textColor,
                        modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                    )
                }
                if (changedElsewhere) {
                    Text(
                        stringResource(R.string.wm_eq_band_changed),
                        color = MaterialTheme.colorScheme.error,
                        modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                    )
                }
                if (band != null && !fixed) {
                    TextButton(enabled = !changedElsewhere, onClick = { commit(null) }) {
                        Text(stringResource(R.string.wm_eq_remove))
                    }
                }
            }
        },
        confirmButton = {
            TextButton(enabled = !changedElsewhere && next != null && next != band, onClick = { next?.let(commit) }) {
                Text(stringResource(if (band == null) R.string.wm_eq_add else R.string.wm_eq_save))
            }
        },
        dismissButton = {
            TextButton(onClick = dismiss) { Text(stringResource(R.string.wm_eq_back)) }
        },
    )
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
