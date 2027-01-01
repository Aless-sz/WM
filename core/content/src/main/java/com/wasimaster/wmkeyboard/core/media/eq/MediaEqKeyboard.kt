package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.wasimaster.wmkeyboard.content.R

private data class Editor(
    val original: MediaEqBand?,
    val saving: EqDraft? = null,
    val updateSelected: Boolean = false,
    val adapt: Boolean = false,
    val routes: Boolean = false,
    val menu: Boolean = false,
)

@Composable
fun MediaEqKeyboard(accent: Color, ink: Color, surface: Color, motion: Boolean, graph: Boolean) {
    val context = LocalContext.current
    LaunchedEffect(context) { MediaEqState.load(context); MediaEqState.refresh?.invoke() }
    val bands by MediaEqState.bands.collectAsState()
    val status by MediaEqState.status.collectAsState()
    val playing by MediaEqState.playing.collectAsState()
    val limits by MediaEqOptions.limits.collectAsState()
    val inB by MediaEqOptions.inB.collectAsState()
    val library = remember(context) { NamedEqPresets.open(context) }
    val legacyName = stringResource(R.string.wm_eq_mine)
    LaunchedEffect(library) { library.load(legacyName) }
    val savedPresets by library.snapshot.collectAsState()
    fun draft() = EqDraft(bands, savedPresets.selected, inB)
    var selectedHz by remember { mutableStateOf(160) }
    var editor by remember { mutableStateOf<Editor?>(null) }
    fun update(next: List<MediaEqBand>) = MediaEqState.update(context, next)
    AnimatedContent(
        targetState = editor,
        transitionSpec = {
            if (motion) fadeIn(tween(160)) togetherWith fadeOut(tween(100))
            else EnterTransition.None togetherWith ExitTransition.None
        },
        modifier = Modifier.fillMaxSize(),
        label = "eqBandEditor",
    ) { edit ->
        if (edit?.menu == true) {
            PresetMenu(library, draft(), limits.maxBands, accent, ink, surface) { editor = it }
        } else if (edit?.routes == true) {
            Box(Modifier.fillMaxSize().padding(horizontal = 6.dp)) {
                EqRouteSettings {
                    PadKey(stringResource(R.string.wm_eq_back), accent, surface, compact = true) { editor = null }
                }
            }
        } else if (edit?.saving != null) {
            if (edit.adapt) {
                EqBandAdapter(library, edit.saving, accent, ink, surface) { editor = null }
            } else {
                PresetPad(library, edit.saving, edit.updateSelected, accent, ink, surface) { editor = null }
            }
        } else if (edit != null) {
            BandPad(edit.original, bands, accent, ink, surface, onCancel = { editor = null }) commit@{ band ->
                val current = MediaEqState.bands.value
                if (edit.original != null && edit.original !in current) return@commit
                if (band != null && MediaEqProfile.validate(
                        band.hz.toString(), band.db.toString(), current, edit.original?.hz, MediaEqOptions.limits.value,
                    ) != null
                ) return@commit
                if (edit.original != null && band != null) selectedHz = band.hz
                update(current.filterNot { it.hz == edit.original?.hz } + listOfNotNull(band))
                editor = null
            }
        } else {
            BoxWithConstraints(Modifier.fillMaxSize()) {
                // Reserve the measured status row before sizing the
                // tracks. For a very short keyboard the whole panel scrolls.
                val panelHeight = maxHeight.coerceIn(244.dp, 420.dp)
                val minWidth = (60.dp * LocalDensity.current.fontScale).coerceIn(60.dp, 112.dp)
                val width = (maxWidth / bands.size).coerceIn(minWidth, 112.dp)
                Column(
                    Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).height(panelHeight),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    val route by MediaEqOptions.route.collectAsState()
                    val mode = stringResource(R.string.wm_eq_route)
                    Row(Modifier.fillMaxWidth().padding(horizontal = 6.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        Row(Modifier.weight(1f).heightIn(min = 40.dp)
                            .clickable(role = Role.Button, onClickLabel = mode) { editor = Editor(null, routes = true) },
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text(stringResource(route.titleId()) + " ▾", color = accent, fontSize = 13.sp)
                            Text(stringResource(status.panelLabel(playing)),
                                modifier = Modifier.weight(1f).semantics { liveRegion = LiveRegionMode.Polite },
                                maxLines = 2, overflow = TextOverflow.Ellipsis,
                                color = ink, fontSize = 12.sp, lineHeight = 16.sp)
                        }
                        Text(stringResource(R.string.wm_eq_preset_menu) + " ▾",
                            Modifier.clickable(role = Role.Button) { editor = Editor(null, menu = true) }
                                .padding(horizontal = 8.dp, vertical = 12.dp),
                            color = accent, fontSize = 13.sp, lineHeight = 16.sp)
                    }
                    if (graph) {
                        BandGraph(bands, accent, ink, surface, selectedHz, { selectedHz = it }, ::update) {
                            editor = Editor(it)
                        }
                    } else VerticalBands(bands, width, accent, ink) { editor = Editor(it) }
                }
            }
        }
    }
}

