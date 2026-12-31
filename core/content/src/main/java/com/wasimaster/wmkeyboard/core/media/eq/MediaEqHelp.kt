package com.wasimaster.wmkeyboard.core.media.eq

import android.animation.ValueAnimator
import android.os.Build
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.wasimaster.wmkeyboard.content.R
import kotlin.math.roundToInt

@Composable
internal fun EqHelpButton(graph: Boolean, icon: ImageVector?, reduceMotion: Boolean) {
    var visible by remember { mutableStateOf(false) }
    val title = stringResource(R.string.wm_eq_help, stringResource(if (graph) R.string.wm_eq_graph else R.string.wm_eq_bands))
    IconButton(onClick = { visible = true }, modifier = Modifier.semantics { contentDescription = title }) {
        if (icon == null) Text("?") else Icon(
            icon, contentDescription = null, modifier = Modifier.size(18.dp),
            tint = MaterialTheme.colorScheme.primary.copy(alpha = .85f),
        )
    }
    if (!visible) return
    val still = reduceMotion || (Build.VERSION.SDK_INT >= 26 && !ValueAnimator.areAnimatorsEnabled())
    var mode by remember { mutableStateOf(graph) }
    var replay by remember { mutableStateOf(0) }
    var explain by remember { mutableStateOf(false) }
    val dismiss = { visible = false }
    val modeLabel = stringResource(if (mode) R.string.wm_eq_graph else R.string.wm_eq_bands)
    AlertDialog(
        onDismissRequest = dismiss,
        title = { Text(stringResource(R.string.wm_eq_help, modeLabel)) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(stringResource(R.string.wm_eq_demo), color = MaterialTheme.colorScheme.primary,
                    style = MaterialTheme.typography.labelLarge)
                EqExample(mode, still, replay)
                Text(stringResource(if (mode) R.string.wm_eq_guide_graph else R.string.wm_eq_guide_bands))
                TextButton(onClick = { mode = !mode }) {
                    Text(stringResource(if (mode) R.string.wm_eq_demo_bands else R.string.wm_eq_demo_graph))
                }
                TextButton(onClick = { explain = !explain }) { Text(stringResource(R.string.wm_eq_learn)) }
                if (explain) Text(stringResource(R.string.wm_eq_guide_audio))
            }
        },
        confirmButton = { TextButton(onClick = dismiss) { Text(stringResource(R.string.wm_eq_ok)) } },
        dismissButton = {
            if (!still) TextButton(onClick = { replay++ }) { Text(stringResource(R.string.wm_eq_replay)) }
        },
    )
}

/** Local normalized coordinates. Never mount a real gain gesture or write a preset. */
@Composable
private fun EqExample(graph: Boolean, still: Boolean, replay: Int) {
    var manual by remember(graph, replay) { mutableStateOf<Offset?>(null) }
    val animation = remember(graph, replay) { Animatable(if (still) 1f else 0f) }
    val interacting = manual != null
    LaunchedEffect(animation, interacting, still) {
        if (!interacting && !still) animation.animateTo(1f,
            tween(durationMillis = 1500, delayMillis = 320, easing = FastOutSlowInEasing))
    }
    val progress = if (still) 1f else animation.value
    val description = stringResource(R.string.wm_eq_demo_control)
    val accent = MaterialTheme.colorScheme.primary
    val paper = MaterialTheme.colorScheme.surfaceContainerHighest
    val line = MaterialTheme.colorScheme.onSurface.copy(alpha = .18f)
    val hz = if (graph) manual?.let { MediaEqProfile.frequency(it.x) } ?: MediaEqProfile.frequency(
        MediaEqProfile.position(500) + (MediaEqProfile.position(850) - MediaEqProfile.position(500)) * progress,
    ) else 500
    val gain = manual?.y ?: (progress / 3f)
    Column(
        Modifier.fillMaxWidth().background(paper, RoundedCornerShape(16.dp)),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        val curve = remember { Path() }
        Canvas(Modifier.fillMaxWidth().height(144.dp)
            .semantics { contentDescription = description }
            .pointerInput(graph, replay) {
                val margin = 18.dp.toPx()
                detectDragGestures { change, _ ->
                    change.consume()
                    val x = (change.position.x - margin) / (size.width - 2 * margin).coerceAtLeast(1f)
                    val y = (size.height / 2f - change.position.y) / (size.height / 2f - margin).coerceAtLeast(1f)
                    manual = Offset(x.coerceIn(0f, 1f), y.coerceIn(-1f, 1f))
                }
            }) {
            val m = 18.dp.toPx()
            val mid = center.y
            val h = (mid - m).coerceAtLeast(1f)
            val w = (size.width - 2 * m).coerceAtLeast(1f)
            val point = Offset(if (graph) m + w * MediaEqProfile.position(hz) else center.x, mid - h * gain)
            if (graph) {
                for (i in 0..4) {
                    val x = m + i * w / 4
                    val y = m + i * h / 2
                    drawLine(line, Offset(x, m), Offset(x, mid + h))
                    drawLine(line, Offset(m, y), Offset(m + w, y))
                }
                curve.reset()
                curve.moveTo(m, mid)
                curve.cubicTo(m + w * .2f, mid, point.x - w * .12f, point.y, point.x, point.y)
                curve.cubicTo(point.x + w * .12f, point.y, m + w * .8f, mid, m + w, mid)
                drawPath(curve, accent, style = Stroke(2.dp.toPx()))
                drawCircle(accent, 7.dp.toPx(), point)
                drawCircle(paper, 3.dp.toPx(), point)
            } else {
                for (i in -1..1) {
                    val x = center.x + i * w * .36f
                    val y = if (i == 0) point.y else mid
                    drawLine(line, Offset(x, m), Offset(x, mid + h), 10.dp.toPx(), StrokeCap.Round)
                    drawLine(accent, Offset(x, y), Offset(x, mid + h), 10.dp.toPx(), StrokeCap.Round)
                    drawLine(accent, Offset(x - 9.dp.toPx(), y), Offset(x + 9.dp.toPx(), y), 3.dp.toPx(), StrokeCap.Round)
                }
            }
            drawCircle(accent.copy(alpha = .22f), 15.dp.toPx(), point)
            drawCircle(accent.copy(alpha = .75f), 15.dp.toPx(), point, style = Stroke(1.dp.toPx()))
        }
        Text("$hz Hz · ${(gain * 6).roundToInt()} dB", style = MaterialTheme.typography.titleSmall, color = accent)
    }
}
