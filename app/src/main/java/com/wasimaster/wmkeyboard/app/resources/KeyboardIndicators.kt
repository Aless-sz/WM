package com.wasimaster.wmkeyboard.app.resources

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.clickable
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import com.wasimaster.wmkeyboard.app.Swatch
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.wasimaster.wmkeyboard.core.perf.IndicatorControls

/** Reads the committed switches only. Sampling, history and windows belong to MonitorService. */
internal object KeyboardIndicators : IndicatorControls {
    private var exitEditor: (() -> Unit)? = null

    override fun closeEditor(): Boolean {
        val exit = exitEditor ?: return false
        exit()
        return true
    }

    override fun toggleVisibility(context: Context): Boolean {
        when {
            MonitorSession.active.value.isNotEmpty() -> MonitorSession.hideAll()
            MonitorSession.hidden.value.isNotEmpty() && Settings.canDrawOverlays(context) ->
                MonitorSession.restore(context)
            else -> return false
        }
        return MonitorSession.error.value == null
    }

    /** Permission is checked at the gesture, even when the existing panel has outlived the grant. */
    internal fun setEnabled(context: Context, gauge: Gauge, enabled: Boolean, accent: Int): Boolean {
        if (enabled && !Settings.canDrawOverlays(context)) return false
        if (enabled) MonitorSession.accent.value = accent
        MonitorSession.save(context, gauge, MonitorSession.load(context, gauge), enabled)
        return true
    }

    @Composable
    override fun Panel(accent: Color, ink: Color, muted: Color, surface: Color) {
        val context = LocalContext.current.applicationContext
        val active by MonitorSession.active.collectAsState()
        val hidden by MonitorSession.hidden.collectAsState()
        val error by MonitorSession.error.collectAsState()
        var permission by remember { mutableStateOf(Settings.canDrawOverlays(context)) }
        val groups = remember { Gauge.entries.filterNot { it == Gauge.GLOBAL_FPS }.partition { it.phone } }
        val grid = rememberLazyGridState()
        var editing by remember { mutableStateOf<Gauge?>(null) }
        editing?.let { gauge ->
            val scheme = MaterialTheme.colorScheme.copy(
                primary = accent, onPrimary = surface, onSurface = ink, onSurfaceVariant = muted,
                surface = surface, secondaryContainer = accent, onSecondaryContainer = surface,
                outline = muted,
            )
            MaterialTheme(colorScheme = scheme) {
                CompositionLocalProvider(LocalContentColor provides ink) {
                    QuickEditor(context, gauge, accent) { editing = null }
                }
            }
            return
        }
        val count = active.size + hidden.size
        Column(Modifier.fillMaxSize().padding(horizontal = 8.dp)) {
            if (count > 0) {
                Row(
                    Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    TextButton(onClick = {
                        permission = Settings.canDrawOverlays(context)
                        if (!toggleVisibility(context) && !permission) openPermission(context)
                    }) {
                        Text(if (active.isEmpty()) "Mostrar ($count)" else "Ocultar ($count)", color = accent)
                    }
                    TextButton(onClick = MonitorSession::stopAll) { Text("Detener todos", color = ink) }
                }
            }
            LazyVerticalGrid(
                columns = GridCells.Adaptive(162.dp),
                state = grid,
                modifier = Modifier.weight(1f),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
                contentPadding = PaddingValues(bottom = 8.dp),
            ) {
                if (!permission) item(span = { GridItemSpan(maxLineSpan) }) {
                    Column {
                        Text("Para mostrar indicadores, permite que WM aparezca sobre otras aplicaciones.",
                            color = ink, fontSize = 13.sp)
                        TextButton(onClick = {
                            permission = Settings.canDrawOverlays(context)
                            if (!permission) openPermission(context)
                        }) { Text("Revisar permiso", color = accent) }
                    }
                } else if (error != null) item(span = { GridItemSpan(maxLineSpan) }) {
                    Text(error.orEmpty(), color = ink, fontSize = 13.sp)
                }
                for (group in listOf(groups.first, groups.second)) {
                    item(span = { GridItemSpan(maxLineSpan) }) {
                        Text(if (group.first().phone) "Teléfono" else "WM", color = muted, fontSize = 13.sp,
                            modifier = Modifier.padding(start = 6.dp, top = 4.dp))
                    }
                    items(group, key = { it.name }) { gauge ->
                        val enabled = gauge in active
                        Row(
                            modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .background(if (enabled) accent.copy(alpha = .14f) else surface)
                                .padding(end = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(
                                Modifier.weight(1f).heightIn(min = 48.dp)
                                    .clickable(role = Role.Button, onClickLabel = "Configurar ${gauge.title}") {
                                        editing = gauge
                                    }.padding(start = 8.dp, end = 4.dp, top = 4.dp, bottom = 4.dp),
                                verticalArrangement = Arrangement.Center,
                            ) {
                                Text(gauge.title, color = ink, fontSize = 13.sp, lineHeight = 16.sp)
                                if (gauge in hidden) Text("Oculto", color = muted, fontSize = 12.sp)
                            }
                            Switch(
                                modifier = Modifier.semantics { contentDescription = gauge.title },
                                checked = enabled, onCheckedChange = { checked ->
                                    val allowed = setEnabled(context, gauge, checked, accent.toArgb())
                                    if (checked) permission = allowed
                                    if (!allowed) openPermission(context)
                                },
                                colors = SwitchDefaults.colors(
                                    checkedTrackColor = accent, checkedThumbColor = surface,
                                    uncheckedTrackColor = muted.copy(alpha = .15f),
                                    uncheckedBorderColor = muted, uncheckedThumbColor = muted,
                                ),
                            )
                        }
                    }
                }
            }
        }
    }

    @Composable
    private fun QuickEditor(context: Context, g: Gauge, accent: Color, close: () -> Unit) {
        val draft = remember(g) {
            val active = MonitorSession.active.value[g]
            BadgeDraft(g, active ?: MonitorSession.load(context, g), active != null)
        }
        var style by remember(draft) { mutableStateOf(draft.badge) }
        fun cancel() {
            MonitorSession.cancel(context, draft)
            close()
        }
        fun unavailable() {
            Toast.makeText(context, "El indicador cambió o se está editando en Recursos.", Toast.LENGTH_SHORT).show()
            cancel()
        }
        DisposableEffect(draft) {
            val exit = { cancel() }
            exitEditor = exit
            if (!MonitorSession.beginQuickEdit(draft)) unavailable()
            onDispose {
                if (exitEditor === exit) exitEditor = null
                MonitorSession.cancel(context, draft)
            }
        }
        LaunchedEffect(draft, style) {
            if (draft.enabled && MonitorSession.owns(draft)) {
                if (Settings.canDrawOverlays(context)) MonitorSession.preview(context, draft, style, true)
                else unavailable()
            }
        }
        Column(Modifier.fillMaxSize().padding(horizontal = 12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(g.title, Modifier.weight(1f), maxLines = 2, fontSize = 13.sp, lineHeight = 16.sp)
                TextButton(onClick = { cancel() }) { Text("Cancelar") }
                TextButton(onClick = {
                    if (!MonitorSession.owns(draft) || (draft.enabled && !Settings.canDrawOverlays(context))) {
                        unavailable()
                    } else {
                        MonitorSession.commit(context, draft, style, draft.enabled)
                        close()
                    }
                }) { Text("Aplicar") }
            }
            Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(4.dp)) {
                IndicatorAppearance(g, style, { style = it }) { target ->
                    key(target) { QuickPalette(target, style, accent.toArgb()) { style = it } }
                }
            }
        }
    }