/** Inline so it also works in a non-focusable floating window. */
@Composable
private fun PresetMenu(
    library: NamedEqPresets, draft: EqDraft, maxBands: Int, accent: Color, ink: Color,
    surface: Color, open: (Editor?) -> Unit,
) {
    val context = LocalContext.current
    val snapshot by library.snapshot.collectAsState()
    var deleting by remember { mutableStateOf<NamedEqPreset?>(null) }
    var stale by remember { mutableStateOf(false) }
    val target = deleting
    Column(Modifier.fillMaxSize().padding(horizontal = 8.dp)) {
        if (target != null) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(stringResource(R.string.wm_eq_named_delete_confirm, target.name), color = ink)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    PadKey(stringResource(R.string.wm_eq_named_cancel), ink, surface) { deleting = null }
                    PadKey(stringResource(R.string.wm_eq_named_delete), surface, accent) {
                        stale = !library.deleteConfirmed(target)
                        deleting = null
                    }
                }
            }
            return@Column
        }
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            PadKey(stringResource(R.string.wm_eq_back), accent, surface) { open(null) }
            Text(stringResource(R.string.wm_eq_preset_usage, snapshot.presets.size, NamedEqPresets.MAX_PRESETS),
                color = ink, fontSize = 13.sp)
        }
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = 6.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)) {
            if (stale) Text(stringResource(R.string.wm_eq_stale), color = ink)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(5.dp),
                verticalArrangement = Arrangement.spacedBy(5.dp)) {
                if (draft.selected != null && draft.selected.bands != draft.curve) {
                    PadKey(stringResource(R.string.wm_eq_update_short), surface, accent) {
                        open(Editor(null, draft, updateSelected = true))
                    }
                }
                PadKey(stringResource(R.string.wm_eq_save_preset), accent, surface) { open(Editor(null, draft)) }
                if (draft.curve.size < maxBands) {
                    PadKey("+ " + stringResource(R.string.wm_eq_insert), accent, surface) { open(Editor(null)) }
                }
                PadKey(stringResource(R.string.wm_eq_adapt), accent, surface) { open(Editor(null, draft, adapt = true)) }
                PadKey(if (draft.sideB) "B → A" else "A → B", accent, surface) {
                    MediaEqOptions.compare(context, !draft.sideB)
                    open(null)
                }
                for (preset in MediaEqPreset.entries) {
                    val name = when (preset) {
                        MediaEqPreset.FLAT -> R.string.wm_eq_flat
                        MediaEqPreset.BASS -> R.string.wm_eq_bass
                        MediaEqPreset.SOFT -> R.string.wm_eq_soft
                    }
                    val chosen = MediaEqProfile.matches(draft.curve, preset)
                    PadKey(stringResource(name), if (chosen) accent else ink,
                        if (chosen) accent.copy(alpha = .16f) else surface) {
                        MediaEqState.update(context, MediaEqProfile.withPreset(MediaEqState.bands.value, preset))
                        open(null)
                    }
                }
            }
            for (entry in snapshot.presets) {
                PresetListRow(entry, "♪ " + entry.name,
                    if (entry == snapshot.selected) accent else ink, accent,
                    select = {
                        library.select(entry.name)?.let { MediaEqState.update(context, it.bands) }
                        open(null)
                    }, remove = { deleting = entry })
            }
        }
    }
}

@Composable
internal fun PresetListRow(
    entry: NamedEqPreset, label: String, ink: Color, action: Color, select: () -> Unit, remove: () -> Unit,
) {
    val description = stringResource(R.string.wm_eq_named_delete_label, entry.name)
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f).heightIn(min = 48.dp).clickable(role = Role.Button, onClick = select)
            .padding(8.dp), color = ink)
        Text(stringResource(R.string.wm_eq_named_delete),
            Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = remove)
                .semantics { contentDescription = description }.padding(8.dp),
            color = action, fontSize = 14.sp)
    }
}

