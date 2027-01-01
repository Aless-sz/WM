package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.expandVertically
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Surface
import androidx.compose.ui.Alignment
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import com.wasimaster.wmkeyboard.content.R

/** Keep the action in place. The second tap must confirm the exact draft the user saw. */
@Composable
internal fun PresetAction(
    draft: EqDraft, confirming: Boolean, saveLabel: Int, accent: Color, surface: Color,
    motion: Boolean, canCreate: Boolean, create: () -> Unit, update: () -> Unit,
) {
    val changed = draft.selected != null && draft.selected.bands != draft.curve
    val title = when {
        confirming -> R.string.wm_eq_replace
        changed -> R.string.wm_eq_update_short
        else -> saveLabel
    }
    PadKey(stringResource(title), if (changed) surface else accent,
        if (changed) accent else surface, if (motion) Modifier.animateContentSize() else Modifier,
        enabled = changed || canCreate, compact = true, onClick = if (changed) update else create)
}

@Composable
internal fun PresetAccordion(visible: Boolean, motion: Boolean, content: @Composable () -> Unit) {
    AnimatedVisibility(
        visible = visible,
        enter = if (motion) expandVertically(expandFrom = Alignment.Top) else EnterTransition.None,
        exit = if (motion) shrinkVertically(shrinkTowards = Alignment.Top) else ExitTransition.None,
    ) { content() }
}

