package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Checkbox
import androidx.compose.material3.Switch
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextOverflow
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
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
import com.wasimaster.wmkeyboard.core.shell.ShellFeatures
import com.wasimaster.wmkeyboard.core.shell.ShellAccess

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
        TextButton(enabled = bands.size > 3, onClick = { MediaEqState.resize(context, bands.size - 1) }) { Text("−") }
        TextButton(enabled = false, onClick = {}) { Text(bands.size.toString(), color = androidx.compose.material3.MaterialTheme.colorScheme.onSurface) }
        TextButton(enabled = bands.size < 20, onClick = { MediaEqState.resize(context, bands.size + 1) }) { Text("+") }
        for (n in listOf(5, 8, 10, 15, 20)) {
            FilterChip(
                selected = n == bands.size,
                onClick = { MediaEqState.resize(context, n) },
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
    val compensation = MediaEqProfile.normalizedHeadroom(bands)
    Text(stringResource(R.string.wm_eq_headroom, compensation, compensation + preamp), style = caption)
}

internal fun EqRoute.titleId() = when (this) {
    EqRoute.AUTO -> R.string.wm_eq_auto
    EqRoute.SESSION -> R.string.wm_eq_direct
    EqRoute.GLOBAL -> R.string.wm_eq_mix
}

@Composable
private fun RouteChoices(route: EqRoute) {
    val context = LocalContext.current
    for (choice in EqRoute.entries) {
        FilterChip(
            selected = route == choice,
            onClick = { MediaEqOptions.selectRoute(context, choice) },
            label = { Text(stringResource(choice.titleId())) },
        )
    }
}

@Composable
internal fun EqRouteSettings(back: (@Composable () -> Unit)? = null) {
    val route by MediaEqOptions.route.collectAsState()
    val colors = MaterialTheme.colorScheme
    // A translucent surface otherwise inherits the host keyboard's unrelated text colour.
    Surface(
        modifier = Modifier.fillMaxWidth().padding(vertical = 6.dp),
        color = colors.primary.copy(alpha = .08f),
        contentColor = colors.onSurface,
        shape = MaterialTheme.shapes.large,
    ) {
        Column(Modifier.padding(horizontal = if (back == null) 12.dp else 6.dp, vertical = if (back == null) 10.dp else 2.dp)) {
            if (back == null) {
                Text(stringResource(R.string.wm_eq_route), style = MaterialTheme.typography.titleSmall, color = colors.primary)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) { RouteChoices(route) }
            } else {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    back()
                    Row(Modifier.weight(1f).horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp)) { RouteChoices(route) }
                }
            }
            androidx.compose.runtime.key(route) {
                val details = if (back == null) Modifier else Modifier.weight(1f)
                    .verticalScroll(rememberScrollState()).padding(horizontal = 6.dp, vertical = 4.dp)
                Column(details) { RouteDetails(route) }
            }
        }
    }
}

