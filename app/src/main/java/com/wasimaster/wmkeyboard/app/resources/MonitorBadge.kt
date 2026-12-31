package com.wasimaster.wmkeyboard.app.resources

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

/** The settings preview and the real overlay use the same lightweight renderer. */
internal class MonitorBadge(context: Context, val metric: Gauge) : View(context) {
    private val ink = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.CENTER }
    private val path = Path()
    private val bounds = RectF()
    var badge = Badge.defaultFor(metric)
        private set
    private var accent = Color.WHITE
    private var readings = emptyList<Reading>()
    private var valueText = "—"
    private var downX = 0f
    private var downY = 0f
    private val touchSlop = ViewConfiguration.get(context).scaledTouchSlop
    private var dragging = false
    var holdDock: ((Boolean) -> Unit)? = null
    var cancelMove: (() -> Unit)? = null
    var move: ((Float, Float, Boolean) -> Unit)? = null
    val badgeHeight get() = (badge.size * resources.displayMetrics.density).roundToInt()
    val badgeWidth get() = when (badge.shape) {
        BadgeShape.CIRCLE -> badgeHeight
        else -> (1.65f * badgeHeight).roundToInt()
    }

    fun render(config: Badge, color: Int, values: List<Reading>) {
        if (badge == config && color == accent && readings === values) return
        val resize = config.shape != badge.shape || config.size != badge.size
        badge = config
        accent = color
        readings = values
        val text = metric.label(values.lastOrNull()?.value)
        if (text != valueText || contentDescription == null) {
            valueText = text
            contentDescription = metric.title + " · " + text
        }
        if (resize) requestLayout()
        invalidate()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        setMeasuredDimension(resolveSize(badgeWidth, widthMeasureSpec), resolveSize(badgeHeight, heightMeasureSpec))
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        val value = readings.lastOrNull()?.value
        val alert = metric.temperature && badge.warning > 0 && value != null && value >= badge.warning
        val color = if (alert) Color.rgb(255, 135, 114) else badge.tint ?: accent
        val textOnly = badge.shape == BadgeShape.TEXT
        ink.clearShadowLayer()
        ink.style = Paint.Style.FILL
        ink.color = Color.rgb(19, 20, 25)
        val radius = if (badge.shape == BadgeShape.RECT) .21f * h else .5f * h
        if (!textOnly) canvas.drawRoundRect(0f, 0f, w, h, radius, radius, ink)
        ink.style = Paint.Style.STROKE
        ink.strokeWidth = .048f * h
        ink.color = color
        if (value != null && badge.style == DisplayStyle.ARC) {
            val scale = when (metric.unit) {
                "%", "°C" -> 100.0
                else -> readings.maxOfOrNull { abs(it.value ?: 0.0) }?.coerceAtLeast(1.0) ?: 1.0
            }
            val gap = .055f * h
            bounds.set(gap, gap, w - gap, h - gap)
            val sweep = 360f * (abs(value) / scale).toFloat().coerceAtMost(1f)
            ink.alpha = 48
            canvas.drawOval(bounds, ink)
            ink.color = color
            canvas.drawArc(bounds, -90f, sweep, false, ink)
        } else if (badge.style == DisplayStyle.LINE && readings.size >= 2) {
            path.reset()
            val start = (readings.size - 28).coerceAtLeast(0)
            var floor = Double.POSITIVE_INFINITY
            var peak = Double.NEGATIVE_INFINITY
            for (i in start..readings.lastIndex) {
                val v = readings[i].value ?: continue
                floor = minOf(floor, v)
                peak = maxOf(peak, v)
            }
            val range = max(1.0, peak - floor)
            var gap = true
            for (i in start..readings.lastIndex) {
                val v = readings[i].value
                if (v == null) gap = true else {
                    val x = w * (.22f + .56f * (i - start) / (readings.lastIndex - start))
                    val y = h * (.85f - .14f * ((v - floor) / range).toFloat())
                    if (gap) path.moveTo(x, y) else path.lineTo(x, y)
                    gap = false
                }
            }
            ink.strokeWidth = .026f * h
            canvas.drawPath(path, ink)
        }
        ink.style = Paint.Style.FILL
        ink.typeface = Typeface.DEFAULT_BOLD
        if (textOnly) ink.setShadowLayer(.06f * h, 0f, 0f, Color.BLACK)
        fun draw(s: String, factor: Float, line: Float) {
            ink.textSize = h * factor
            val measured = ink.measureText(s)
            if (measured > w * .74f) ink.textSize *= w * .74f / measured
            canvas.drawText(s, w / 2, h * line - (ink.ascent() + ink.descent()) / 2, ink)
        }
        val graph = badge.style == DisplayStyle.LINE
        draw(if (alert) "! ${metric.tag}" else if (metric == Gauge.CORE) "CPU ${badge.core}" else metric.tag, .164f, if (graph) .254f else .31f)
        ink.color = if (alert || textOnly) color else Color.WHITE
        draw(valueText, .28f, if (graph) .52f else .612f)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        val drag = move ?: return false
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                holdDock?.invoke(true)
                dragging = false
                downX = event.rawX
                downY = event.rawY
            }
            MotionEvent.ACTION_MOVE, MotionEvent.ACTION_UP -> {
                val dx = event.rawX - downX
                val dy = event.rawY - downY
                if (!dragging && max(abs(dx), abs(dy)) <= touchSlop) {
                    if (event.actionMasked == MotionEvent.ACTION_UP) holdDock?.invoke(false)
                    return true
                }
                dragging = event.actionMasked != MotionEvent.ACTION_UP
                drag(dx, dy, !dragging)
                downX = event.rawX
                downY = event.rawY
            }
            MotionEvent.ACTION_CANCEL -> {
                if (dragging) cancelMove?.invoke() else holdDock?.invoke(false)
                dragging = false
            }
            else -> return false
        }
        return true
    }
}
