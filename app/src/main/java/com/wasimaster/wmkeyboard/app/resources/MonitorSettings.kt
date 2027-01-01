package com.wasimaster.wmkeyboard.app.resources

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.wasimaster.wmkeyboard.app.ColorPickerDialog
import com.wasimaster.wmkeyboard.app.SettingsGroup
import com.wasimaster.wmkeyboard.app.Swatch
import com.wasimaster.wmkeyboard.app.WmRow
import com.wasimaster.wmkeyboard.core.icons.symbols.outlined.Speed
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.roundToInt

private const val TITLE = "Indicadores flotantes"

@Composable
internal fun MonitorEntry(onOpen: () -> Unit) {
    val active by MonitorSession.active.collectAsStateWithLifecycle()
    var compare by remember { mutableStateOf(false) }
    if (compare) PhoneRamDialog { compare = false }
    SettingsGroup {
        item {
            WmRow(
                title = TITLE, icon = Icons.Outlined.Speed,
                subtitle = if (active.isEmpty()) "Teléfono y WM · Desactivados" else "En pantalla · ${active.size}",
                onClick = onOpen,
            )
        }
        item {
            WmRow("Comparar RAM", subtitle = "Memoria del teléfono y lectura de la burbuja",
                onClick = { compare = true })
        }
    }
}

