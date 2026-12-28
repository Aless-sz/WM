package com.wasimaster.wmkeyboard.core.media.eq

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.audiofx.AudioEffect
import android.media.audiofx.DynamicsProcessing
import android.os.Build
import android.os.IBinder
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import com.wasimaster.wmkeyboard.content.R
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch

enum class MediaEqStatus { OFF, STARTING, WAITING, ATTACHED, EFFECT_UNAVAILABLE, START_FAILED }

object MediaEqState {
    private val _status = MutableStateFlow(MediaEqStatus.OFF)
    val status = _status.asStateFlow()
    private val _bands = MutableStateFlow(MediaEqProfile.flat)
    val bands = _bands.asStateFlow()
    internal val playing = MutableStateFlow(false)
    internal val favorite = MutableStateFlow<List<MediaEqBand>?>(null)
    internal var refresh: (() -> Unit)? = null
    private var loaded = false

    val running: Boolean
        get() = status.value != MediaEqStatus.OFF && status.value != MediaEqStatus.START_FAILED

    fun load(context: Context) {
        if (loaded) return
        loaded = true
        favorite.value = prefs(context).getString("favorite", null)?.let(MediaEqProfile::decode)
        _bands.value = MediaEqProfile.decode(prefs(context).getString("bands", null))
    }

    fun savePreset(context: Context) {
        val current = bands.value
        NamedEqPresets.open(context).saveQuick(context.getString(R.string.wm_eq_mine), current)
        favorite.value = current
    }

    fun update(context: Context, bands: List<MediaEqBand>) {
        loaded = true
        _bands.value = MediaEqProfile.normalize(bands)
        persist(context)
    }

    // Graph gestures publish live values to the service and both panels.
    // Keep disk writes off the touch path and never overwrite a newer edit.
    internal fun previewMove(expected: List<MediaEqBand>, moved: List<MediaEqBand>): Boolean =
        _bands.compareAndSet(expected, moved)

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

/** No capture or global mix: only a player-announced, explicitly music-classified session. */
@RequiresApi(28)
class MediaEqService : Service() {
    private class Attached(val effect: DynamicsProcessing) {
        val writer = MediaEqWriter(
            setGain = { effect.setInputGainAllChannelsTo(it) },
            setBand = { index, band ->
                effect.setPreEqBandAllChannelsTo(index,
                    DynamicsProcessing.EqBand(true, band.hz.toFloat(), band.db.toFloat()))
            },
        )
    }

    private val effects = linkedMapOf<Int, Attached>()
    private val scope = CoroutineScope(Dispatchers.Main.immediate + SupervisorJob())
    private val playback by lazy { MediaEqPlayback(this, MediaEqReceiver.sessions) }
    private var registered = false
    private var bandCount = 0
    private val output = object : MediaEqSessions.Output {
        override fun open(id: Int) = attach(id)
        override fun close(id: Int) {
            detach(id)
            if (registered && effects.isEmpty()) MediaEqState.report(MediaEqStatus.WAITING)
        }
    }

    private fun detach(id: Int) {
        val effect = effects.remove(id)?.effect ?: return
        runCatching { effect.setEnabled(false) }
        runCatching { effect.release() }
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
            startForeground(8301, Notification.Builder(this, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_media_play)
                .setContentTitle(getString(R.string.wm_eq_title))
                .setContentText(getString(R.string.wm_eq_notification))
                .setOngoing(true)
                .addAction(Notification.Action.Builder(null, getString(R.string.wm_eq_stop), stop).build())
                .build())
            MediaEqState.load(this)
            check(MediaEqReceiver.listen(this))
            registered = true
            bandCount = MediaEqState.bands.value.size
            MediaEqState.report(MediaEqStatus.WAITING)
            MediaEqReceiver.sessions.start(output)
            MediaEqState.refresh = playback::refresh
            playback.start()
            scope.launch {
                MediaEqState.bands.collect { bands ->
                    if (effects.isEmpty()) {
                        bandCount = bands.size
                        return@collect
                    }
                    val sessions = effects.keys.toList()
                    if (bandCount != bands.size) {
                        bandCount = bands.size
                        sessions.forEach(::attach)
                    } else {
                        sessions.forEach { id ->
                            if (runCatching { checkNotNull(effects[id]).writer.applyBands(bands) }.isFailure)
                                detach(id)
                        }
                        if (sessions.isNotEmpty() && effects.isEmpty()) MediaEqState.report(MediaEqStatus.EFFECT_UNAVAILABLE)
                    }
                }
            }
        } catch (_: RuntimeException) {
            MediaEqState.report(MediaEqStatus.START_FAILED)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun attach(id: Int) {
        detach(id)
        val bands = MediaEqState.bands.value
        val effect = runCatching {
            val config = DynamicsProcessing.Config.Builder(
                DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION, 2,
                true, bands.size, false, 0, false, 0, false,
            ).build()
            DynamicsProcessing(0, id, config)
        }.getOrNull()
        if (effect != null) {
            val attached = Attached(effect)
            val ready = runCatching {
                check(effect.hasControl())
                attached.writer.applyBands(bands)
                check(effect.setEnabled(true) == AudioEffect.SUCCESS)
            }.isSuccess
            if (ready) effects[id] = attached else runCatching { effect.release() }
        }
        MediaEqState.report(if (effects.isEmpty()) MediaEqStatus.EFFECT_UNAVAILABLE else MediaEqStatus.ATTACHED)
    }

    override fun onDestroy() {
        registered = false
        scope.cancel()
        MediaEqReceiver.sessions.stop(output)
        MediaEqState.refresh = null
        playback.stop()
        effects.keys.toList().forEach(::detach)
        if (MediaEqState.status.value != MediaEqStatus.START_FAILED) MediaEqState.report(MediaEqStatus.OFF)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private companion object {
        const val CHANNEL = "wm_media_eq"
        const val STOP = "com.wasimaster.wmkeyboard.media.eq.STOP"
    }
}
