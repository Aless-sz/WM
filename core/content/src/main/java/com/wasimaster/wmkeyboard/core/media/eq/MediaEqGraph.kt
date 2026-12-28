package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Display the requested control points, not a measurement of speaker response. */
@Composable
internal fun BandGraph(
    bands: List<MediaEqBand>, accent: Color, ink: Color, surface: Color, height: Dp,
    update: (List<MediaEqBand>) -> Unit, edit: (MediaEqBand) -> Unit,
) {
    var selected by remember { mutableStateOf(160) }
    val active = bands.firstOrNull { it.hz == selected } ?: bands.first()
    val latest by rememberUpdatedState(bands)
    val change by rememberUpdatedState(update)
    fun gain(db: Int) {
        change(latest.map { if (it.hz == selected) it.copy(db = db.coerceIn(-6, 6)) else it })
    }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        PadKey("−", accent, surface, enabled = active.db > -6) { selected = active.hz; gain(active.db - 1) }
        Text("${active.hz} Hz   ${active.db} dB", color = ink, fontSize = 14.sp)
        PadKey("+", accent, surface, enabled = active.db < 6) { selected = active.hz; gain(active.db + 1) }
    }
    Canvas(
        Modifier.fillMaxWidth().height(height).padding(horizontal = 12.dp)
            .pointerInput(bands.map { it.hz }) {
                val margin = 13.dp.toPx()
                val w = size.width - 2 * margin
                val h = size.height - 2 * margin
                if (w <= 0 || h <= 0) return@pointerInput
                awaitEachGesture {
                    val down = awaitFirstDown()
                    val nearest = latest.minByOrNull {
                        val x = margin + w * MediaEqProfile.position(it.hz)
                        val y = margin + h * (6 - it.db) / 12f
                        (Offset(x, y) - down.position).getDistanceSquared()
                    } ?: return@awaitEachGesture
                    val point = Offset(margin + w * MediaEqProfile.position(nearest.hz), margin + h * (6 - nearest.db) / 12f)
                    if ((point - down.position).getDistance() > 28.dp.toPx()) return@awaitEachGesture
                    selected = nearest.hz
                    down.consume()
                    var last = nearest.db
                    while (true) {
                        val event = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                        if (!event.pressed || event.isConsumed) break
                        val next = MediaEqProfile.dragGain(nearest.db, (event.position.y - down.position.y) / h)
                        if (next != last) { gain(next); last = next }
                        event.consume()
                    }
                }
            },
    ) {
        val m = 13.dp.toPx()
        val w = size.width - 2 * m
        val h = size.height - 2 * m
        if (w <= 0 || h <= 0) return@Canvas
        fun x(hz: Int) = m + w * MediaEqProfile.position(hz)
        fun y(db: Int) = m + h * (6 - db) / 12f
        for (db in -6..6 step 3) drawLine(ink.copy(alpha = if (db == 0) .44f else .12f),
            Offset(m, y(db)), Offset(size.width - m, y(db)), 1.dp.toPx())
        for (hz in listOf(40, 100, 500, 1000, 5000, 16000)) {
            drawLine(ink.copy(alpha = .12f), Offset(x(hz), m), Offset(x(hz), m + h))
        }
        val curve = Path().apply {
            moveTo(m, y(bands.first().db))
            for (band in bands) lineTo(x(band.hz), y(band.db))
            lineTo(m + w, y(bands.last().db))
        }
        drawPath(curve, accent, style = Stroke(width = 2.5.dp.toPx()))
        curve.lineTo(m + w, m + h)
        curve.lineTo(m, m + h)
        curve.close()
        drawPath(curve, Brush.verticalGradient(listOf(accent.copy(alpha = .32f), Color.Transparent)))
        for (band in bands.sortedBy { it.hz == active.hz }) {
            val at = Offset(x(band.hz), y(band.db))
            if (band.hz == active.hz) drawCircle(accent.copy(alpha = .25f), 13.dp.toPx(), at)
            drawCircle(accent, if (band.hz == active.hz) 8.dp.toPx() else 6.dp.toPx(), at)
            drawCircle(surface, 3.dp.toPx(), at)
        }
    }
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        for (band in bands) {
            val custom = band.hz !in MediaEqProfile.quickFrequencies
            val chosen = band.hz == active.hz
            PadKey("${band.hz} Hz" + if (chosen && custom) " ✎" else "", if (chosen) accent else ink, surface) {
                if (chosen && custom) edit(band) else selected = band.hz
            }
        }
    }
}