@Composable
internal fun MonitorSettings(back: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val active by MonitorSession.active.collectAsStateWithLifecycle()
    val hidden by MonitorSession.hidden.collectAsStateWithLifecycle()
    val history by MonitorSession.history.collectAsStateWithLifecycle()
    val error by MonitorSession.error.collectAsStateWithLifecycle()
    var selected by rememberSaveable { mutableStateOf<Gauge?>(null) }
    var reset by remember { mutableStateOf(false) }
    val color = MaterialTheme.colorScheme.primary.toArgb()
    SideEffect { MonitorSession.accent.value = color }
    val export = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("text/csv")) { uri ->
        if (uri != null) scope.launch {
            val snapshot = history
            val success = withContext(Dispatchers.IO) {
                runCatching {
                    checkNotNull(context.contentResolver.openOutputStream(uri, "wt")).bufferedWriter().use {
                        it.write(monitorCsv(snapshot))
                    }
                }.isSuccess
            }
            Toast.makeText(context, if (success) "Historial exportado" else "No se pudo exportar",
                Toast.LENGTH_SHORT).show()
        }
    }
    BackHandler(enabled = selected == null && !reset, onBack = back)
    SettingsGroup(TITLE, info = "Toca un indicador para ajustar su diseño y activarlo. Arrástralo en pantalla para moverlo. " +
        "Toca una burbuja numérica para abrir o cerrar su historial. " +
        "Todas las lecturas se pausan con la pantalla apagada. Al detener el último indicador se detiene el servicio. " +
        "El guion indica que falta una medición, por ejemplo cuando Android restringe el sensor.") {
        item { WmRow("Volver a Recursos", icon = Icons.Outlined.Speed, onClick = back) }
        if (error != null) item { WmRow(error.orEmpty(), accent = MaterialTheme.colorScheme.error) }
        if (hidden.isNotEmpty()) item {
            WmRow("Mostrar indicadores ocultos", subtitle = "${hidden.size} ocultos desde el teclado",
                onClick = { MonitorSession.restore(context) })
        }
        if (active.isNotEmpty() || hidden.isNotEmpty()) item {
            WmRow("Detener todos", subtitle = if (hidden.isNotEmpty()) "Se conserva el diseño"
                else "${active.size} activos · Se conserva el diseño",
                onClick = { MonitorSession.stopAll() })
        }
    }
    for (phone in listOf(true, false)) {
        SettingsGroup(if (phone) "Monitor del teléfono" else "Monitor de WM",
            info = if (phone) "Algunos fabricantes restringen temperaturas y uso de CPU. La potencia es una estimación."
                else "Las lecturas corresponden al proceso principal de WM. Verás el detalle de servicios, funciones y modelos en Recursos.") {
            for (g in Gauge.entries.filter { it.phone == phone }) {
                item {
                    val enabled = g in active
                    val supported = g != Gauge.GLOBAL_FPS
                    val points = history[g].orEmpty()
                    val status = when {
                        !supported -> g.hint
                        g in hidden -> "Oculto"
                        !enabled -> "Desactivado"
                        points.isEmpty() -> "Midiendo…"
                        g == Gauge.GPU_TEMP && points.last().gpuSource != null -> {
                            val last = points.last()
                            val label = if (last.value == null) "Sin datos" else "Activo · ${g.label(last.value)}"
                            "$label · ${last.gpuSource?.status}"
                        }
                        points.last().value == null -> "Sin datos · Sensor restringido o sin actividad"
                        else -> "Activo · ${g.label(points.last().value)}"
                    }
                    WmRow(g.title, subtitle = status, enabled = supported,
                        trailing = if (supported) ({
                            Switch(checked = enabled, onCheckedChange = { checked ->
                                if (checked && !Settings.canDrawOverlays(context)) selected = g
                                else MonitorSession.save(context, g, MonitorSession.load(context, g), checked)
                            })
                        }) else null,
                        onClick = { selected = g })
                }
            }
        }
    }
    SettingsGroup("Historial y diagnóstico", info = "Solo en memoria. Las últimas 120 lecturas por indicador, con tiempo desde el arranque. " +
        "Sin texto escrito ni nombres de aplicaciones. El CSV se guarda únicamente donde elijas. Para EQ, −3 indica una solicitud global, −2 indica error, −1 apagado y 0 espera.") {
        item { WmRow("Exportar CSV", subtitle = "${history.values.sumOf { it.size }} lecturas",
            enabled = history.isNotEmpty(), onClick = { export.launch("WM-rendimiento.csv") }) }
        item { WmRow("Borrar historial", enabled = history.isNotEmpty(),
            onClick = { MonitorSession.history.value = emptyMap() }) }
        item { WmRow("Restaurar todos los indicadores", onClick = { reset = true }) }
    }
    if (reset) AlertDialog(onDismissRequest = { reset = false },
        title = { Text("¿Restaurar los indicadores?") },
        text = { Text("Se detendrán todos y se borrarán sus ajustes e historial.") },
        dismissButton = { TextButton(onClick = { reset = false }) { Text("Cancelar") } },
        confirmButton = { TextButton(onClick = { MonitorSession.reset(context); reset = false }) { Text("Restaurar") } })
    selected?.let { g ->
        key(g) { BadgeEditor(g, active[g], history[g].orEmpty(), color) { selected = null } }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BadgeEditor(g: Gauge, running: Badge?, points: List<Reading>, color: Int, close: () -> Unit) {
    val context = LocalContext.current
    val draft = rememberSaveable(g, saver = Saver<BadgeDraft, String>(
        save = { (if (it.enabled) "1" else "0") + it.badge.encode() },
        // Saved UI state may outlive the process. It must never auto-start a service.
        restore = { BadgeDraft(g, Badge.decode(g, it.drop(1)), running != null && it.startsWith("1")) },
    )) { BadgeDraft(g, running ?: MonitorSession.load(context, g), running != null) }
    var config by remember(draft) { mutableStateOf(draft.badge) }
    var enabled by remember(draft) { mutableStateOf(draft.enabled) }
    var pick by remember { mutableStateOf<IndicatorColor?>(null) }
    var permission by remember { mutableStateOf(Settings.canDrawOverlays(context)) }
    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { permission = Settings.canDrawOverlays(context) }
    DisposableEffect(draft) {
        MonitorSession.begin(draft)
        onDispose { MonitorSession.cancel(context, draft) }
    }
    // Read these during composition, not just inside the sheet or the effect. A slider
    // can otherwise recompose only its own content until the next sensor tick.
    val previewStyle = config
    val showPreview = enabled && permission
    LaunchedEffect(draft, previewStyle, showPreview) {
        MonitorSession.preview(context, draft, previewStyle, showPreview)
    }
    val cancel = {
        MonitorSession.cancel(context, draft)
        close()
    }

    ModalBottomSheet(onDismissRequest = cancel, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(horizontal = 20.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(g.title, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
                Switch(checked = enabled, onCheckedChange = { enabled = it })
            }
            Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(6.dp)) {
                if (g.hint.isNotEmpty()) Note(g.hint)
                if (!permission) {
                    TextButton(onClick = {
                        runCatching { context.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:${context.packageName}"))) }.onFailure {
                            Toast.makeText(context, "Abre el permiso de superposición en Android", Toast.LENGTH_LONG).show()
                        }
                    }) { Text("Permitir mostrar sobre otras apps") }
                    Note("Después de conceder el permiso, vuelve aquí y activa el indicador.")
                }
                val demo = remember(g) {
                    val v = when {
                        g.temperature -> 37.0
                        g == Gauge.EQ -> 1.0
                        g == Gauge.HZ -> 120.0
                        g == Gauge.POWER || g == Gauge.MODELS -> 2.0
                        else -> 56.0
                    }
                    listOf(.82, .96, .87, 1.0).mapIndexed { i, n -> Reading(i.toLong(), n * v) }
                }
                val useDemo = points.isEmpty() && (!enabled || !permission)
                val sample = if (useDemo) demo else points
                Box(Modifier.fillMaxWidth().heightIn(min = 92.dp), contentAlignment = Alignment.Center) {
                    AndroidView(factory = { MonitorBadge(it, g) }, modifier = Modifier.wrapContentSize(),
                        update = { view ->
                            view.render(config, color, sample)
                            view.alpha = config.opacity / 100f
                            view.move = { _, dy, _ ->
                                config = config.copy(size = (config.size - dy.roundToInt()).coerceIn(36, 112))
                            }
                        })
                }
                Note((if (useDemo) "Ejemplo" else if (points.isEmpty()) "Midiendo…" else if (!enabled || !permission) "Última lectura" else "Vista previa") +
                    " · Arrastra hacia arriba o abajo para cambiar el tamaño.")
                if (enabled && permission) Note("Los cambios se ven en pantalla. Arrastra el indicador flotante para moverlo. Cancelar restaura también su posición.")
                if (g == Gauge.CORE) {
                    val count = Runtime.getRuntime().availableProcessors().coerceIn(1, 128)
                    if (count > 1) Range("Núcleo ${config.core}", config.core.coerceAtMost(count - 1), 0 until count) {
                        config = config.copy(core = it)
                    }
                }
                IndicatorAppearance(g, config, { config = it }) { target ->
                    TextButton(onClick = { pick = target }) {
                        Swatch(target.color(config, color).toLong() and 0xffffffffL, 24.dp)
                        Spacer(Modifier.width(10.dp))
                        Text(target.caption(config, color))
                    }
                }
                Text("Posición", style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.primary)
                Note("Al soltarla se desliza al borde más cercano. Los botones de lado también funcionan si dejas pasar los toques.")
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    for ((label, x) in listOf("Izquierda" to 0f, "Derecha" to 1f)) {
                        OutlinedButton(onClick = {
                            draft.place(left = x)
                            config = draft.badge
                            MonitorSession.preview(context, draft, config, enabled && permission)
                        }) { Text(label) }
                    }
                }
                Toggle("Dejar pasar los toques", config.pass) { config = config.copy(pass = it) }
                if (config.pass) Note("Se bloquean el arrastre y los toques sobre el indicador. Desactiva esta opción temporalmente para moverlo hacia arriba o abajo. Android puede reducir la opacidad o impedir los toques si hay otras superposiciones.")
                if (Build.VERSION.SDK_INT >= 30) {
                    Toggle("Ocultar en pantalla completa", config.immersive) { config = config.copy(immersive = it) }
                    if (config.immersive) Note("Se oculta cuando Android indica que la barra de estado desapareció.")
                }
                TextButton(onClick = { draft.reset(); config = draft.badge; enabled = false }) { Text("Restaurar este indicador") }
            }
            Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = cancel) { Text("Cancelar") }
                FilledTonalButton(enabled = !enabled || permission, onClick = {
                    MonitorSession.commit(context, draft, config, enabled)
                    close()
                }) { Text("Guardar") }
            }
        }
    }
    pick?.let { target ->
        ColorPickerDialog(target.title, target.color(config, color).toLong() and 0xffffffffL,
            supportsAlpha = false, showReset = true, singlePalette = true,
            onPick = { config = target.set(config, it.toInt()); pick = null },
            onReset = { config = target.set(config, null); pick = null }, onDismiss = { pick = null })
    }
}

