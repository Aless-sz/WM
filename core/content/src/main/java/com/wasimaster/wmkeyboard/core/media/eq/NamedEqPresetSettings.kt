package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.material3.Surface
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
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

/** The keyboard and Settings share drafts and overwrite checks. */
@Composable
internal fun NamedEqPresetSettings(
    bands: List<MediaEqBand>, textColor: Color, presetFiles: @Composable (Boolean) -> Unit,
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
    var pendingUpdate by remember { mutableStateOf<EqDraft?>(null) }
    var stale by remember { mutableStateOf(false) }
    fun draft() = EqDraft(bands, selected, inB)

    val colors = MaterialTheme.colorScheme
    Surface(Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.large, color = colors.surfaceContainerHigh) {
        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(stringResource(R.string.wm_eq_named_presets), color = textColor, style = MaterialTheme.typography.titleSmall)
                Text(stringResource(R.string.wm_eq_preset_usage, library.presets.size, NamedEqPresets.MAX_PRESETS),
                    color = colors.primary, style = MaterialTheme.typography.labelMedium)
            }
            if (selected != null) {
                Text(stringResource(R.string.wm_eq_named_selected, selected.name), color = textColor)
                if (selected.bands != bands) {
                    Text(stringResource(R.string.wm_eq_unsaved), color = colors.primary,
                        style = MaterialTheme.typography.labelMedium)
                    FilledTonalButton(onClick = { stale = false; pendingUpdate = draft() }) {
                        Text(stringResource(R.string.wm_eq_named_update))
                    }
                    TextButton(onClick = {
                        store.snapshot.value.selected?.let { MediaEqState.update(context, it.bands) }
                    }) { Text(stringResource(R.string.wm_eq_named_restore)) }
                }
            }
            if (stale) Text(stringResource(R.string.wm_eq_stale), color = colors.error)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                OutlinedButton(enabled = library.presets.isNotEmpty(), onClick = { picking = true }) {
                    Text(stringResource(R.string.wm_eq_named_choose))
                }
                OutlinedButton(enabled = library.presets.size < NamedEqPresets.MAX_PRESETS, onClick = { creating = true }) {
                    Text(stringResource(R.string.wm_eq_named_save_new))
                }
            }
            if (library.presets.size == NamedEqPresets.MAX_PRESETS) {
                Text(stringResource(R.string.wm_eq_named_full, NamedEqPresets.MAX_PRESETS), color = textColor)
            }
            favorite?.takeUnless { old -> library.presets.any { it.bands == old } }?.let { old ->
                TextButton(onClick = { store.select(null); MediaEqState.update(context, old) }) {
                    Text(stringResource(R.string.wm_eq_legacy_restore))
                }
            }
            presetFiles(library.presets.isNotEmpty())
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
                    picking = false
                }) { Text(stringResource(R.string.wm_eq_named_delete), color = colors.error) }
            },
            dismissButton = {
                TextButton(onClick = { deleting = null }) { Text(stringResource(R.string.wm_eq_named_cancel)) }
            },
        )
    }
    if (picking && deleting == null) {
        AlertDialog(
            onDismissRequest = { picking = false },
            title = { Text(stringResource(R.string.wm_eq_named_choose)) },
            text = {
                Column(Modifier.heightIn(max = 300.dp).verticalScroll(rememberScrollState())) {
                    for (preset in library.presets) {
                        PresetListRow(preset,
                            if (preset.name == selected?.name) stringResource(R.string.wm_eq_named_selected, preset.name)
                            else preset.name, colors.onSurface, colors.error,
                            select = {
                                store.select(preset.name)?.let { MediaEqState.update(context, it.bands) }
                                picking = false
                            }, remove = { deleting = preset })
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { picking = false }) { Text(stringResource(R.string.wm_eq_back)) }
            },
        )
    }
    if (creating) {
        var name by rememberSaveable { mutableStateOf("") }
        val invalid = NamedEqPresets.validateName(name, library.presets)
        AlertDialog(
            onDismissRequest = { creating = false },
            title = { Text(stringResource(R.string.wm_eq_named_save_new)) },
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
                    if (store.saveNew(name, MediaEqState.bands.value)) creating = false
                }) { Text(stringResource(R.string.wm_eq_apply)) }
            },
            dismissButton = {
                TextButton(onClick = { creating = false }) { Text(stringResource(R.string.wm_eq_back)) }
            },
        )
    }
    pendingUpdate?.let { source ->
        val expected = checkNotNull(source.selected)
        AlertDialog(
            onDismissRequest = { pendingUpdate = null },
            title = { Text(stringResource(R.string.wm_eq_named_update)) },
            text = { Text(stringResource(R.string.wm_eq_named_confirm, expected.name)) },
            confirmButton = {
                TextButton(onClick = {
                    stale = !source.confirm(store, expected)
                    pendingUpdate = null
                }) { Text(stringResource(R.string.wm_eq_apply)) }
            },
            dismissButton = {
                TextButton(onClick = { pendingUpdate = null }) { Text(stringResource(R.string.wm_eq_back)) }
            },
        )
    }
}
