package com.wasimaster.wmkeyboard.app.resources

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.wasimaster.wmkeyboard.core.shell.ShellAccess
import com.wasimaster.wmkeyboard.core.shell.ShellFeatures
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.Locale

private fun decimal(value: Double) = String.format(Locale.getDefault(), "%.2f", value)
private fun gib(bytes: Long) = decimal(bytes / 1073741824.0) + " GiB"
private fun kibToGiB(kib: Long) = decimal(kib / 1048576.0) + " GiB"

/** No polling. The optional shell snapshot is never taken on entry, rotation or refresh. */
@Composable
internal fun PhoneRamDialog(close: () -> Unit) {
    val context = LocalContext.current
    val granted by ShellAccess.shizukuGranted.collectAsStateWithLifecycle()
    val features = remember(context) { ShellFeatures.observeEnabled(context) }
    val enabled by features.collectAsStateWithLifecycle(initialValue = false)
    var request by remember { mutableIntStateOf(0) }
    var advanced by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf(true) }
    var timed by remember { mutableStateOf(false) }
    var measuredAt by remember { mutableStateOf<String?>(null) }
    var info by remember { mutableStateOf<PhoneRam?>(null) }
    var linux by remember { mutableStateOf<LinuxRam?>(null) }
    var details by remember { mutableStateOf<RamBreakdown?>(null) }
    var failure by remember { mutableStateOf<ShellAccess.RamFailure?>(null) }
    LaunchedEffect(request) {
        val compare = advanced
        val delayed = timed
        val snapshot = withContext(Dispatchers.IO) {
            captureRam(delayed, { SharedResources.readPhoneRam(context) })
        }
        measuredAt = java.text.SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(java.util.Date(snapshot.time))
        info = snapshot.android
        linux = snapshot.linux
        if (compare) {
            val result = ShellAccess.readRamSummary(context)
            failure = result.failure
            details = RamBreakdown.parse(result.fields)
        }
        busy = false
    }
    fun measure(compare: Boolean, later: Boolean = false) {
        if (busy) return
        busy = true
        failure = null
        details = null
        linux = null
        info = null
        timed = later
        measuredAt = null
        advanced = compare
        request++
    }
    AlertDialog(
        onDismissRequest = close,
        title = { Text("Comparar RAM") },
        text = {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)) {
                TextButton(enabled = !busy, onClick = { measure(false, later = true) }) { Text("Medir en 10 s") }
                if (busy && timed) {
                    Text("Abre el panel del sistema desde Recientes y vuelve después de 10 segundos. Cerrar este cuadro cancela la medición.")
                }
                measuredAt?.let { Text("Medición · " + it, style = MaterialTheme.typography.bodySmall) }
                Text("RAM · Android", style = MaterialTheme.typography.titleSmall)
                val sample = info
                if (sample != null) {
                    Text(decimal(checkNotNull(sample.usedPercent)) + " % · " + gib(sample.total - sample.available),
                        style = MaterialTheme.typography.headlineSmall, color = MaterialTheme.colorScheme.primary)
                    Text("Disponible · " + gib(sample.available))
                    Text("Total accesible · " + gib(sample.total))
                    sample.advertised?.let { Text("Capacidad anunciada · " + gib(it)) }
                    Text(if (sample.low) "Android avisa de poca memoria." else "Sin aviso de memoria baja.",
                        color = if (sample.low) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurface)
                    Text("La burbuja RAM resta la memoria disponible del total accesible y redondea el porcentaje. DISP. muestra la disponible, que puede incluir memoria recuperable.",
                        style = MaterialTheme.typography.bodySmall)
                } else if (!busy) Text("Android no proporcionó una lectura válida.")
                val kernel = linux
                if (kernel != null) {
                    Text("Detalle de Linux", style = MaterialTheme.typography.titleSmall)
                    Text(decimal(kernel.usedPercent) + " % · " + kibToGiB(kernel.totalKiB - kernel.availableKiB),
                        style = MaterialTheme.typography.headlineSmall, color = MaterialTheme.colorScheme.primary)
                    Text("Disponible · " + kibToGiB(kernel.availableKiB))
                    Text("Total · " + kibToGiB(kernel.totalKiB))
                    kernel.freeKiB?.let { Text("Libre · " + kibToGiB(it)) }
                    kernel.fileCacheKiB?.let { Text("Caché de archivos · " + kibToGiB(it)) }
                    kernel.counters.forEach { (name, value) ->
                        Text(name + " · " + kibToGiB(value), style = MaterialTheme.typography.bodySmall)
                    }
                    Text("Linux estima lo disponible sin usar intercambio. Ya considera parte de la caché. Las dos lecturas se toman una tras otra y pueden diferir de Ajustes.",
                        style = MaterialTheme.typography.bodySmall)
                } else if (!busy) {
                    Text("El teléfono no proporcionó la lectura de Linux. Puedes seguir usando la burbuja RAM.")
                }
                if (busy && !timed) Text("Midiendo…")
                val extra = details
                if (extra != null) {
                    Text("Sin procesos en caché · " + decimal(extra.activePercent) + " %",
                        style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
                    Text("Total del diagnóstico · " + kibToGiB(extra.totalKiB))
                    Text("Procesos en caché · " + kibToGiB(extra.cachedProcessesKiB))
                    Text("Caché del kernel · " + kibToGiB(extra.cachedKernelKiB))
                    Text("Libre · " + kibToGiB(extra.freeKiB))
                    Text("Esta estimación descuenta ambas cachés y la RAM libre del total del diagnóstico. Las lecturas son consecutivas y pueden diferir de Ajustes.",
                        style = MaterialTheme.typography.bodySmall)
                } else if (advanced && !busy) {
                    Text(when (failure) {
                        ShellAccess.RamFailure.ACCESS -> "Revisa el servicio y la autorización de Shizuku."
                        ShellAccess.RamFailure.COMMAND -> "La consulta de memoria falló o superó el tiempo de espera."
                        ShellAccess.RamFailure.FORMAT -> "Android no devolvió un desglose de memoria reconocible."
                        null -> "Las cifras del desglose no se pudieron validar."
                    })
                    Text("La burbuja conserva su medición habitual.")
                }
                if (enabled && granted) {
                    Text("Shizuku permite consultar una vez los totales del sistema. WM no recibe la lista de aplicaciones.",
                        style = MaterialTheme.typography.bodySmall)
                    TextButton(enabled = !busy, onClick = { measure(true) }) { Text("Comparar con Shizuku") }
                } else if (ShellFeatures.offered) {
                    Text("Opcional · Para comparar también los procesos en caché, puedes autorizar Shizuku en Privacidad.",
                        style = MaterialTheme.typography.bodySmall)
                }
            }
        },
        dismissButton = { TextButton(enabled = !busy, onClick = { measure(false) }) { Text("Actualizar") } },
        confirmButton = { TextButton(onClick = close) { Text("Cerrar") } },
    )
}