internal enum class IndicatorColor(val title: String) {
    BASE("Paleta"), EARLY("Color del aviso previo"), HIGH("Color del límite");

    fun color(b: Badge, accent: Int): Int = when (this) {
        BASE -> b.tint ?: accent
        EARLY -> b.earlyTint
        HIGH -> b.highTint
    }

    fun caption(b: Badge, accent: Int): String = if (this == BASE && b.tint == null) "Paleta · Color del tema"
        else "$title · #%06X".format(color(b, accent) and 0xffffff)

    fun set(b: Badge, value: Int?): Badge = when (this) {
        BASE -> b.copy(tint = value)
        EARLY -> b.copy(earlyTint = value ?: earlyColor)
        HIGH -> b.copy(highTint = value ?: highColor)
    }
}

@Composable
internal fun IndicatorAppearance(
    g: Gauge,
    b: Badge,
    change: (Badge) -> Unit,
    palette: @Composable (IndicatorColor) -> Unit,
) {
    if (g.temperature) {
        Toggle("Aviso de temperatura", b.warning > 0) {
            change(b.copy(warning = if (!it) 0 else if (g == Gauge.BAT_TEMP) 41 else 60, early = 0))
        }
        if (b.warning > 0) {
            Range("!! Límite · ${b.warning} °C", b.warning, 25..110) {
                change(b.copy(warning = it, early = b.early.coerceAtMost(it - 1)).normalized())
            }
            palette(IndicatorColor.HIGH)
            if (b.warning > 25) {
                Toggle("Aviso previo", b.early > 0) {
                    change(b.copy(early = if (it) (b.warning - 5).coerceAtLeast(25) else 0))
                }
                if (b.early > 0) {
                    if (b.warning > 26) {
                        Range("! Aviso previo · ${b.early} °C", b.early, 25 until b.warning) {
                            change(b.copy(early = it))
                        }
                    } else Note("! Aviso previo · 25 °C")
                    palette(IndicatorColor.EARLY)
                }
            }
            Note("El color y los signos cambian solo con lecturas válidas. No se emite sonido.")
        }
    }
    Choice("Forma", BadgeShape.entries, b.shape, { it.text }) { change(b.copy(shape = it)) }
    if (g != Gauge.EQ) {
        Choice("Visualización", DisplayStyle.entries, b.style, { it.text }) { change(b.copy(style = it)) }
        if (b.style == DisplayStyle.ARC) Note("El arco usa el límite de 100 % o 100 °C. Para otras unidades usa el máximo reciente.")
    }
    val sizes = remember { mapOf(40 to "S", 52 to "M", 64 to "L", 80 to "XL", 96 to "XXL") }
    Choice("Tamaño", sizes.keys.toList(), b.size, { sizes.getValue(it) }) { change(b.copy(size = it)) }
    Range("Personalizado · ${b.size} dp", b.size, 36..112) { change(b.copy(size = it)) }
    Range("Transparencia · ${100 - b.opacity} %", 100 - b.opacity, 0..80) { change(b.copy(opacity = 100 - it)) }
    palette(IndicatorColor.BASE)
    Choice("Actualizar cada", monitorRates, b.interval, { if (it == 500L) "0,5 s" else "${it / 1000} s" }) {
        change(b.copy(interval = it))
    }
}

@Composable private fun Note(text: String) {
    Text(text, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable private fun Toggle(title: String, value: Boolean, set: (Boolean) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
        Switch(checked = value, onCheckedChange = set)
    }
}

@Composable private fun Range(title: String, value: Int, bounds: IntRange, set: (Int) -> Unit) {
    Text(title, style = MaterialTheme.typography.labelLarge)
    Slider(value.toFloat(), { set(it.roundToInt()) }, valueRange = bounds.first.toFloat()..bounds.last.toFloat())
}

@Composable private fun <T> Choice(title: String, choices: List<T>, value: T, label: (T) -> String, set: (T) -> Unit) {
    Text(title, style = MaterialTheme.typography.labelLarge)
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        choices.forEach { choice ->
            FilterChip(selected = value == choice, onClick = { set(choice) }, label = { Text(label(choice)) })
        }
    }
}