/** The keyboard and Settings share drafts and overwrite checks. */
@Composable
internal fun NamedEqPresetSettings(
    bands: List<MediaEqBand>, textColor: Color, presetFiles: @Composable (Boolean) -> Unit, reduceMotion: Boolean = false,
) {
    val context = LocalContext.current
    val store = remember(context) { NamedEqPresets.open(context) }
    val legacyName = stringResource(R.string.wm_eq_mine)
    LaunchedEffect(store) { store.load(legacyName) }
    val library by store.snapshot.collectAsState()
    val selected = library.selected
    var picking by rememberSaveable { mutableStateOf(false) }
    var creating by rememberSaveable { mutableStateOf(false) }
    val inB by MediaEqOptions.inB.collectAsState()
    val favorite by MediaEqState.favorite.collectAsState()
    var deleting by remember { mutableStateOf<NamedEqPreset?>(null) }
    var renaming by remember { mutableStateOf<NamedEqPreset?>(null) }
    val draft = EqDraft(bands, selected, inB)
    var confirming by remember(draft, picking) { mutableStateOf(false) }
    var stale by remember { mutableStateOf(false) }

    val colors = MaterialTheme.colorScheme
    Surface(Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.large, color = colors.surfaceContainerHigh) {
        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            val room = library.presets.size < NamedEqPresets.MAX_PRESETS
            val dirty = selected != null && selected.bands != bands
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f).clickable(role = Role.Button) { picking = !picking }
                    .padding(vertical = 6.dp)) {
                    Text(stringResource(R.string.wm_eq_named_presets) + if (picking) " ▴" else " ▾",
                        color = textColor, style = MaterialTheme.typography.titleSmall)
                    Text(stringResource(R.string.wm_eq_preset_usage, library.presets.size, NamedEqPresets.MAX_PRESETS),
                        color = colors.primary, style = MaterialTheme.typography.labelMedium)
                }
                PresetAction(draft, confirming, R.string.wm_eq_named_save_new, colors.primary,
                    colors.surfaceContainerHigh, !reduceMotion, room, create = { creating = true }) {
                    if (confirming && selected != null) stale = !draft.confirm(store, selected)
                    confirming = !confirming
                }
            }
            if (selected != null) {
                Text(stringResource(R.string.wm_eq_named_selected, selected.name), color = textColor)
                if (dirty) {
                    Text(if (confirming) stringResource(R.string.wm_eq_named_confirm, selected.name)
                        else stringResource(R.string.wm_eq_unsaved), color = colors.primary,
                        style = MaterialTheme.typography.labelMedium)
                    if (confirming) {
                        TextButton(onClick = { confirming = false }) { Text(stringResource(R.string.wm_eq_named_cancel)) }
                    } else {
                        TextButton(onClick = {
                            if (draft.current(store)) MediaEqState.update(context, selected.bands)
                            else stale = true
                        }) { Text(stringResource(R.string.wm_eq_named_restore)) }
                    }
                }
            }
            if (stale) Text(stringResource(R.string.wm_eq_stale), color = colors.error)
            PresetAccordion(picking, !reduceMotion) {
                Column(Modifier.fillMaxWidth()) {
                    if (dirty && room) {
                        TextButton(onClick = { confirming = false; creating = true }) {
                            Text(stringResource(R.string.wm_eq_named_save_new))
                        }
                    }
                    if (!room) Text(stringResource(R.string.wm_eq_named_full, NamedEqPresets.MAX_PRESETS), color = textColor)
                    for (preset in library.presets) {
                        PresetListRow(preset, preset.name,
                            if (preset == selected) colors.primary else colors.onSurface, colors.error,
                            select = {
                                store.select(preset.name)?.let { MediaEqState.update(context, it.bands) }
                                picking = false
                            }, rename = { confirming = false; renaming = preset },
                            remove = { confirming = false; deleting = preset })
                    }
                    favorite?.takeUnless { old -> library.presets.any { it.bands == old } }?.let { old ->
                        TextButton(onClick = { store.select(null); MediaEqState.update(context, old) }) {
                            Text(stringResource(R.string.wm_eq_legacy_restore))
                        }
                    }
                    presetFiles(library.presets.isNotEmpty())
                }
            }
        }
    }
    deleting?.let { target ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            text = { Text(stringResource(R.string.wm_eq_named_delete_confirm, target.name)) },
            confirmButton = {
                TextButton(onClick = {
                    stale = !store.deleteConfirmed(target)
                    deleting = null
                }) { Text(stringResource(R.string.wm_eq_named_delete), color = colors.error) }
            },
            dismissButton = {
                TextButton(onClick = { deleting = null }) { Text(stringResource(R.string.wm_eq_named_cancel)) }
            },
        )
    }
    val target = renaming
    if (creating || target != null) {
        fun dismiss() { creating = false; renaming = null }
        var name by rememberSaveable(target?.name) { mutableStateOf(target?.name.orEmpty()) }
        val invalid = NamedEqPresets.validateName(name, library.presets.filterNot { it == target })
        AlertDialog(
            onDismissRequest = ::dismiss,
            title = { Text(stringResource(if (target == null) R.string.wm_eq_named_save_new else R.string.wm_eq_preset_rename)) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    OutlinedTextField(
                        value = name,
                        onValueChange = { name = it.take(NamedEqPresets.MAX_NAME + 1) },
                        modifier = Modifier.fillMaxWidth(),
                        singleLine = true,
                        label = { Text(stringResource(R.string.wm_eq_named_name)) },
                        isError = invalid != null && name.isNotEmpty(),
                        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                    )
                    if (invalid != null) {
                        val message = when (invalid) {
                            NamedEqPresets.InvalidName.EMPTY -> stringResource(R.string.wm_eq_named_empty)
                            NamedEqPresets.InvalidName.TOO_LONG -> stringResource(
                                R.string.wm_eq_named_long, NamedEqPresets.MAX_NAME,
                            )
                            NamedEqPresets.InvalidName.DUPLICATE -> stringResource(R.string.wm_eq_named_duplicate)
                            NamedEqPresets.InvalidName.FULL -> stringResource(
                                R.string.wm_eq_named_full, NamedEqPresets.MAX_PRESETS,
                            )
                        }
                        Text(message, color = if (name.isBlank()) textColor else MaterialTheme.colorScheme.error)
                    }
                }
            },
            confirmButton = {
                TextButton(enabled = invalid == null, onClick = {
                    stale = if (target != null) !store.renameConfirmed(target, name)
                    else !draft.current(store) || !store.saveNew(name, draft.curve)
                    dismiss()
                }) { Text(stringResource(R.string.wm_eq_apply)) }
            },
            dismissButton = {
                TextButton(onClick = ::dismiss) { Text(stringResource(R.string.wm_eq_back)) }
            },
        )
    }
}