    /** Inline HSV controls keep focus in the host app. No dialog window is needed on the IME. */
    @Composable
    private fun QuickPalette(target: IndicatorColor, style: Badge, accent: Int, change: (Badge) -> Unit) {
        val color = target.color(style, accent)
        var open by remember { mutableStateOf(false) }
        TextButton(onClick = { open = !open }) {
            Swatch(color.toLong() and 0xffffffffL, 24.dp)
            Spacer(Modifier.width(10.dp))
            Text(target.caption(style, accent))
        }
        if (open) {
            val hsv = remember { FloatArray(3).also { android.graphics.Color.colorToHSV(color, it) } }
            for ((index, name) in listOf("Tono", "Saturación", "Brillo").withIndex()) {
                val max = if (index == 0) 360f else 1f
                var selected by remember { mutableFloatStateOf(hsv[index]) }
                Text(name, style = MaterialTheme.typography.labelLarge)
                Slider(selected, {
                    selected = it
                    hsv[index] = it
                    change(target.set(style, android.graphics.Color.HSVToColor(hsv)))
                }, valueRange = 0f..max, modifier = Modifier.semantics { contentDescription = name })
            }
            TextButton(onClick = {
                change(target.set(style, null))
                open = false
            }) { Text("Restablecer color") }
        }
    }

    private fun openPermission(context: Context) {
        runCatching {
            context.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:${context.packageName}")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }.onFailure {
            Toast.makeText(context, "Revisa el permiso de superposición en Android.", Toast.LENGTH_LONG).show()
        }
    }
}
