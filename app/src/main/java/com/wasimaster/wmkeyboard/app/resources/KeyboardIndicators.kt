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
import androidx.compose.foundation.selection.toggleable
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
                                .toggleable(value = enabled, role = Role.Switch) { checked ->
                                    val allowed = setEnabled(context, gauge, checked, accent.toArgb())
                                    if (checked) permission = allowed
                                    if (!allowed) openPermission(context)
                                }.padding(horizontal = 8.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f).padding(end = 4.dp)) {
                                Text(gauge.title, color = ink, fontSize = 13.sp, lineHeight = 16.sp)
                                if (gauge in hidden) Text("Oculto", color = muted, fontSize = 12.sp)
                            }
                            Switch(
                                checked = enabled, onCheckedChange = null,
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

    private fun openPermission(context: Context) {
        runCatching {
            context.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:${context.packageName}")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }.onFailure {
            Toast.makeText(context, "Revisa el permiso de superposición en Android.", Toast.LENGTH_LONG).show()
        }
    }
}
