package com.wasimaster.wmkeyboard.app.resources

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.view.animation.DecelerateInterpolator
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.Configuration
import android.graphics.PixelFormat
import android.graphics.Rect
import android.hardware.input.InputManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.view.Gravity
import android.view.WindowInsets
import android.view.WindowManager
import android.view.WindowManager.LayoutParams
import androidx.core.content.ContextCompat
import com.wasimaster.wmkeyboard.core.perf.KeyboardCounters
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.roundToInt

/** Only recover committed indicators on a system restart of the existing foreground service. */
internal object MonitorSession {
    // All mutations are on the main thread. Only the service consumes tentative settings.
    val active = MutableStateFlow(emptyMap<Gauge, Badge>())
    val shown = MutableStateFlow(emptyMap<Gauge, Badge>())
    val hidden = MutableStateFlow(emptySet<Gauge>())
    val history = MutableStateFlow(emptyMap<Gauge, List<Reading>>())
    val error = MutableStateFlow<String?>(null)
    val accent = MutableStateFlow(0xffb3c7ff.toInt())
    private val drafts = mutableMapOf<Gauge, BadgeDraft>()
    private var savedCoreHistory: List<Reading>? = null
    private fun prefs(context: Context) = context.getSharedPreferences("wm_indicators", Context.MODE_PRIVATE)
    fun load(context: Context, metric: Gauge) = Badge.decode(metric, prefs(context).getString(metric.name, null))

    private const val RUNNING = "running_indicators"
    private var app: Context? = null

    private fun checkpoint(context: Context) {
        app = context.applicationContext
        val selection = active.value.keys.mapTo(mutableSetOf()) { it.name }
        prefs(context).edit().putStringSet(RUNNING, selection).apply()
    }

    // Called only on a sticky service restart. Never launch on boot or app startup.
    internal fun recover(context: Context) {
        if (shown.value.isNotEmpty() || hidden.value.isNotEmpty()) return
        if (!Settings.canDrawOverlays(context)) {
            prefs(context).edit().remove(RUNNING).apply()
            return
        }
        val store = prefs(context)
        val saved = store.getStringSet(RUNNING, null).orEmpty().toMutableSet()
        // A sticky restart from 573 may name both RAM badges. Keep the user's primary style.
        if (saved.remove("LINUX_RAM")) {
            val edit = store.edit()
            if (saved.add(Gauge.RAM.name) && !store.contains(Gauge.RAM.name)) {
                store.getString("LINUX_RAM", null)?.let { edit.putString(Gauge.RAM.name, it) }
            }
            edit.putStringSet(RUNNING, saved).apply()
        }
        val restored = Gauge.entries.filter { it != Gauge.GLOBAL_FPS && it.name in saved }
            .associateWith { load(context, it) }
        app = context.applicationContext
        active.value = restored
        shown.value = restored
    }

    /** A keyboard editor may be opened over a Resources sheet. Never steal its preview. */
    fun beginQuickEdit(draft: BadgeDraft): Boolean {
        if (draft.metric in drafts) return false
        begin(draft)
        return true
    }

    fun owns(draft: BadgeDraft) = drafts[draft.metric] === draft

    fun begin(draft: BadgeDraft) {
        discard(draft.metric)
        drafts[draft.metric] = draft
    }

    fun preview(context: Context, draft: BadgeDraft, style: Badge, enabled: Boolean) {
        if (drafts[draft.metric] !== draft) return
        draft.configure(style)
        draft.enabled = enabled
        if (draft.metric == Gauge.CORE) {
            val original = active.value[Gauge.CORE] ?: load(context, Gauge.CORE)
            if (draft.badge.core == original.core) restoreCoreHistory()
            else if (savedCoreHistory == null || shown.value[Gauge.CORE]?.core != draft.badge.core) {
                if (savedCoreHistory == null) savedCoreHistory = history.value[Gauge.CORE].orEmpty()
                history.value -= Gauge.CORE
            }
        }
        refresh(context)
    }

