package com.wasimaster.wmkeyboard.core.media.eq

import android.view.HapticFeedbackConstants
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalView
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.wasimaster.wmkeyboard.content.R
import kotlin.math.abs

private data class GraphMove(
    val before: List<MediaEqBand>,
    val after: List<MediaEqBand>,
    val originalHz: Int,
)

/** Display the requested control points, not a measurement of speaker response. */
@Composable
internal fun ColumnScope.BandGraph(
    bands: List<MediaEqBand>, accent: Color, ink: Color, surface: Color,
    selected: Int, select: (Int) -> Unit,
    update: (List<MediaEqBand>) -> Unit, motion: Boolean, edit: (MediaEqBand) -> Unit,
) {
    val context = LocalContext.current
    val view = LocalView.current
    val active = bands.firstOrNull { it.hz == selected } ?: bands.first()
    val labels = rememberTextMeasurer()
    val curve = remember { Path() }
    val fill = remember(accent) { Brush.verticalGradient(listOf(accent.copy(alpha = .32f), Color.Transparent)) }
    val limits by MediaEqOptions.limits.collectAsState()
    val maxDb = limits.maxDb
    val ticks = remember(maxDb) { listOf("+$maxDb" to maxDb, "0" to 0, "−$maxDb" to -maxDb) }
    val density = LocalDensity.current
    val tickLabels = remember(labels, ticks, ink, density, LocalLayoutDirection.current) {
        val style = TextStyle(color = ink.copy(alpha = .68f), fontSize = 10.sp)
        ticks.map { (title, db) -> labels.measure(title, style) to db.toFloat() }
    }
    val stroke = remember(density) { Stroke(with(density) { 2.5.dp.toPx() }, join = StrokeJoin.Round) }
    val xs = remember(bands.size) { FloatArray(bands.size) }
    var undo by remember { mutableStateOf<GraphMove?>(null) }
    var dragging by remember { mutableStateOf(false) }
    // Read the animated value only while drawing. Pointer input and audio always
    // see the real curve. Discard animations as soon as a gesture starts.
    val levels = if (!motion || dragging) null else bands.map { band ->
        androidx.compose.runtime.key(band.hz) {
            androidx.compose.animation.core.animateFloatAsState(
                band.db, androidx.compose.animation.core.tween(145), label = "eqCurve",
            )
        }
    }
    fun gain(db: Float) {
        if (MediaEqState.bands.value != bands) return
        val next = bands.map { if (it == active) it.copy(db = db.tenth(maxDb)) else it }
        select(active.hz)
        undo = GraphMove(bands, next, active.hz)
        update(next)
    }
    val editLabel = stringResource(R.string.wm_eq_edit, active.hz)
    Row(Modifier.horizontalScroll(rememberScrollState()), verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        PadKey("−", accent, surface, enabled = active.db > -maxDb) { gain(active.db - .1f) }
        Row(
            Modifier.clip(RoundedCornerShape(16.dp)).background(accent.copy(alpha = .13f))
                .clickable(role = Role.Button, onClickLabel = editLabel) { edit(active) }
                .padding(horizontal = 10.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text("${active.hz} Hz   ${active.db} dB", color = ink, fontSize = 14.sp, lineHeight = 18.sp)
            Text("  ✎", color = accent, fontSize = 13.sp)
        }
        PadKey("+", accent, surface, enabled = active.db < maxDb) { gain(active.db + .1f) }
        undo?.takeIf { it.after == bands && !dragging }?.let { previous ->
            val undoLabel = stringResource(R.string.wm_eq_undo)
            PadKey("↶", accent, surface, Modifier.semantics { contentDescription = undoLabel }) {
                if (MediaEqState.bands.value == previous.after) {
                    select(previous.originalHz)
                    update(previous.before)
                }
                undo = null
            }
        }
    }
    val help = stringResource(R.string.wm_eq_drag_help)
    Canvas(
        Modifier.fillMaxWidth().weight(1f).padding(horizontal = 12.dp)
            .semantics { contentDescription = help }
            // Keying this detector by Hz would cancel a drag on its first horizontal move.
            .pointerInput(context, view, maxDb) {
                awaitEachGesture {
                    val down = awaitFirstDown()
                    val bounds = size
                    val margin = 13.dp.toPx()
                    val w = bounds.width - 2 * margin
                    val h = bounds.height - 2 * margin
                    if (w <= 0 || h <= 0) return@awaitEachGesture
                    val initial = MediaEqState.bands.value
                    fun point(band: MediaEqBand) = Offset(
                        margin + w * MediaEqProfile.position(band.hz),
                        margin + h * (maxDb - band.db) / (2f * maxDb),
                    )
                    val original = initial.minByOrNull { (point(it) - down.position).getDistanceSquared() }
                        ?: return@awaitEachGesture
                    if ((point(original) - down.position).getDistance() > 28.dp.toPx()) return@awaitEachGesture
                    down.consume()
                    select(original.hz)
                    val others = initial.filterNot { it == original }
                    var previous = original
                    var expected = initial
                    var edited = false
                    // Ignore a little lateral finger wobble during vertical-only adjustments.
                    val threshold = 3.dp.toPx()
                    var horizontal = false
                    val verticalThreshold = minOf(1.dp.toPx(), .08f * h / (2f * maxDb))
                    var vertical = false
                    dragging = true
                    try {
                        while (true) {
                            val event = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                            if (event.isConsumed || bounds != size) break
                            val delta = event.position - down.position
                            if (abs(delta.x) >= threshold) horizontal = true
                            if (abs(delta.y) >= verticalThreshold) vertical = true
                            val raw = original.db - 2f * maxDb * delta.y / h
                            val db = if (vertical) touchGain(raw, previous.db, maxDb) else original.db
                            val hz = if (horizontal) MediaEqProfile.draggedHz(original.hz, others, delta.x / w)
                                else original.hz
                            if (hz != previous.hz || db != previous.db) {
                                val moved = original.copy(hz = hz, db = db)
                                // All stationary points already have the right order.
                                val index = others.indexOfFirst { it.hz > moved.hz }
                                val next = ArrayList<MediaEqBand>(initial.size)
                                next.addAll(others)
                                next.add(if (index < 0) others.size else index, moved)
                                if (!MediaEqState.previewMove(expected, next)) break
                                if (previous.db != 0f && moved.db == 0f) {
                                    view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                                }
                                previous = moved
                                expected = next
                                edited = true
                                select(moved.hz)
                            }
                            event.consume()
                            if (!event.pressed) break
                        }
                    } finally {
                        dragging = false
                        if (edited && MediaEqState.bands.value == expected) {
                            MediaEqState.persist(context)
                            undo = if (initial != expected) GraphMove(initial, expected, original.hz) else null
                        }
                    }
                }
            },
    ) {
        val m = 13.dp.toPx()
        val w = size.width - 2 * m
        val h = size.height - 2 * m
        if (w <= 0 || h <= 0) return@Canvas
        for (i in bands.indices) xs[i] = m + w * MediaEqProfile.position(bands[i].hz)
        fun y(db: Float) = m + h * (maxDb - db) / (2f * maxDb)
        fun level(i: Int) = levels?.get(i)?.value ?: bands[i].db
        val selectedIndex = bands.indexOf(active)
        val center = Offset(xs[selectedIndex], y(level(selectedIndex)))
        if (h > 55.dp.toPx()) {
            val gap = 12.dp.toPx()
            for ((label, db) in tickLabels) {
                val at = y(db)
                if (bands.indices.any { xs[it] < m + gap && abs(y(level(it)) - at) < gap }) continue
                drawText(label, topLeft = Offset(0f, at - label.size.height / 2f))
            }
        }
        curve.apply {
            reset()
            moveTo(m, y(level(0)))
            // Rounded links stay between their endpoints. This is the editable
            // profile, not a measured response or a calculated Q curve.
            lineTo(xs.first(), y(level(0)))
            for (index in 1 until bands.size) {
                val dx = (xs[index] - xs[index - 1]) * .38f
                cubicTo(xs[index - 1] + dx, y(level(index - 1)), xs[index] - dx, y(level(index)),
                    xs[index], y(level(index)))
            }
            lineTo(m + w, y(level(bands.lastIndex)))
        }
        drawPath(curve, accent, style = stroke)
        curve.lineTo(m + w, m + h)
        curve.lineTo(m, m + h)
        curve.close()
        drawPath(curve, fill)
        for (i in bands.indices) {
            if (i == selectedIndex) continue
            val at = Offset(xs[i], y(level(i)))
            drawCircle(accent, 6.dp.toPx(), at)
            drawCircle(surface, 3.dp.toPx(), at)
        }
        drawCircle(accent.copy(alpha = .25f), (if (dragging) 18.dp else 13.dp).toPx(), center)
        drawCircle(accent, 8.dp.toPx(), center)
        drawCircle(surface, 3.dp.toPx(), center)
    }
    val frequencies = androidx.compose.runtime.key(bands.size) { rememberScrollState() }
    Row(Modifier.horizontalScroll(frequencies), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        for (band in bands) {
            val custom = !band.quick
            val chosen = band.hz == active.hz
            PadKey(
                "${band.hz} Hz" + if (chosen && custom) " ✎" else "",
                if (chosen) accent else ink,
                if (chosen) accent.copy(alpha = .2f) else surface,
                compact = bands.size > 5,
            ) {
                if (chosen) edit(band) else select(band.hz)
            }
        }
    }
}
