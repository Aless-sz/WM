package com.wasimaster.wmkeyboard.core.media.eq

import android.os.Build
import android.view.HapticFeedbackConstants
import androidx.compose.ui.platform.LocalView
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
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
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.wasimaster.wmkeyboard.content.R
import kotlin.math.roundToInt

/** Keep continuous edits live. Commit only the final value, including when
 * the user leaves the panel before the slider can dispatch its finish event. */
internal class EqGainGesture(
    private val hz: Int,
    private val quick: Boolean,
    private val onZero: () -> Unit = {},
    private val save: () -> Unit,
) {
    private var pending = false
    var dragging by mutableStateOf(false)
        private set
    private var expected: List<MediaEqBand>? = null

    fun preview(gain: Float) {
        val current = MediaEqState.bands.value
        if (expected != null && current != expected) return
        val i = current.indexOfFirst { it.hz == hz && it.quick == quick }
        val maxDb = MediaEqOptions.limits.value.maxDb
        if (i < 0) return
        val db = touchGain(gain, current[i].db, maxDb)
        if (current[i].db == db) return
        val next = current.toMutableList()
        next[i] = current[i].copy(db = db)
        if (MediaEqState.previewMove(current, next)) {
            pending = true
            dragging = true
            expected = next
            if (db == 0f) onZero()
        }
    }

    fun finish() {
        if (!pending) return
        pending = false
        dragging = false
        expected = null
        save()
    }
}

// A pointer owns its slider until release. Interpolation only changes display,
// never the live band or the effect.
@Composable
internal fun displayedGain(band: MediaEqBand, gesture: EqGainGesture, motion: Boolean): Float {
    val direct = gesture.dragging || !motion
    val visual by animateFloatAsState(
        targetValue = band.db,
        animationSpec = if (direct) snap() else tween(145),
        label = "eqGain",
    )
    return if (direct) band.db else visual
}

@Composable
internal fun rememberEqGainGesture(band: MediaEqBand): EqGainGesture {
    val context = LocalContext.current
    val view = LocalView.current
    val gesture = remember(context, view, band.hz, band.quick) {
        EqGainGesture(band.hz, band.quick, onZero = {
            view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
        }) { MediaEqState.persist(context) }
    }
    DisposableEffect(gesture) { onDispose { gesture.finish() } }
    return gesture
}

@Composable
fun MediaEqControls(
    accent: Color,
    textColor: Color,
    advanced: Boolean,
    helpIcon: ImageVector? = null,
    reduceMotion: Boolean = false,
    presetFiles: @Composable (Boolean) -> Unit = {},
    openSettings: () -> Unit = {},
) {
    val context = LocalContext.current
    LaunchedEffect(context) { MediaEqState.load(context); MediaEqState.refresh?.invoke() }
    val bands by MediaEqState.bands.collectAsState()
    val limits by MediaEqOptions.limits.collectAsState()
    val playing by MediaEqState.playing.collectAsState()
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
        if (advanced) EqRouteSettings()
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
                        displayedGain(band, gesture, !reduceMotion),
                        onValueChange = gesture::preview,
                        onValueChangeFinished = gesture::finish,
                        valueRange = -limits.maxDb.toFloat()..limits.maxDb.toFloat(),
                        steps = 0,
                        colors = SliderDefaults.colors(thumbColor = accent, activeTrackColor = accent),
                        modifier = Modifier.weight(1f),
                    )
                    Text(stringResource(R.string.wm_eq_db, band.db), color = textColor)
                }
            }
        } else {
            SettingsBandEditor(bands, textColor, accent, helpIcon, reduceMotion) { MediaEqState.update(context, it) }
            HorizontalDivider(Modifier.padding(vertical = 10.dp))
            NamedEqPresetSettings(bands, textColor, presetFiles, reduceMotion)
            HorizontalDivider(Modifier.padding(top = 10.dp))
            EqPreferences(bands)
            HorizontalDivider(Modifier.padding(vertical = 10.dp))
            MediaEqDiagnosticsView()
        }
    }
}

