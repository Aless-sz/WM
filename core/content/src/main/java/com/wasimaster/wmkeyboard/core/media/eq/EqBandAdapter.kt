package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.*
import androidx.compose.ui.geometry.Offset
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.wasimaster.wmkeyboard.content.R
import kotlin.math.ln
import kotlin.math.roundToInt
import kotlin.math.sqrt

// WM profiles describe upper edges. A split inherits the level to its right.
internal fun List<MediaEqBand>.gainAt(hz: Int?): Float =
    if (hz == null) 0f else (firstOrNull { it.hz >= hz } ?: last()).db

internal fun adaptBands(source: List<MediaEqBand>, count: Int): List<MediaEqBand> {
    require(count in 3..20)
    val bands = MediaEqProfile.normalize(source).toMutableList()
    if (count == bands.size) return bands
    // Older reductions could collapse the entire bass range into a midrange
    // cutoff. Split that interval without changing its level on the next resize.
    if (bands.first().hz > MediaEqProfile.quickFrequencies.first()) {
        bands.add(0, MediaEqBand(31, bands.first().db, quick = false))
    }
    if (count < bands.size) return reduceBands(bands, count)
    while (bands.size < count) {
        val (low, high) = (bands.map { it.hz } + MediaEqProfile.MAX_HZ)
            .zipWithNext().filter { (a, b) -> b - a > 1 }.maxBy { (a, b) -> b.toDouble() / a }
        val hz = sqrt(low.toDouble() * high).roundToInt().coerceIn(low + 1, high - 1)
        bands.add(MediaEqBand(hz, bands.gainAt(hz), quick = false))
        bands.sortBy { it.hz }
    }
    return bands
}

// Best contiguous grouping by squared error over log frequency in the editor model.
// Evaluate from the original on every preview. Never read back a rounded preview.
private fun reduceBands(bands: List<MediaEqBand>, count: Int): List<MediaEqBand> {
    val n = bands.size
    val cost = Array(count + 1) { DoubleArray(n + 1) { Double.POSITIVE_INFINITY } }
    val cut = Array(count + 1) { IntArray(n + 1) }
    val level = Array(count + 1) { FloatArray(n + 1) }
    // Prefer evenly spaced edges when multiple partitions sound identical.
    val low = ln(bands.first().hz.toDouble())
    val span = ln(bands.last().hz.toDouble()) - low
    val weight = DoubleArray(n) { i ->
        val start = if (i == 0) MediaEqProfile.MIN_HZ - 0.5 else bands[i - 1].hz.toDouble()
        val end = if (i == n - 1) MediaEqProfile.MAX_HZ else bands[i].hz
        ln(end / start)
    }
    cost[0][0] = 0.0
    for (end in 1..n) {
        val logEdge = ln(bands[end - 1].hz.toDouble()) - low
        var w = 0.0
        var sum = 0.0
        var squares = 0.0
        for (start in end - 1 downTo 0) {
            val db = bands[start].db
            w += weight[start]
            sum += weight[start] * db
            squares += weight[start] * db * db
            val gain = (10 * sum / w).roundToInt() / 10.0
            val error = (squares - 2 * gain * sum + gain * gain * w).coerceAtLeast(0.0)
            for (k in 1..minOf(count, start + 1)) {
                // Never merge away the leftmost control. The rightmost edge
                // is already kept by construction.
                if (k == 1 && end != 1) continue
                val distance = logEdge - span * (k - 1) / (count - 1)
                val next = cost[k - 1][start] + error + 1e-9 * distance * distance
                if (next < cost[k][end]) {
                    cost[k][end] = next
                    cut[k][end] = start
                    level[k][end] = gain.toFloat()
                }
            }
        }
    }
    var end = n
    val result = (count downTo 1).map { k ->
        val edge = bands[end - 1].copy(db = level[k][end])
        end = cut[k][end]
        edge
    }.reversed()
    // Keep surviving quick controls, then fill any missing roles near low/mid/high.
    val quick = result.indices.filter { result[it].quick }.toMutableSet()
    for (anchor in listOf(0, count / 2, count - 1)) if (quick.size < 3) quick += anchor
    return result.mapIndexed { i, band -> band.copy(quick = i in quick) }
}

@Composable
internal fun EqBandAdapter(
    store: NamedEqPresets, draft: EqDraft, accent: Color, ink: Color, surface: Color, close: () -> Unit,
) {
    val context = LocalContext.current
    var count by remember(draft) { mutableStateOf(draft.curve.size) }
    val preview = remember(draft, count) { MediaEqState.adapted(draft.curve, count) }
    var stale by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(6.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(stringResource(R.string.wm_eq_adapt_title, draft.curve.size, count), color = ink)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            for (n in MediaEqLimits.bandChoices) {
                PadKey(n.toString(), if (n == count) surface else ink, if (n == count) accent else surface) { count = n }
            }
        }
        val limits by MediaEqOptions.limits.collectAsState()
        Canvas(Modifier.fillMaxWidth().height(60.dp).padding(5.dp)) {
            val mid = size.height / 2
            drawLine(ink.copy(alpha = .25f), Offset(0f, mid), Offset(size.width, mid))
            fun plot(curve: List<MediaEqBand>, color: Color, points: Boolean) {
                var x = 0f
                var y = mid - mid * curve.first().db / limits.maxDb
                for (band in curve) {
                    val next = size.width * MediaEqProfile.position(band.hz)
                    val gain = mid - mid * band.db / limits.maxDb
                    drawLine(color, Offset(x, y), Offset(x, gain), 1.6.dp.toPx())
                    drawLine(color, Offset(x, gain), Offset(next, gain), 1.6.dp.toPx())
                    if (points) drawCircle(color, 3.dp.toPx(), Offset(next, gain))
                    x = next
                    y = gain
                }
                drawLine(color, Offset(x, y), Offset(size.width, y), 1.6.dp.toPx())
            }
            plot(draft.curve, ink.copy(alpha = .45f), false)
            plot(preview, accent, true)
        }
        Text(stringResource(if (count < draft.curve.size) R.string.wm_eq_merge_hint else R.string.wm_eq_split_hint),
            color = ink, fontSize = 13.sp, lineHeight = 17.sp)
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            PadKey(stringResource(R.string.wm_eq_back), ink, surface, onClick = close)
            PadKey(stringResource(R.string.wm_eq_adapt_apply), surface, accent,
                enabled = !stale && count != draft.curve.size) {
                if (!draft.current(store)) stale = true
                else {
                    MediaEqState.resize(context, count)
                    close()
                }
            }
        }
        if (stale) Text(stringResource(R.string.wm_eq_stale), color = ink)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            preview.forEach {
                Text("${it.hz} Hz · ${it.db} dB", color = accent, fontSize = 12.sp)
            }
        }
    }
}