@Composable
internal fun ColumnScope.VerticalBands(
    bands: List<MediaEqBand>, width: Dp, accent: Color, ink: Color, edit: (MediaEqBand) -> Unit,
) {
    val limits by MediaEqOptions.limits.collectAsState()
    val maxDb = limits.maxDb
    Row(Modifier.weight(1f).horizontalScroll(rememberScrollState())) {
        for (band in bands) {
            val hz = "${band.hz} Hz"
            Column(Modifier.width(width).fillMaxHeight(), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(stringResource(R.string.wm_eq_db, band.db),
                    color = if (band.db == 0) ink else accent, fontSize = 13.sp, lineHeight = 17.sp)
                // Give the slider real vertical bounds, including touch and accessibility.
                CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                    val gesture = rememberEqGainGesture(band)
                    Slider(
                        value = band.db.toFloat(),
                        onValueChange = gesture::preview,
                        onValueChangeFinished = gesture::finish,
                        steps = maxDb * 2 - 1,
                        valueRange = -maxDb.toFloat()..maxDb.toFloat(),
                        colors = SliderDefaults.colors(thumbColor = accent, activeTrackColor = accent,
                            inactiveTrackColor = ink.copy(alpha = .20f)),
                        modifier = Modifier.width(48.dp).weight(1f).semantics { contentDescription = hz }
                            .layout { measurable, bounds ->
                                val track = measurable.measure(Constraints.fixed(bounds.maxHeight, bounds.maxWidth))
                                layout(track.height, track.width) {
                                    track.placeWithLayer(0, track.width) {
                                        transformOrigin = TransformOrigin(0f, 0f)
                                        rotationZ = -90f
                                    }
                                }
                            },
                    )
                }
                val custom = !band.quick
                val editModifier = run {
                    val editLabel = stringResource(R.string.wm_eq_edit, band.hz)
                    Modifier.clip(RoundedCornerShape(16.dp))
                        .clickable(role = Role.Button) { edit(band) }
                        .semantics { contentDescription = editLabel }
                }
                Box(
                    modifier = Modifier.fillMaxWidth().height(40.dp).then(editModifier),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        hz,
                        color = ink,
                        fontSize = 12.sp,
                        textDecoration = if (custom) TextDecoration.Underline else TextDecoration.None,
                    )
                }
            }
        }
    }
}

// A keyboard cannot depend on another IME to enter a frequency.
@Composable
private fun BandPad(
    original: MediaEqBand?, bands: List<MediaEqBand>, accent: Color, ink: Color,
    surface: Color, onCancel: () -> Unit, commit: (MediaEqBand?) -> Unit,
) {
    var hz by remember(original) { mutableStateOf(original?.hz?.toString().orEmpty()) }
    var manualDb by remember(original) { mutableStateOf(original?.db) }
    val db = manualDb ?: bands.gainAt(hz.toIntOrNull())
    val changedElsewhere = original != null && original !in bands
    val limits by MediaEqOptions.limits.collectAsState()
    val error = MediaEqProfile.validate(hz, db.toString(), bands, original?.hz, limits)
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(hz.ifEmpty { "—" } + " Hz", color = ink, fontSize = 18.sp)
            PadKey("−", accent, surface, enabled = db > -limits.maxDb) { manualDb = db - 1 }
            Text(stringResource(R.string.wm_eq_db, db), color = ink)
            PadKey("+", accent, surface, enabled = db < limits.maxDb) { manualDb = db + 1 }
        }
        if (changedElsewhere || error != null) {
            val message = if (changedElsewhere) stringResource(R.string.wm_eq_band_changed) else checkNotNull(error).message(limits)
            Text(message, color = ink, fontSize = 13.sp, lineHeight = 17.sp,
                modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite })
        }
        for (digits in listOf("12345", "67890")) {
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                for (digit in digits) {
                    PadKey(digit.toString(), ink, surface, Modifier.weight(1f)) {
                        if (hz.length < 5) hz += digit
                    }
                }
            }
        }
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
            PadKey(stringResource(R.string.wm_eq_back), ink, surface, onClick = onCancel)
            val erase = stringResource(R.string.wm_eq_erase)
            PadKey("⌫", ink, surface, Modifier.semantics { contentDescription = erase }) { hz = hz.dropLast(1) }
            if (original?.quick == false) PadKey(stringResource(R.string.wm_eq_delete), ink, surface, enabled = !changedElsewhere) { commit(null) }
            PadKey(stringResource(if (original == null) R.string.wm_eq_insert else R.string.wm_eq_apply),
                accent, surface, enabled = !changedElsewhere && error == null) {
                if (error == null) commit(MediaEqBand(hz.toInt(), db, quick = original?.quick == true))
            }
        }
    }
}

