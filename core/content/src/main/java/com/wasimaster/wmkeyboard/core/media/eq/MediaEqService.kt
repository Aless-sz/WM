package com.wasimaster.wmkeyboard.core.media.eq

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import android.os.Build
import android.os.IBinder
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import com.wasimaster.wmkeyboard.content.R
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch

enum class MediaEqStatus { OFF, STARTING, WAITING, FILTER_WAITING, ATTACHED, GLOBAL_REQUESTED, GLOBAL_FIXED, GLOBAL_FAILED, EFFECT_UNAVAILABLE, START_FAILED }

object MediaEqState {
    private val _status = MutableStateFlow(MediaEqStatus.OFF)
    val status = _status.asStateFlow()
    private val _bands = MutableStateFlow(MediaEqProfile.flat)
    val bands = _bands.asStateFlow()
    private val _attachedCount = MutableStateFlow(0)
    val attachedCount = _attachedCount.asStateFlow()
    internal fun connected(count: Int) { _attachedCount.value = count }
    internal val playing = MutableStateFlow(false)
    internal val favorite = MutableStateFlow<List<MediaEqBand>?>(null)
    internal var retry: (() -> Unit)? = null
    internal var refresh: (() -> Unit)? = null
    private var loaded = false

    val running: Boolean
        get() = status.value != MediaEqStatus.OFF && status.value != MediaEqStatus.START_FAILED

    fun load(context: Context) {
        MediaEqOptions.load(context)
        if (loaded) return
        loaded = true
        favorite.value = prefs(context).getString("favorite", null)?.let(MediaEqProfile::decode)
        _bands.value = MediaEqProfile.decode(prefs(context).getString("bands", null))
        MediaEqOptions.include(context, _bands.value)
    }

    fun savePreset(context: Context) {
        val current = bands.value
        NamedEqPresets.open(context).saveQuick(context.getString(R.string.wm_eq_mine), current)
        favorite.value = current
    }

    // Keep the original until an actual edit. Repeated changes never accumulate rounding errors.
    private var resizeBase: List<MediaEqBand>? = null

    internal fun adapted(current: List<MediaEqBand>, count: Int) =
        adaptBands(if (current == _bands.value) resizeBase ?: current else current, count)

    internal fun resize(context: Context, count: Int) {
        require(count in MediaEqLimits.bandChoices)
        if (count == _bands.value.size) return
        val source = resizeBase ?: _bands.value
        update(context, adaptBands(source, count))
        resizeBase = source
    }

    fun update(context: Context, bands: List<MediaEqBand>) {
        resizeBase = null
        loaded = true
        MediaEqOptions.include(context, bands)
        _bands.value = MediaEqProfile.normalize(bands)
        persist(context)
    }

    // Graph gestures publish live values to the service and both panels.
    // Keep disk writes off the touch path and never overwrite a newer edit.
    internal fun previewMove(expected: List<MediaEqBand>, moved: List<MediaEqBand>): Boolean =
        _bands.compareAndSet(expected, moved).also { if (it) resizeBase = null }

    internal fun persist(context: Context) {
        prefs(context).edit().putString("bands", MediaEqProfile.encode(_bands.value)).apply()
    }

    fun start(context: Context) {
        if (Build.VERSION.SDK_INT < 28 || _status.value !in listOf(MediaEqStatus.OFF, MediaEqStatus.START_FAILED)) return
        _status.value = MediaEqStatus.STARTING
        try {
            ContextCompat.startForegroundService(context, Intent(context, MediaEqService::class.java))
        } catch (_: RuntimeException) {
            _status.value = MediaEqStatus.START_FAILED
        }
    }

    fun stop(context: Context) {
        context.stopService(Intent(context, MediaEqService::class.java))
        _status.value = MediaEqStatus.OFF
    }

    internal fun report(status: MediaEqStatus) { _status.value = status }

    private fun prefs(context: Context) = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)
}

