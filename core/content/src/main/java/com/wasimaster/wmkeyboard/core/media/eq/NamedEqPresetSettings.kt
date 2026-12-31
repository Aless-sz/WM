package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import com.wasimaster.wmkeyboard.content.R

/** Creation, overwrite confirmation and file transfer stay in Settings. */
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
    var pendingUpdate by remember { mutableStateOf<NamedEqPreset?>(null) }

    Text(stringResource(R.string.wm_eq_named_presets), color = textColor, style = MaterialTheme.typography.titleSmall)
    Text(stringResource(R.string.wm_eq_preset_usage, library.presets.size, NamedEqPresets.MAX_PRESETS),
        color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.labelMedium)
    if (selected != null) {
        Text(stringResource(R.string.wm_eq_named_selected, selected.name), color = textColor)
    }
    TextButton(enabled = library.presets.isNotEmpty(), onClick = { picking = true }) {
        Text(stringResource(R.string.wm_eq_named_choose))
    }
    TextButton(enabled = library.presets.size < NamedEqPresets.MAX_PRESETS, onClick = { creating = true }) {
        Text(stringResource(R.string.wm_eq_named_save_new))
    }
    if (library.presets.size == NamedEqPresets.MAX_PRESETS) {
        Text(stringResource(R.string.wm_eq_named_full, NamedEqPresets.MAX_PRESETS), color = textColor)
    }
    if (selected != null && selected.bands != bands) {
        TextButton(onClick = {
            store.snapshot.value.selected?.let { MediaEqState.update(context, it.bands) }
        }) {
            Text(stringResource(R.string.wm_eq_named_restore))
        }
        TextButton(onClick = { pendingUpdate = selected }) {
            Text(stringResource(R.string.wm_eq_named_update))
        }
    }
    presetFiles(library.presets.isNotEmpty())
    if (picking) {
        AlertDialog(
            onDismissRequest = { picking = false },
            title = { Text(stringResource(R.string.wm_eq_named_choose)) },
            text = {
                Column(Modifier.heightIn(max = 300.dp).verticalScroll(rememberScrollState())) {
                    for (preset in library.presets) {
                        Text(
                            if (preset.name == selected?.name) {
                                stringResource(R.string.wm_eq_named_selected, preset.name)
                            } else preset.name,
                            modifier = Modifier.fillMaxWidth()
                                .clickable(role = Role.Button) {
                                    store.select(preset.name)?.let { MediaEqState.update(context, it.bands) }
                                    picking = false
                                }
                                .heightIn(min = 48.dp)
                                .padding(horizontal = 8.dp, vertical = 12.dp),
                        )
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
    pendingUpdate?.let { expected ->
        AlertDialog(
            onDismissRequest = { pendingUpdate = null },
            title = { Text(stringResource(R.string.wm_eq_named_update)) },
            text = { Text(stringResource(R.string.wm_eq_named_confirm, expected.name)) },
            confirmButton = {
                TextButton(onClick = {
                    store.updateSelected(expected, MediaEqState.bands.value)
                    pendingUpdate = null
                }) { Text(stringResource(R.string.wm_eq_apply)) }
            },
            dismissButton = {
                TextButton(onClick = { pendingUpdate = null }) { Text(stringResource(R.string.wm_eq_back)) }
            },
        )
    }
}
