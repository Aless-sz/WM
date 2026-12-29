package com.wasimaster.wmkeyboard.app.media

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import com.wasimaster.wmkeyboard.content.R
import com.wasimaster.wmkeyboard.core.media.eq.MediaEqArchive
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream

/** Scoped system picker. Neither permissions nor persistent grants are needed. */
@Composable
internal fun EqPresetFiles(hasPresets: Boolean) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var message by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    fun transfer(uri: Uri?, writing: Boolean) {
        if (uri == null || busy) return
        busy = true
        message = ""
        scope.launch {
            try {
                message = withContext(Dispatchers.IO) {
                    require(uri.scheme == "content")
                    if (writing) {
                        val bytes = MediaEqArchive.export(context)
                        checkNotNull(context.contentResolver.openOutputStream(uri, "wt")).use { it.write(bytes) }
                        context.getString(R.string.wm_eq_export_ok)
                    } else {
                        val buffer = ByteArrayOutputStream()
                        checkNotNull(context.contentResolver.openInputStream(uri)).use { input ->
                            val block = ByteArray(4096)
                            while (true) {
                                val n = input.read(block)
                                if (n < 0) break
                                require(n > 0 && buffer.size() + n <= MediaEqArchive.MAX_BYTES)
                                buffer.write(block, 0, n)
                            }
                        }
                        val count = MediaEqArchive.importFile(context, buffer.toByteArray())
                        if (count < 0) context.getString(R.string.wm_eq_import_conflict)
                        else context.getString(R.string.wm_eq_import_ok, count)
                    }
                }
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                message = context.getString(R.string.wm_eq_file_error)
            } finally {
                busy = false
            }
        }
    }
    val save = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) {
        transfer(it, writing = true)
    }
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) {
        transfer(it, writing = false)
    }
    Row(Modifier.horizontalScroll(rememberScrollState())) {
        TextButton(enabled = !busy, onClick = {
            runCatching { pick.launch(arrayOf("application/json", "text/plain")) }
                .onFailure { message = context.getString(R.string.wm_eq_file_error) }
        }) { Text(stringResource(R.string.wm_eq_import)) }
        TextButton(enabled = !busy && hasPresets, onClick = {
            runCatching { save.launch("WM-EQ.json") }
                .onFailure { message = context.getString(R.string.wm_eq_file_error) }
        }) { Text(stringResource(R.string.wm_eq_export)) }
    }
    if (message.isNotEmpty()) Text(
        message,
        modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
        style = MaterialTheme.typography.bodySmall,
    )
}