@Composable
internal fun PadKey(
    title: String, ink: Color, surface: Color, modifier: Modifier = Modifier,
    enabled: Boolean = true, compact: Boolean = false, onClick: () -> Unit,
) {
    Box(
        modifier.clip(RoundedCornerShape(16.dp)).background(surface)
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .padding(horizontal = if (compact) 5.dp else 9.dp, vertical = 8.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(title, color = if (enabled) ink else ink.copy(alpha = .45f), fontSize = if (compact) 12.sp else 13.sp, lineHeight = 17.sp)
    }
}

/** Local entry also works inside a non-focusable overlay. Never send keys to the host IME client. */
@Composable
private fun PresetPad(
    library: NamedEqPresets, draft: EqDraft, updateSelected: Boolean, accent: Color, ink: Color,
    surface: Color, close: () -> Unit,
) {
    val snapshot by library.snapshot.collectAsState()
    var name by remember { mutableStateOf("") }
    var caps by remember { mutableStateOf(true) }
    var symbols by remember { mutableStateOf(false) }
    var pending by remember { mutableStateOf(draft.selected.takeIf { updateSelected }) }
    var stale by remember { mutableStateOf(false) }
    val invalid = NamedEqPresets.validateName(name, snapshot.presets)
    val duplicate = NamedEqPresets.matching(name, snapshot.presets)
    val expected = pending
    fun append(value: String) {
        if (name.length < NamedEqPresets.MAX_NAME) {
            name += value
            caps = false
            stale = false
        }
    }
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 4.dp, vertical = 6.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        if (!draft.current(library)) {
            Text(stringResource(R.string.wm_eq_stale), color = ink)
            PadKey(stringResource(R.string.wm_eq_back), ink, surface, onClick = close)
            return@Column
        }
        if (expected != null) {
            Text(stringResource(R.string.wm_eq_named_confirm, expected.name), color = ink)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                PadKey(stringResource(R.string.wm_eq_back), ink, surface) { if (updateSelected) close() else pending = null }
                PadKey(stringResource(R.string.wm_eq_replace), accent, surface) {
                    if (draft.confirm(library, expected)) close()
                    else {
                        pending = null
                        stale = true
                    }
                }
            }
            return@Column
        }
        if (name.isEmpty() && draft.selected != null && draft.selected.bands != draft.curve) {
            PadKey(stringResource(R.string.wm_eq_update_name, draft.selected.name), accent, surface) {
                pending = draft.selected
            }
        }
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(
                name.ifEmpty { stringResource(R.string.wm_eq_named_name) },
                modifier = Modifier.weight(1f).padding(horizontal = 6.dp),
                color = if (name.isEmpty()) ink.copy(alpha = .72f) else ink, fontSize = 16.sp,
            )
            val del = stringResource(R.string.wm_eq_backspace)
            PadKey("⌫", ink, surface, Modifier.semantics { contentDescription = del }, enabled = name.isNotEmpty()) {
                name = name.dropLast(1)
                stale = false
            }
            PadKey(stringResource(if (duplicate == null) R.string.wm_eq_store else R.string.wm_eq_replace),
                surface, accent, Modifier.padding(start = 5.dp), enabled = invalid == null || duplicate != null, compact = true) {
                if (duplicate != null) pending = duplicate
                else if (draft.current(library) && library.saveNew(name, draft.curve)) close()
                else stale = true
            }
        }
        Text(
            when {
                stale -> stringResource(R.string.wm_eq_stale)
                invalid == NamedEqPresets.InvalidName.FULL ->
                    stringResource(R.string.wm_eq_named_full, NamedEqPresets.MAX_PRESETS)
                duplicate != null -> stringResource(R.string.wm_eq_in_use, duplicate.name)
                else -> stringResource(R.string.wm_eq_preset_usage, snapshot.presets.size, NamedEqPresets.MAX_PRESETS) +
                    "   ·   " + name.length + "/" + NamedEqPresets.MAX_NAME
            }, color = accent, fontSize = 12.sp, lineHeight = 15.sp,
        )
        val rows = if (symbols) listOf("1234567890", "áéíóúü-_.", "+&()/!?#")
            else listOf("qwertyuiop", "asdfghjklñ", "zxcvbnm")
        for ((index, row) in rows.withIndex()) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                if (index == 2) {
                    val shift = stringResource(R.string.wm_eq_shift)
                    PadKey("⇧", if (caps) accent else ink, surface,
                        Modifier.weight(1.5f).semantics { contentDescription = shift }, compact = true) { caps = !caps }
                }
                for (letter in row) {
                    val key = if (caps) letter.uppercase() else letter.toString()
                    PadKey(key, ink, surface, Modifier.weight(1f), compact = true) { append(key) }
                }
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            PadKey(if (symbols) "ABC" else "123", accent, surface, Modifier.weight(1f), compact = true) { symbols = !symbols }
            PadKey(stringResource(R.string.wm_eq_space), ink, surface, Modifier.weight(2.5f), compact = true) { append(" ") }
            PadKey(stringResource(R.string.wm_eq_back), ink, surface, Modifier.weight(1.3f), compact = true, onClick = close)
        }
    }
}
