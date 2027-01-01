package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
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
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.wasimaster.wmkeyboard.content.R

private data class Editor(
    val original: MediaEqBand?,
    val saving: EqDraft? = null,
    val rename: NamedEqPreset? = null,
    val adapt: Boolean = false,
    val routes: Boolean = false,
)

@Composable
fun MediaEqKeyboard(accent: Color, ink: Color, surface: Color, motion: Boolean, graph: Boolean) {
    val context = LocalContext.current
    LaunchedEffect(context) { MediaEqState.load(context); MediaEqState.refresh?.invoke() }
    val bands by MediaEqState.bands.collectAsState()
    val status by MediaEqState.status.collectAsState()
    val playing by MediaEqState.playing.collectAsState()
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
        if (edit?.routes == true) {
            Box(Modifier.fillMaxSize().padding(horizontal = 6.dp)) {
                EqRouteSettings {
                    PadKey(stringResource(R.string.wm_eq_back), accent, surface, compact = true) { editor = null }
                }
            }
        } else if (edit?.saving != null) {
            if (edit.adapt) {
                EqBandAdapter(library, edit.saving, accent, ink, surface) { editor = null }
            } else {
                PresetPad(library, edit.saving, edit.rename, accent, ink, surface) { editor = null }
            }
        } else if (edit != null) {
            BandPad(edit.original, bands, accent, ink, surface, onCancel = { editor = null }) commit@{ band ->
                val current = MediaEqState.bands.value
                if (edit.original != null && edit.original !in current) return@commit
                if (band != null && MediaEqProfile.validate(
                        band.hz.toString(), band.db.toString(), current, edit.original?.hz, MediaEqOptions.limits.value.forManualEdit(),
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
                val source = draft()
                var expanded by remember { mutableStateOf(false) }
                var confirming by remember(source, expanded) { mutableStateOf(false) }
                var staleUpdate by remember(source) { mutableStateOf(false) }
                val scroll = rememberScrollState()
                LaunchedEffect(expanded) { if (!expanded) scroll.scrollTo(0) }
                Column(
                    Modifier.fillMaxWidth().verticalScroll(scroll),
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
                        Text(stringResource(R.string.wm_eq_preset_menu) + if (expanded) " ▴" else " ▾",
                            Modifier.clickable(role = Role.Button) { expanded = !expanded }
                                .padding(horizontal = 6.dp, vertical = 12.dp),
                            color = accent, fontSize = 13.sp, lineHeight = 16.sp)
                        PresetAction(source, confirming,
                            if (expanded) R.string.wm_eq_save_preset else R.string.wm_eq_store,
                            accent, surface, motion, savedPresets.presets.size < NamedEqPresets.MAX_PRESETS,
                            create = { editor = Editor(null, source) }) {
                            if (confirming && source.selected != null) {
                                staleUpdate = !source.confirm(library, source.selected)
                            }
                            confirming = !confirming
                        }
                    }
                    if (confirming && source.selected != null) {
                        Row(Modifier.fillMaxWidth().padding(horizontal = 6.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.wm_eq_named_confirm, source.selected.name),
                                Modifier.weight(1f), color = ink, fontSize = 13.sp, lineHeight = 16.sp)
                            PadKey(stringResource(R.string.wm_eq_named_cancel), accent, surface) { confirming = false }
                        }
                    }
                    if (staleUpdate) Text(stringResource(R.string.wm_eq_stale), color = ink)
                    PresetAccordion(expanded, motion) {
                        PresetMenu(library, source, MediaEqLimits.bandChoices.last(), accent, ink, surface) {
                            expanded = false
                            editor = it
                        }
                    }
                    Column(Modifier.fillMaxWidth().height(panelHeight - 40.dp),
                        horizontalAlignment = Alignment.CenterHorizontally) {
                        if (graph) {
                            BandGraph(bands, accent, ink, surface, selectedHz, { selectedHz = it }, ::update, motion) {
                                editor = Editor(it)
                            }
                        } else VerticalBands(bands, width, accent, ink, motion) { editor = Editor(it) }
                    }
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
    Column(Modifier.fillMaxWidth().padding(horizontal = 8.dp)) {
        if (target != null) {
            Column(Modifier.fillMaxWidth(),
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
        Column(Modifier.fillMaxWidth().padding(vertical = 6.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)) {
            if (stale) Text(stringResource(R.string.wm_eq_stale), color = ink)
            Text(stringResource(R.string.wm_eq_preset_usage, snapshot.presets.size, NamedEqPresets.MAX_PRESETS),
                color = ink, fontSize = 13.sp)
            Row(verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(stringResource(R.string.wm_eq_bands), Modifier.weight(1f), color = ink, fontSize = 13.sp)
                PadKey("−", accent, surface, enabled = draft.curve.size > 3, compact = true) {
                    if (draft.current(library)) MediaEqState.resize(context, draft.curve.size - 1)
                }
                Text(draft.curve.size.toString(), color = ink, fontSize = 14.sp)
                PadKey("+", accent, surface, enabled = draft.curve.size < maxBands, compact = true) {
                    if (draft.current(library)) MediaEqState.resize(context, draft.curve.size + 1)
                }
            }
            for (entry in snapshot.presets) {
                PresetListRow(entry, "♪ " + entry.name,
                    if (entry == snapshot.selected) accent else ink, accent,
                    select = {
                        library.select(entry.name)?.let { MediaEqState.update(context, it.bands) }
                        open(null)
                    }, rename = { open(Editor(null, draft, rename = entry)) }, remove = { deleting = entry })
            }
            FlowRow(horizontalArrangement = Arrangement.spacedBy(5.dp),
                verticalArrangement = Arrangement.spacedBy(5.dp)) {
                if (draft.selected != null && draft.selected.bands != draft.curve &&
                    snapshot.presets.size < NamedEqPresets.MAX_PRESETS) {
                    PadKey(stringResource(R.string.wm_eq_save_preset), accent, surface) { open(Editor(null, draft)) }
                }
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
        }
    }
}

@Composable
internal fun PresetListRow(
    entry: NamedEqPreset, label: String, ink: Color, action: Color, select: () -> Unit,
    rename: () -> Unit, remove: () -> Unit,
) {
    val description = stringResource(R.string.wm_eq_named_delete_label, entry.name)
    val edit = stringResource(R.string.wm_eq_preset_rename_label, entry.name)
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f).heightIn(min = 48.dp).clickable(role = Role.Button, onClick = select)
            .padding(8.dp), color = ink)
        Canvas(Modifier.size(48.dp).clickable(role = Role.Button, onClick = rename)
            .semantics { contentDescription = edit }.padding(14.dp)) {
            val u = size.width / 20f
            drawLine(ink, Offset(4*u, 16*u), Offset(14*u, 6*u), 5*u)
            drawLine(ink, Offset(15*u, 5*u), Offset(17*u, 3*u), 5*u)
            drawLine(ink, Offset(2*u, 18*u), Offset(4*u, 16*u), 2*u, StrokeCap.Round)
        }
        Canvas(Modifier.size(48.dp).clickable(role = Role.Button, onClick = remove)
            .semantics { contentDescription = description }.padding(14.dp)) {
            val u = size.width / 20f
            drawLine(action, Offset(7*u, 2*u), Offset(13*u, 2*u), 2*u)
            drawLine(action, Offset(2*u, 5*u), Offset(18*u, 5*u), 2*u)
            drawLine(action, Offset(5*u, 5*u), Offset(5*u, 18*u), 2*u)
            drawLine(action, Offset(15*u, 5*u), Offset(15*u, 18*u), 2*u)
            drawLine(action, Offset(4*u, 18*u), Offset(16*u, 18*u), 2*u)
        }
    }
}

@Composable
internal fun ColumnScope.VerticalBands(
    bands: List<MediaEqBand>, width: Dp, accent: Color, ink: Color, motion: Boolean, edit: (MediaEqBand) -> Unit,
) {
    val limits by MediaEqOptions.limits.collectAsState()
    val maxDb = limits.maxDb
    val cellWidth = if (motion) animateDpAsState(width, tween(165), label = "eqWidth").value else width
    val strip = androidx.compose.runtime.key(bands.size) { rememberScrollState() }
    Row(Modifier.weight(1f).horizontalScroll(strip)) {
        for (band in bands) androidx.compose.runtime.key(band.hz) {
            val hz = "${band.hz} Hz"
            Column(Modifier.width(cellWidth).fillMaxHeight(), horizontalAlignment = Alignment.CenterHorizontally) {
                val gesture = rememberEqGainGesture(band)
                Text(stringResource(R.string.wm_eq_db, band.db),
                    modifier = Modifier.clickable(enabled = band.db != 0f, role = Role.Button,
                        onClickLabel = stringResource(R.string.wm_eq_zero_band, band.hz)) {
                        gesture.preview(0f)
                        gesture.finish()
                    }.padding(horizontal = 5.dp, vertical = 3.dp),
                    color = if (band.db == 0f) ink else accent, fontSize = 13.sp, lineHeight = 17.sp)
                // Give the slider real vertical bounds, including touch and accessibility.
                CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                    Slider(
                        value = displayedGain(band, gesture, motion),
                        onValueChange = gesture::preview,
                        onValueChangeFinished = gesture::finish,
                        steps = 0,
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
    val error = MediaEqProfile.validate(hz, db.toString(), bands, original?.hz, limits.forManualEdit())
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(hz.ifEmpty { "—" } + " Hz", color = ink, fontSize = 18.sp)
            PadKey("−", accent, surface, enabled = db > -limits.maxDb) { manualDb = (db - .1f).tenth(limits.maxDb) }
            Text(stringResource(R.string.wm_eq_db, db), color = ink)
            PadKey("+", accent, surface, enabled = db < limits.maxDb) { manualDb = (db + .1f).tenth(limits.maxDb) }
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
    library: NamedEqPresets, draft: EqDraft, rename: NamedEqPreset?, accent: Color, ink: Color,
    surface: Color, close: () -> Unit,
) {
    val snapshot by library.snapshot.collectAsState()
    var name by remember { mutableStateOf(rename?.name.orEmpty()) }
    var caps by remember { mutableStateOf(true) }
    var symbols by remember { mutableStateOf(false) }
    var pending by remember { mutableStateOf<NamedEqPreset?>(null) }
    var stale by remember { mutableStateOf(false) }
    val invalid = NamedEqPresets.validateName(name, snapshot.presets.filterNot { it == rename })
    val duplicate = if (rename == null) NamedEqPresets.matching(name, snapshot.presets) else null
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
                PadKey(stringResource(R.string.wm_eq_back), ink, surface) { pending = null }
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
        if (rename == null && name.isEmpty() && draft.selected != null && draft.selected.bands != draft.curve) {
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
                name = name.dropLast(if (name.length > 1 && name.last().isLowSurrogate()) 2 else 1)
                stale = false
            }
            PadKey(stringResource(when {
                rename != null -> R.string.wm_eq_preset_rename
                duplicate != null -> R.string.wm_eq_replace
                else -> R.string.wm_eq_store
            }),
                surface, accent, Modifier.padding(start = 5.dp), enabled = invalid == null || duplicate != null, compact = true) {
                if (duplicate != null) pending = duplicate
                else if (rename != null) {
                    if (library.renameConfirmed(rename, name)) close() else stale = true
                } else if (draft.current(library) && library.saveNew(name, draft.curve)) close()
                else stale = true
            }
        }
        Text(
            when {
                stale -> stringResource(R.string.wm_eq_stale)
                invalid == NamedEqPresets.InvalidName.FULL ->
                    stringResource(R.string.wm_eq_named_full, NamedEqPresets.MAX_PRESETS)
                duplicate != null -> stringResource(R.string.wm_eq_in_use, duplicate.name)
                invalid == NamedEqPresets.InvalidName.DUPLICATE -> stringResource(R.string.wm_eq_named_duplicate)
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
