package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Intent
import android.os.SystemClock
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import com.wasimaster.wmkeyboard.content.R
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow

/** Opt-in, process-only. Never record metadata, app names, session IDs or raw errors. */
internal object EqTrace {
    enum class Event { START, STOP, PLAY, IDLE, CREATE, RELEASE, ERROR, GLOBAL_CREATE, GLOBAL_RELEASE, GLOBAL_ERROR, FIXED_CREATE, FIXED_ERROR }
    private val active = MutableStateFlow(false)
    val enabled = active.asStateFlow()
    private val log = MutableStateFlow(emptyList<String>())
    val entries = log.asStateFlow()
    private var start = 0L

    @Synchronized fun toggle(on: Boolean) {
        active.value = on
        log.value = emptyList()
        if (on) start = SystemClock.elapsedRealtime()
    }

    fun event(event: Event) = append(event.name)

    fun failure(event: Event, creating: Boolean, cause: RuntimeException) {
        if (!active.value) return
        val stage = if (creating) "CREATE" else "APPLY"
        val reason = when (cause) {
            is SecurityException -> "SECURITY"
            is UnsupportedOperationException -> "UNSUPPORTED"
            is IllegalArgumentException -> "ARGUMENT"
            is IllegalStateException -> "STATE"
            else -> "RUNTIME"
        }
        append("${event.name} · $stage · $reason")
    }

    @Synchronized private fun append(message: String) {
        if (!active.value) return
        log.value = log.value.takeLast(63) + "+${SystemClock.elapsedRealtime() - start} ms · $message"
    }
}

@Composable
fun MediaEqDiagnosticsView() {
    val context = LocalContext.current
    val enabled by EqTrace.enabled.collectAsState()
    Column {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.eq_diag_title), Modifier.weight(1f))
            Switch(enabled, EqTrace::toggle)
        }
        if (enabled) {
            val entries by EqTrace.entries.collectAsState()
            Text(stringResource(R.string.eq_diag_summary), style = MaterialTheme.typography.bodySmall)
            val granted = context.checkSelfPermission(android.Manifest.permission.MODIFY_AUDIO_SETTINGS) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
            val permission = stringResource(if (granted) R.string.eq_diag_granted else R.string.eq_diag_missing)
            Text(permission, style = MaterialTheme.typography.bodySmall)
            if (entries.isNotEmpty()) {
                Text(entries.takeLast(3).joinToString("\n"), style = MaterialTheme.typography.labelSmall)
                TextButton(onClick = {
                    val intent = Intent(Intent.ACTION_SEND).setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, permission + "\n" + entries.joinToString("\n"))
                    runCatching { context.startActivity(Intent.createChooser(intent, null)) }
                }) { Text(stringResource(R.string.eq_diag_share)) }
            }
        }
    }
}