    fun move(context: Context, metric: Gauge, x: Float, y: Float) {
        val live = shown.value[metric] ?: return
        val draft = drafts[metric]
        if (draft != null) {
            draft.move(x, y)
            refresh(context)
        } else save(context, metric, live.moved(x, y), true)
    }

    private fun restoreCoreHistory() {
        val points = savedCoreHistory ?: return
        savedCoreHistory = null
        history.value = if (points.isEmpty()) history.value - Gauge.CORE
            else history.value + (Gauge.CORE to points)
    }

    private fun discard(metric: Gauge) {
        drafts.remove(metric)
        if (metric == Gauge.CORE) restoreCoreHistory()
    }

    fun cancel(context: Context, draft: BadgeDraft) {
        if (drafts[draft.metric] !== draft) return
        discard(draft.metric)
        refresh(context)
    }

    fun commit(context: Context, draft: BadgeDraft, style: Badge, enabled: Boolean) {
        if (drafts[draft.metric] !== draft) return
        draft.configure(style)
        save(context, draft.metric, draft.badge, enabled)
    }

    fun hideAll() {
        if (active.value.isNotEmpty()) hidden.value = active.value.keys.toSet()
        clearWindows()
    }

    fun restore(context: Context) {
        val selection = hidden.value
        if (selection.isEmpty()) return
        if (!Settings.canDrawOverlays(context)) return failed()
        selection.forEach { discard(it) }
        active.value = selection.associateWith { load(context, it) }
        checkpoint(context)
        hidden.value = emptySet()
        refresh(context)
        if (error.value != null) hidden.value = selection
    }

    private fun clearWindows() {
        drafts.clear()
        restoreCoreHistory()
        active.value = emptyMap()
        shown.value = emptyMap()
        app?.let { prefs(it).edit().remove(RUNNING).apply() }
    }

    fun stopAll() {
        hidden.value = emptySet()
        clearWindows()
    }

    fun reset(context: Context) {
        stopAll()
        history.value = emptyMap()
        error.value = null
        prefs(context).edit().clear().apply()
    }

    fun save(context: Context, metric: Gauge, badge: Badge, enabled: Boolean) {
        discard(metric)
        val normalized = badge.normalized()
        if (metric == Gauge.CORE && load(context, metric).core != normalized.core) history.value -= metric
        prefs(context).edit().putString(metric.name, normalized.encode()).apply()
        error.value = null
        if (!enabled || metric == Gauge.GLOBAL_FPS) {
            active.value -= metric
        } else {
            if (!Settings.canDrawOverlays(context)) return failed()
            hidden.value = emptySet()
            active.value += metric to normalized
        }
        checkpoint(context)
        refresh(context)
    }

    private fun refresh(context: Context) {
        val next = drafts.values.fold(active.value) { badges, draft -> draft.overlayOn(badges) }
        val start = shown.value.isEmpty() && next.isNotEmpty()
        if (start && !Settings.canDrawOverlays(context)) return failed()
        shown.value = next
        if (start) runCatching {
            error.value = null
            checkNotNull(ContextCompat.startForegroundService(context, Intent(context, MonitorService::class.java)))
        }.onFailure { failed() }
    }

    fun failed() {
        clearWindows()
        error.value = "No se pudo mostrar el indicador. Revisa el permiso para aparecer sobre otras aplicaciones."
    }
}

/** USER_PRESENT can precede keyguard dismissal on fingerprint unlock (see IME #793).
 * Retry only during the transition. Never infer an unlock from the broadcast alone. */
internal class MonitorWakeGate(
    private val visible: () -> Boolean,
    private val publish: (Boolean) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())
    private val intervals = longArrayOf(100, 200, 400, 800, 1500, 2000)
    private var attempt = 0
    private val retry = Runnable { checkVisibility() }

    fun wake() {
        main.removeCallbacks(retry)
        attempt = 0
        checkVisibility()
    }

    private fun checkVisibility() {
        val ready = visible()
        if (!ready && attempt < intervals.size) main.postDelayed(retry, intervals[attempt++])
        publish(ready)
    }

    fun sleep() {
        main.removeCallbacks(retry)
        publish(false)
    }
}