@Composable
private fun SettingsBandEditor(
    bands: List<MediaEqBand>,
    textColor: Color,
    accent: Color,
    helpIcon: ImageVector?,
    reduceMotion: Boolean,
    update: (List<MediaEqBand>) -> Unit,
) {
    val context = LocalContext.current
    val limits by MediaEqOptions.limits.collectAsState()
    val graph by MediaEqOptions.graph.collectAsState()
    var selected by rememberSaveable { mutableStateOf(160) }
    var editSpec by rememberSaveable { mutableStateOf<IntArray?>(null) }
    var adding by rememberSaveable { mutableStateOf(false) }
    val editing = editSpec?.let { MediaEqBand(it[0], it[1] / 10f, quick = it[2] == 1) }
    val hasRoom = bands.size < MediaEqLimits.bandChoices.last()
    val dismiss: () -> Unit = { editSpec = null; adding = false }
    val edit: (MediaEqBand) -> Unit = {
        editSpec = intArrayOf(it.hz, (it.db * 10).roundToInt(), if (it.quick) 1 else 0)
        adding = false
    }
    val surface = MaterialTheme.colorScheme.surfaceContainerHighest
    Row(verticalAlignment = Alignment.CenterVertically) {
        Row(Modifier.weight(1f).horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            for (showGraph in listOf(false, true)) {
                FilterChip(
                    selected = graph == showGraph,
                    onClick = { MediaEqOptions.showGraph(context, showGraph) },
                    label = { Text(stringResource(if (showGraph) R.string.wm_eq_graph else R.string.wm_eq_bands)) },
                )
            }
        }
        EqHelpButton(graph, helpIcon, reduceMotion)
    }
    // Give the shared editor a finite height inside the scrolling settings page.
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        val width = (maxWidth / bands.size).coerceIn(68.dp, 112.dp)
        Column(
            Modifier.fillMaxWidth().height(232.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            if (graph) BandGraph(bands, accent, textColor, surface, selected, { selected = it }, update, !reduceMotion, edit)
            else VerticalBands(bands, width, accent, textColor, !reduceMotion, edit)
        }
    }
    if (!hasRoom) Text(MediaEqProfile.InvalidBand.FULL.message(limits.forManualEdit()), color = textColor)
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(stringResource(R.string.wm_eq_usage, bands.size, MediaEqLimits.bandChoices.last(), limits.maxDb),
            Modifier.weight(1f), color = textColor, style = MaterialTheme.typography.labelMedium)
        TextButton(enabled = hasRoom, onClick = { editSpec = null; adding = true }) {
            Text(stringResource(R.string.wm_eq_add), color = if (hasRoom) accent else textColor.copy(alpha = .42f))
        }
    }
    var adapting by remember { mutableStateOf<EqDraft?>(null) }
    val store = remember(context) { NamedEqPresets.open(context) }
    TextButton(onClick = {
        adapting = EqDraft(bands, store.snapshot.value.selected, MediaEqOptions.inB.value)
    }) { Text(stringResource(R.string.wm_eq_adapt)) }
    adapting?.let { source ->
        AlertDialog(
            onDismissRequest = { adapting = null },
            text = {
                EqBandAdapter(store, source, accent, textColor, surface) { adapting = null }
            },
            confirmButton = {},
        )
    }
    if (adding || editing != null) {
        EqBandEditor(editing, bands, textColor, dismiss) commit@{ replacement ->
            val current = MediaEqState.bands.value
            if (editing != null && current.firstOrNull { it.hz == editing.hz } != editing) return@commit
            if (replacement != null && MediaEqProfile.validate(
                    replacement.hz.toString(), replacement.db.toString(), current, editing?.hz, MediaEqOptions.limits.value.forManualEdit(),
                ) != null
            ) return@commit
            val withoutPrevious = current.filterNot { it.hz == editing?.hz }
            replacement?.let { selected = it.hz }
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
    var manualDb by rememberSaveable(band?.hz) { mutableStateOf(band?.db?.toString()) }
    val db = manualDb ?: bands.gainAt(hz.toIntOrNull()).toString()
    val changedElsewhere = band != null && band !in bands
    val limits by MediaEqOptions.limits.collectAsState()
    var editFrequency by rememberSaveable(band?.hz) { mutableStateOf(band?.quick != true) }
    var frequencyTouched by rememberSaveable(band?.hz) { mutableStateOf(false) }
    val fixed = band?.quick == true
    val candidate = if (band == null) {
        sequenceOf(
            500, 60, 3500, 250, 1000, 12000, 90, 300, 650, 1500,
            2200, 2700, 4000, 5000, 6000, 7000, 9000, 10000, 14000, 16000,
        ).firstOrNull { candidateHz -> bands.none { it.hz == candidateHz } }
    } else null
    val error = MediaEqProfile.validate(hz, db, bands, band?.hz, limits.forManualEdit())
    val next = if (error == null) MediaEqBand(hz.toInt(), checkNotNull(db.readGain()), quick = fixed) else null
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
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                if (band == null) Text(stringResource(R.string.wm_eq_custom, MediaEqLimits.bandChoices.last(), limits.maxDb), color = textColor)
                if (!editFrequency) {
                    TextButton(onClick = { editFrequency = true }) { Text(stringResource(R.string.wm_eq_change_hz)) }
                } else {
                    OutlinedTextField(
                        value = hz,
                        onValueChange = { hz = it.take(6); frequencyTouched = true },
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
                    onValueChange = { manualDb = it.take(5) },
                    modifier = Modifier.fillMaxWidth(),
                    singleLine = true,
                    label = { Text(stringResource(R.string.wm_eq_gain)) },
                    isError = error == MediaEqProfile.InvalidBand.GAIN,
                )
                if (error != null) {
                    Text(
                        error.message(limits),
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
    MediaEqStatus.FILTER_WAITING -> R.string.wm_eq_wait_apps
    MediaEqStatus.ATTACHED -> R.string.wm_eq_attached
    MediaEqStatus.GLOBAL_FIXED -> R.string.wm_eq_fixed
    MediaEqStatus.GLOBAL_FAILED -> R.string.wm_eq_global_failed
    MediaEqStatus.GLOBAL_REQUESTED -> R.string.wm_eq_global
    MediaEqStatus.EFFECT_UNAVAILABLE -> R.string.wm_eq_unavailable
    MediaEqStatus.START_FAILED -> R.string.wm_eq_start_failed
}

@Composable
internal fun MediaEqProfile.InvalidBand.message(limits: MediaEqLimits): String = when (this) {
    MediaEqProfile.InvalidBand.EMPTY -> stringResource(R.string.wm_eq_empty)
    MediaEqProfile.InvalidBand.FREQUENCY -> stringResource(R.string.wm_eq_invalid_hz)
    MediaEqProfile.InvalidBand.GAIN -> stringResource(R.string.wm_eq_invalid_db, limits.maxDb)
    MediaEqProfile.InvalidBand.DUPLICATE -> stringResource(R.string.wm_eq_duplicate)
    MediaEqProfile.InvalidBand.FULL -> if (limits.maxBands == 8) stringResource(R.string.wm_eq_full)
        else stringResource(R.string.wm_eq_limit_reached, limits.maxBands)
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