@Composable
private fun RouteDetails(route: EqRoute) {
    val colors = MaterialTheme.colorScheme
    Text(stringResource(when (route) {
        EqRoute.AUTO -> R.string.wm_eq_route_auto
        EqRoute.SESSION -> R.string.wm_eq_route_direct
        EqRoute.GLOBAL -> R.string.wm_eq_route_mix
    }), style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
    val status by MediaEqState.status.collectAsState()
    if (status in listOf(MediaEqStatus.GLOBAL_FAILED, MediaEqStatus.EFFECT_UNAVAILABLE,
            MediaEqStatus.FILTER_WAITING, MediaEqStatus.WAITING)) {
        TextButton(onClick = { MediaEqState.retry?.invoke() }) { Text(stringResource(R.string.wm_eq_retry)) }
    }
    val filter by MediaEqOptions.apps.collectAsState()
    if (route == EqRoute.SESSION) {
        EqSessionApps(filter)
    } else if (filter.enabled) {
        Text(stringResource(R.string.wm_eq_apps_inactive), Modifier.padding(top = 6.dp),
            style = MaterialTheme.typography.bodySmall, color = colors.primary)
    }
}

@Composable
private fun EqSessionApps(filter: EqAppFilter) {
    val context = LocalContext.current
    val colors = MaterialTheme.colorScheme
    Row(
        Modifier.fillMaxWidth().toggleable(filter.enabled, role = Role.Switch) {
            MediaEqOptions.selectApps(context, filter.copy(enabled = it))
        }.padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(stringResource(R.string.wm_eq_apps_only), Modifier.weight(1f), style = MaterialTheme.typography.titleSmall)
        Switch(checked = filter.enabled, onCheckedChange = null)
    }
    if (!filter.enabled) return
    if (filter.packages.isEmpty()) {
        Text(stringResource(R.string.wm_eq_apps_empty), Modifier.padding(bottom = 6.dp),
            style = MaterialTheme.typography.bodySmall, color = colors.primary)
    }
    val announced by MediaEqReceiver.sessions.announced.collectAsState()
    val probe by EqSessionProbe.state.collectAsState()
    val advanced by MediaEqOptions.advanced.collectAsState()
    val discovered = if (advanced) probe.players.values.toSet() else emptySet()
    if (ShellFeatures.offered) {
        val granted by ShellAccess.shizukuGranted.collectAsState()
        val master by remember(context) { ShellFeatures.observeEnabled(context) }
            .collectAsState(initial = ShellFeatures.isEnabled(context))
        androidx.compose.runtime.LaunchedEffect(context, master, advanced) {
            if (master && advanced) {
                ShellAccess.init(context)
                withContext(Dispatchers.IO) { ShellAccess.refresh() }
            }
        }
        Row(Modifier.fillMaxWidth().toggleable(advanced, role = Role.Switch) {
            MediaEqOptions.setAdvanced(context, it)
        }.padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.wm_eq_probe), Modifier.weight(1f), style = MaterialTheme.typography.titleSmall)
            Switch(checked = advanced, onCheckedChange = null)
        }
        Text(stringResource(when {
            advanced && (!master || !granted) -> R.string.wm_eq_probe_grant
            advanced && probe.failed -> R.string.wm_eq_probe_failed
            else -> R.string.wm_eq_probe_hint
        }), style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
    }
    val choices = remember(announced, discovered, filter.packages) { (announced + discovered + filter.packages).sorted() }
    Text(stringResource(R.string.wm_eq_apps_hint), style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
    for (pkg in choices) {
        androidx.compose.runtime.key(pkg) {
            val selected = pkg in filter.packages
            val name by produceState(initialValue = pkg, pkg, context) {
                value = withContext(Dispatchers.IO) {
                    runCatching {
                        val pm = context.packageManager
                        val info = pm.getApplicationInfo(pkg, 0)
                        pm.getApplicationLabel(info).toString().lineSequence().first().trim().ifBlank { pkg }
                    }.getOrDefault(pkg)
                }
            }
            Row(
                Modifier.fillMaxWidth().toggleable(selected, role = Role.Checkbox) { enabled ->
                    val next = if (enabled) filter.packages + pkg else filter.packages - pkg
                    MediaEqOptions.selectApps(context, filter.copy(packages = next))
                }.padding(vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Checkbox(checked = selected, onCheckedChange = null)
                Column(Modifier.weight(1f)) {
                    Text(name, style = MaterialTheme.typography.bodyMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    if (name != pkg) Text(pkg, style = MaterialTheme.typography.labelSmall, color = colors.onSurfaceVariant)
                    Text(
                        stringResource(when (pkg) {
                            in announced -> R.string.wm_eq_apps_known
                            in discovered -> R.string.wm_eq_probe_found
                            else -> R.string.wm_eq_apps_saved
                        }),
                        style = MaterialTheme.typography.labelSmall,
                        color = if (pkg in announced || pkg in discovered) colors.primary else colors.onSurfaceVariant,
                    )
                }
            }
        }
    }
}