@Suppress("DEPRECATION")
internal class MonitorService : Service() {
    private val scope = CoroutineScope(Dispatchers.Main.immediate + SupervisorJob())
    private val manager by lazy { getSystemService(WINDOW_SERVICE) as WindowManager }
    private val windows = mutableMapOf<Gauge, Overlay>()
    private val awake = MutableStateFlow(false)
    private val wakeGate = MonitorWakeGate(::visible) { awake.value = it }
    private var started = false
    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> wakeGate.sleep()
                Intent.ACTION_SCREEN_ON, Intent.ACTION_USER_PRESENT -> wakeGate.wake()
            }
        }
    }

    private fun visible() = getSystemService(PowerManager::class.java)?.isInteractive == true &&
        getSystemService(KeyguardManager::class.java)?.isKeyguardLocked != true

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP) MonitorSession.stopAll()
        if (intent == null) MonitorSession.recover(this)
        if (MonitorSession.shown.value.isEmpty()) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        if (started) return START_STICKY
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                getSystemService(NotificationManager::class.java)?.createNotificationChannel(
                    NotificationChannel(CHANNEL, "Indicadores de rendimiento", NotificationManager.IMPORTANCE_LOW))
            }
            val stop = PendingIntent.getService(this, 0, Intent(this, MonitorService::class.java).setAction(STOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
            startForeground(8304, builder.setSmallIcon(android.R.drawable.ic_menu_info_details)
                .setContentTitle("Indicadores de rendimiento")
                .setContentText("WM muestra tus indicadores. Los datos se quedan en este dispositivo.")
                .setOngoing(true)
                .addAction(Notification.Action.Builder(null, "Detener", stop).build()).build())
            ContextCompat.registerReceiver(this, receiver, IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_USER_PRESENT)
            }, ContextCompat.RECEIVER_NOT_EXPORTED)
            started = true
            wakeGate.wake()
            observe()
        } catch (_: RuntimeException) {
            MonitorSession.failed()
            stopSelf(startId)
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    private fun observe() {
        val active = MonitorSession.shown
        scope.launch {
            combine(active, awake, MonitorSession.accent) { settings, on, _ ->
                if (on) settings else emptyMap()
            }.collect { current ->
                if (active.value.isEmpty()) stopSelf()
                runCatching {
                    (windows.keys - current.keys).forEach { windows.remove(it)?.remove() }
                    current.forEach { (g, config) ->
                        windows.getOrPut(g) { Overlay(g) }.update(config)
                    }
                    layout()
                }.onFailure { MonitorSession.failed() }
            }
        }
        scope.launch {
            // Keep the other gauges' deltas and deadlines when one is toggled or edited.
            val sampler = withContext(Dispatchers.IO) { MonitorSampler(applicationContext) }
            val next = mutableMapOf<Gauge, Long>()
            var previous = emptyMap<Gauge, Pair<Long, Int>>()
            combine(active, awake) { settings, on ->
                if (on) settings.mapValues { it.value.interval to it.value.core } else emptyMap()
            }.distinctUntilChanged().collectLatest { rates ->
                KeyboardCounters.enable(Gauge.FPS in rates || Gauge.JANK in rates, Gauge.LATENCY in rates)
                sampler.keepOnly(rates.keys)
                next.keys.retainAll(rates.keys)
                for ((g, rate) in rates) if (previous[g] != rate) next[g] = 0L
                previous = rates
                if (rates.isEmpty()) return@collectLatest
                while (isActive) {
                    val now = SystemClock.elapsedRealtime()
                    val due = active.value.filterKeys { (next[it] ?: Long.MAX_VALUE) <= now }
                    if (due.isNotEmpty()) {
                        val results = withContext(Dispatchers.IO) {
                            if (Settings.canDrawOverlays(this@MonitorService)) sampler.sample(due) else null
                        }
                        if (results == null) {
                            MonitorSession.failed()
                            break
                        }
                        val history = MonitorSession.history.value.toMutableMap()
                        for ((g, value) in results) {
                            if (active.value[g]?.core != due[g]?.core) continue
                            val source = if (g == Gauge.GPU_TEMP) sampler.gpuSource else null
                            val updated = history[g].orEmpty().appendReading(Reading(now, value, source))
                            history[g] = updated
                            windows[g]?.draw(updated)
                            next[g] = now + due.getValue(g).interval
                        }
                        MonitorSession.history.value = history
                    }
                    delay((next.values.minOrNull()!! - SystemClock.elapsedRealtime()).coerceAtLeast(50L))
                }
            }
        }
    }

    private inner class Overlay(val metric: Gauge) {
        val badge = MonitorBadge(this@MonitorService, metric)
        val params = LayoutParams(
            if (Build.VERSION.SDK_INT >= 26) LayoutParams.TYPE_APPLICATION_OVERLAY else LayoutParams.TYPE_PHONE,
            LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.TOP or Gravity.LEFT }
        private var full = false
        var added = false
        val hidden get() = full && badge.badge.immersive
        val box = Rect()
        val applied = LayoutParams()
        private var dragging = false
        private var sampled = false
        private val maxX get() = (resources.displayMetrics.widthPixels - params.width).coerceAtLeast(1)
        private val maxY get() = (resources.displayMetrics.heightPixels - params.height).coerceAtLeast(1)
        private var slide: ValueAnimator? = null

        private var revealAnimator: ValueAnimator? = null
        private var expanded = false

        private fun collapse() {
            revealAnimator?.apply { removeAllListeners(); cancel() }
            revealAnimator = null
            expanded = false
            if (badge.historyOnLeft) params.x += params.width - badge.badgeWidth
            badge.historyOnLeft = false
            badge.reveal = 0f
            params.width = badge.badgeWidth
        }

        private fun toggleHistory() {
            if (!added || hidden || dragging || badge.badge.pass || slide?.isRunning == true) return
            if (params.width == badge.badgeWidth) {
                val left = params.x
                val right = maxX - left
                val room = minOf(badge.badgeHeight * 2, maxOf(left, right))
                if (room < badge.badgeHeight) return
                badge.historyOnLeft = left > right
                if (badge.historyOnLeft) params.x -= room
                params.width += room
                layout()
            }
            expanded = !expanded
            revealAnimator?.apply { removeAllListeners(); cancel() }
            val end = if (expanded) 1f else 0f
            if (Build.VERSION.SDK_INT >= 26 && !ValueAnimator.areAnimatorsEnabled()) {
                if (expanded) badge.reveal = end else {
                    collapse()
                    layout()
                }
                return
            }
            revealAnimator = ValueAnimator.ofFloat(badge.reveal, end).apply {
                duration = if (expanded) 300L else 200L
                interpolator = DecelerateInterpolator()
                addUpdateListener { badge.reveal = it.animatedValue as Float }
                addListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        revealAnimator = null
                        if (!expanded && added) {
                            collapse()
                            layout()
                        }
                    }
                })
            }
            revealAnimator?.start()
        }

        private fun stopSlide() {
            slide?.cancel()
            slide = null
        }

        private fun settle(from: Int) {
            val target = params.x
            val motion = added && !hidden &&
                (Build.VERSION.SDK_INT < 26 || ValueAnimator.areAnimatorsEnabled())
            val ms = dockDuration(kotlin.math.abs(target - from), maxX, motion)
            if (ms == 0L) return
            params.x = from
            slide = ValueAnimator.ofInt(from, target).apply {
                duration = ms
                interpolator = DecelerateInterpolator(1f)
                addUpdateListener {
                    val next = it.animatedValue as Int
                    if (added && !dragging && params.x != next) {
                        params.x = next
                        layout()
                    }
                }
                start()
            }
        }

        init {
            if (metric != Gauge.EQ && metric != Gauge.GLOBAL_FPS) {
                badge.setOnClickListener { toggleHistory() }
            }
            badge.holdDock = { held ->
                slide?.let { if (held) it.pause() else if (it.isPaused) it.resume() }
            }
            badge.move = { dx, dy, done ->
                if (!dragging) collapse()
                stopSlide()
                params.x = (params.x + dx.roundToInt()).coerceIn(0, maxX)
                params.y = (params.y + dy.roundToInt()).coerceIn(0, maxY)
                dragging = true
                if (done) {
                    // Commit the final anchor once. Only the window moves between frames.
                    val released = params.x
                    MonitorSession.move(this@MonitorService, metric, released.toFloat() / maxX, params.y.toFloat() / maxY)
                    dragging = false
                    MonitorSession.shown.value[metric]?.let {
                        update(it, force = true)
                        settle(released)
                    }
                }
                layout()
            }
            badge.cancelMove = {
                dragging = false
                update(badge.badge, force = true)
                layout()
            }
            if (Build.VERSION.SDK_INT >= 30) badge.setOnApplyWindowInsetsListener { _, insets ->
                val next = !insets.isVisible(WindowInsets.Type.statusBars())
                if (full != next) {
                    full = next
                    badge.post { if (added) layout() }
                }
                insets
            }
        }
        fun update(config: Badge, force: Boolean = false) {
            val same = config == badge.badge
            if (!dragging && (!same || force)) collapse()
            val wasX = params.x
            val movedSide = config.x != badge.badge.x
            if (config.core != badge.badge.core) sampled = false
            val history = if (sampled) MonitorSession.history.value[metric].orEmpty() else emptyList()
            badge.render(config, MonitorSession.accent.value, history)
            if ((same && added && !force) || dragging) return
            stopSlide()
            params.width = badge.badgeWidth
            params.height = badge.badgeHeight
            params.x = (config.x * maxX).roundToInt()
            params.y = (config.y * maxY).roundToInt()
            if (added && movedSide && !force) settle(wasX)
        }
        fun draw(points: List<Reading>) {
            sampled = true
            badge.render(badge.badge, MonitorSession.accent.value, points)
        }
        fun remove() {
            collapse()
            stopSlide()
            if (added) runCatching { manager.removeViewImmediate(badge) }
            added = false
        }
    }

    private val ceiling by lazy {
        if (Build.VERSION.SDK_INT >= 31) getSystemService(InputManager::class.java)
            ?.maximumObscuringOpacityForTouch ?: .8f else 1f
    }

    private fun layout() {
        for (overlay in windows.values) with(overlay.params) {
            overlay.box.set(x, y, x + width, y + height)
        }
        for (overlay in windows.values) with(overlay) {
            val config = badge.badge
            params.flags = LayoutParams.FLAG_NOT_FOCUSABLE or
                (if (config.pass || hidden) LayoutParams.FLAG_NOT_TOUCHABLE else 0)
            params.alpha = when {
                hidden -> 0f
                config.pass -> safeOpacity(config.opacity, windows.values.count {
                    !it.hidden && Rect.intersects(it.box, box)
                }, ceiling)
                else -> config.opacity / 100f
            }
            try {
                if (!added) {
                    manager.addView(badge, params)
                    added = true
                    applied.copyFrom(params)
                } else if (applied.copyFrom(params) != 0) {
                    manager.updateViewLayout(badge, params)
                }
            } catch (_: RuntimeException) {
                MonitorSession.failed()
                return
            }
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        windows.values.forEach { it.update(it.badge.badge, force = true) }
        layout()
    }

    override fun onDestroy() {
        scope.cancel()
        wakeGate.sleep()
        KeyboardCounters.enable(false, false)
        windows.values.forEach { it.remove() }
        windows.clear()
        if (started) unregisterReceiver(receiver)
        super.onDestroy()
    }

    private companion object {
        const val CHANNEL = "wm_indicators"
        const val STOP = "wm.indicators.STOP"
    }
}