/** Playback EQ with selectable player and output mix routes. No audio capture. */
@RequiresApi(28)
class MediaEqService : Service() {
    private val scope = CoroutineScope(Dispatchers.Main.immediate + SupervisorJob())
    private var registered = false
    private var sessions: Map<Int, Long>? = null
    private val targets = EqSessionTargets(MediaEqReceiver.sessions) {
        sessions = it
        if (MediaEqOptions.route.value != EqRoute.GLOBAL) sync()
    }
    private var routeGeneration = 0L
    private val probe = EqSessionProbe(this) { sync() }
    private val playback by lazy { MediaEqPlayback(this, targets, probe::signal) {
        probe.signal()
        routeGeneration++
        sync()
    } }
    private val pump = EqPump(MediaEqEngine(create = ::NativeEqEffect)) { result ->
        scope.launch {
            if (registered && MediaEqState.running) {
                MediaEqState.connected(result.attachedCount)
                val filtered = MediaEqOptions.route.value == EqRoute.SESSION && MediaEqOptions.apps.value.enabled
                MediaEqState.report(
                    if (filtered && result.status == MediaEqStatus.WAITING) MediaEqStatus.FILTER_WAITING
                    else result.status
                )
            }
        }
    }

    private fun sync() {
        val route = MediaEqOptions.route.value
        // Global can start before any player query completes, even with no session ID.
        val current = when (route) {
            EqRoute.GLOBAL -> emptyMap()
            EqRoute.SESSION -> {
                val filter = MediaEqOptions.apps.value
                val ledger = MediaEqReceiver.sessions
                probe.supplement(filter.select(sessions.orEmpty(), ledger), ledger, filter)
            }
            EqRoute.AUTO -> sessions ?: return
        }
        if (registered && MediaEqState.running) {
            pump.submit(EqRequest(current, MediaEqState.bands.value, MediaEqOptions.preamp.value, routeGeneration, route))
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP || intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (registered) return START_NOT_STICKY
        try {
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(NotificationChannel(CHANNEL, getString(R.string.wm_eq_title), NotificationManager.IMPORTANCE_LOW))
            val stop = PendingIntent.getService(this, 0, Intent(this, MediaEqService::class.java).setAction(STOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val notification = Notification.Builder(this, CHANNEL)
                .setOnlyAlertOnce(true)
                .setSmallIcon(android.R.drawable.ic_media_play)
                .setContentTitle(getString(R.string.wm_eq_title))
                .setContentText(getString(R.string.wm_eq_notification))
                .setOngoing(true)
                .addAction(Notification.Action.Builder(null, getString(R.string.wm_eq_stop), stop).build())
            startForeground(8301, notification.build())
            MediaEqState.load(this)
            check(MediaEqReceiver.listen(this))
            registered = true
            EqTrace.event(EqTrace.Event.START)
            MediaEqState.report(MediaEqStatus.WAITING)
            scope.launch {
                combine(MediaEqState.status, MediaEqState.playing) { status, playing -> status.panelLabel(playing) }
                    .distinctUntilChanged()
                    .collect { label ->
                        if (registered && MediaEqState.running) runCatching {
                            nm.notify(8301, notification.setContentText(getString(label)).build())
                        }
                    }
            }
            MediaEqReceiver.sessions.start(targets)
            MediaEqState.refresh = playback::refresh
            MediaEqState.retry = {
                routeGeneration++
                probe.signal()
                playback.refresh()
                sync()
            }
            playback.start()
            probe.start(scope)
            scope.launch {
                // A slow or unavailable media service must not prevent audio setup.
                delay(500)
                targets.ready()
            }
            scope.launch {
                combine(
                    MediaEqState.bands, MediaEqOptions.preamp, MediaEqOptions.route, MediaEqOptions.apps,
                ) { _, _, _, _ -> Unit }
                    .collect { sync() }
            }
        } catch (_: RuntimeException) {
            MediaEqState.report(MediaEqStatus.START_FAILED)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        registered = false
        scope.cancel()
        targets.stop()
        MediaEqState.refresh = null
        MediaEqState.retry = null
        probe.stop()
        playback.stop()
        pump.stop()
        MediaEqState.connected(0)
        EqTrace.event(EqTrace.Event.STOP)
        if (MediaEqState.status.value != MediaEqStatus.START_FAILED) MediaEqState.report(MediaEqStatus.OFF)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private companion object {
        const val CHANNEL = "wm_media_eq"
        const val STOP = "com.wasimaster.wmkeyboard.media.eq.STOP"
    }
}
