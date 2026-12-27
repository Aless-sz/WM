package com.wasimaster.wmkeyboard.core.media.eq

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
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
    private var loaded = false

    fun load(context: Context) {
        if (loaded) return
        loaded = true
        _bands.value = MediaEqProfile.decode(prefs(context).getString("bands", null))
    }

    fun update(context: Context, bands: List<MediaEqBand>) {
        loaded = true
        val normalized = MediaEqProfile.normalize(bands)
        _bands.value = normalized
        prefs(context).edit().putString("bands", MediaEqProfile.encode(normalized)).apply()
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
    private data class Attachment(val player: String, val effect: DynamicsProcessing)
    private val effects = linkedMapOf<Int, Attachment>()
    private val scope = CoroutineScope(Dispatchers.Main.immediate + SupervisorJob())
    private var registered = false
    private var bandCount = 0

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val (id, player) = runCatching {
                intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1) to intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME)
            }.getOrNull() ?: return
            if (id <= 0 || player.isNullOrBlank() || player.length > 255 || player == packageName) return
            if (Build.VERSION.SDK_INT >= 34 && sentFromPackage?.let { it != player } == true) return
            when (intent.action) {
                AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION -> {
                    val music = runCatching { intent.getIntExtra(AudioEffect.EXTRA_CONTENT_TYPE, -1) }
                        .getOrNull() == AudioEffect.CONTENT_TYPE_MUSIC
                    if (!music || effects.size >= 4 || effects.containsKey(id)) return
                    attach(id, player)
                }
                AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION -> {
                    if (effects[id]?.player != player) return
                    effects.remove(id)?.effect?.release()
                    if (effects.isEmpty()) MediaEqState.report(MediaEqStatus.WAITING)
                }
            }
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
            startForeground(8301, Notification.Builder(this, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_media_play)
                .setContentTitle(getString(R.string.wm_eq_title))
                .setContentText(getString(R.string.wm_eq_notification))
                .setOngoing(true)
                .addAction(Notification.Action.Builder(null, getString(R.string.wm_eq_stop), stop).build())
                .build())
            MediaEqState.load(this)
            val filter = IntentFilter().apply {
                addAction(AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION)
                addAction(AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION)
            }
            ContextCompat.registerReceiver(this, receiver, filter, android.Manifest.permission.MODIFY_AUDIO_SETTINGS,
                null, ContextCompat.RECEIVER_EXPORTED)
            registered = true
            bandCount = MediaEqState.bands.value.size
            MediaEqState.report(MediaEqStatus.WAITING)
            scope.launch {
                MediaEqState.bands.collect { bands ->
                    val sessions = effects.map { (id, item) -> id to item.player }
                    if (bandCount != bands.size) {
                        bandCount = bands.size
                        sessions.forEach { (id, player) -> attach(id, player) }
                    } else {
                        sessions.forEach { (id, _) ->
                            if (runCatching { applyBands(checkNotNull(effects[id]).effect, bands) }.isFailure)
                                effects.remove(id)?.effect?.release()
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

    private fun attach(id: Int, player: String) {
        effects.remove(id)?.effect?.release()
        val bands = MediaEqState.bands.value
        val effect = runCatching {
            val config = DynamicsProcessing.Config.Builder(
                DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION, 2,
                true, bands.size, false, 0, false, 0, false,
            ).build()
            DynamicsProcessing(0, id, config)
        }.getOrNull()
        if (effect != null) {
            val ready = runCatching {
                check(effect.hasControl())
                applyBands(effect, bands)
                check(effect.setEnabled(true) == AudioEffect.SUCCESS)
            }.isSuccess
            if (ready) effects[id] = Attachment(player, effect) else effect.release()
        }
        MediaEqState.report(if (effects.isEmpty()) MediaEqStatus.EFFECT_UNAVAILABLE else MediaEqStatus.ATTACHED)
    }

    private fun applyBands(effect: DynamicsProcessing, bands: List<MediaEqBand>) {
        effect.setInputGainAllChannelsTo(MediaEqProfile.headroom(bands))
        bands.forEachIndexed { i, band ->
            effect.setPreEqBandAllChannelsTo(i, DynamicsProcessing.EqBand(true, band.hz.toFloat(), band.db.toFloat()))
        }
    }

    override fun onDestroy() {
        if (registered) unregisterReceiver(receiver)
        scope.cancel()
        effects.values.forEach { it.effect.release() }
        effects.clear()
        if (MediaEqState.status.value != MediaEqStatus.START_FAILED) MediaEqState.report(MediaEqStatus.OFF)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private companion object {
        const val CHANNEL = "wm_media_eq"
        const val STOP = "com.wasimaster.wmkeyboard.media.eq.STOP"
    }
}
