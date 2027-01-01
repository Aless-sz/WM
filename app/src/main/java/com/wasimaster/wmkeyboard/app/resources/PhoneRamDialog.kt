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
    var info by remember { mutableStateOf<PhoneRam?>(null) }
    var details by remember { mutableStateOf<RamBreakdown?>(null) }
    var failure by remember { mutableStateOf<ShellAccess.RamFailure?>(null) }
    LaunchedEffect(request) {
        val compare = advanced
        info = withContext(Dispatchers.IO) {
            runCatching { SharedResources.phoneRam(context) }.getOrNull()?.takeIf { it.valid }
        }
        if (compare) {
            val result = ShellAccess.readRamSummary(context)
            failure = result.failure
            details = RamBreakdown.parse(result.fields)
        }
        busy = false
    }
    fun measure(compare: Boolean) {
        if (busy) return
        busy = true
        failure = null
        details = null
        info = null
        advanced = compare
        request++
    }
    AlertDialog(
        onDismissRequest = close,
        title = { Text("Comparar RAM") },
        text = {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Lectura puntual del teléfono", style = MaterialTheme.typography.titleSmall)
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
                if (busy) Text("Midiendo…")
                val extra = details
                if (extra != null) {
                    Text("Sin procesos en caché · " + decimal(extra.activePercent) + " %",
                        style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
                    Text("Total del diagnóstico · " + kibToGiB(extra.totalKiB))
                    Text("Procesos en caché · " + kibToGiB(extra.cachedProcessesKiB))
                    Text("Caché del kernel · " + kibToGiB(extra.cachedKernelKiB))
                    Text("Libre · " + kibToGiB(extra.freeKiB))
                    Text("Esta estimación descuenta ambas cachés y la RAM libre del total del diagnóstico. Las dos lecturas son consecutivas y pueden diferir de Ajustes.",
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
                    Text("El desglose de caché es opcional y requiere Shizuku autorizado en Privacidad. Las burbujas funcionan sin él.",
                        style = MaterialTheme.typography.bodySmall)
                }
            }
        },
        dismissButton = { TextButton(enabled = !busy, onClick = { measure(false) }) { Text("Actualizar") } },
        confirmButton = { TextButton(onClick = close) { Text("Cerrar") } },
    )
}
