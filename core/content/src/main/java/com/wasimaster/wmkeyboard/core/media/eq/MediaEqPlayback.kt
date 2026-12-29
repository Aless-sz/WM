package com.wasimaster.wmkeyboard.core.media.eq

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import android.content.ComponentName
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.audiofx.AudioEffect
import android.media.session.MediaController
import android.media.session.MediaSession
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.annotation.RequiresApi
import com.wasimaster.wmkeyboard.content.R

/**
 * A playback token or track title is not an effect ID. Some players publish
 * the actual ID with their session. Consult it only via the existing media
 * grant. Release these temporary sources when playback stops or changes.
 */
@RequiresApi(28)
internal class MediaEqPlayback(private val context: Context, private val sessions: MediaEqSessions) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private val manager = context.getSystemService(MediaSessionManager::class.java)
    private val listener = ComponentName(context, "com.wasimaster.wmkeyboard.core.media.MediaNotificationListener")
    private val main = Handler(Looper.getMainLooper())
    // Callbacks signal a query, never block the UI on MediaSession Binder calls.
    // A single lane also orders registration before teardown on a quick toggle.
    private val queries = CoroutineScope(Dispatchers.IO.limitedParallelism(1))
    private val gate = EqRefreshGate()
    private var observing = false
    private var lastPlayingToken: MediaSession.Token? = null
    private var extra: Pair<Int, String>? = null
    private var running = false
    private val sessionListener = MediaSessionManager.OnActiveSessionsChangedListener { refresh() }
    private val callback = object : MediaController.Callback() {
        override fun onPlaybackStateChanged(state: PlaybackState?) = refresh()
        override fun onExtrasChanged(extras: Bundle?) = refresh()
        override fun onSessionDestroyed() = refresh()
    }
    private val watchedControllers = MediaEqControllerWatches(
        tokenOf = { controller: MediaController -> controller.sessionToken },
        attach = { controller -> runCatching { controller.registerCallback(callback, main) }.isSuccess },
        detach = { controller -> runCatching { controller.unregisterCallback(callback) }; Unit },
    )
    private val audioChanges = object : AudioManager.AudioPlaybackCallback() {
        override fun onPlaybackConfigChanged(configs: MutableList<android.media.AudioPlaybackConfiguration>?) = refresh()
    }

    fun start() {
        running = true
        queries.launch { runCatching { audio?.registerAudioPlaybackCallback(audioChanges, main) } }
        refresh()
    }

    private val query = Runnable { queryPlayers() }

    private fun queryPlayers() {
        gate.begin()
        if (running) queries.launch {
            val reading = runCatching { read() }.getOrNull()
            main.post {
                if (running) {
                    if (reading != null) publish(reading.first, reading.second)
                    if (gate.finish()) main.postDelayed(query, 60)
                }
            }
        }
    }

    fun refresh() {
        if (running && gate.signal()) main.postDelayed(query, 60)
    }

    private fun read(): Pair<Boolean, Pair<Int, String>?> {
        if (!observing) observing = runCatching {
            manager?.addOnActiveSessionsChangedListener(sessionListener, listener, main)
        }.isSuccess
        val localPlayers = runCatching {
            manager?.getActiveSessions(listener).orEmpty().mapNotNull { controller ->
                val info = runCatching { controller.playbackInfo }.getOrNull() ?: return@mapNotNull null
                if (info.playbackType != MediaController.PlaybackInfo.PLAYBACK_TYPE_LOCAL) return@mapNotNull null
                val state = runCatching { controller.playbackState?.state }.getOrNull()
                val signal = when {
                    state == PlaybackState.STATE_PLAYING -> MediaEqPlaybackSignal.PLAYING
                    (state == PlaybackState.STATE_PAUSED || state == PlaybackState.STATE_STOPPED) &&
                        info.audioAttributes.usage == AudioAttributes.USAGE_MEDIA &&
                        (info.audioAttributes.contentType == AudioAttributes.CONTENT_TYPE_MUSIC ||
                            controller.sessionToken == lastPlayingToken) -> MediaEqPlaybackSignal.IDLE
                    else -> MediaEqPlaybackSignal.UNKNOWN
                }
                controller to signal
            }
        }.getOrDefault(emptyList())
        val current = localPlayers.firstOrNull { it.second == MediaEqPlaybackSignal.PLAYING }?.first
        if (current != null) lastPlayingToken = current.sessionToken
        val playing = mediaEqIsPlaying(localPlayers.map { it.second }) {
            runCatching { audio?.isMusicActive == true }.getOrDefault(false)
        }
        // More than one paused controller can stay on the active-session list.
        // Observe each local token so any of them can resume without a list change.
        watchedControllers.update(localPlayers.map { it.first })
        val next = firstPlayingEqSession(localPlayers) { controller ->
            // A video, an incompatible player or a stale controller ahead of the
            // music player must not hide a valid, explicitly supplied session.
            runCatching {
                val attrs = controller.playbackInfo?.audioAttributes
                val id = controller.extras?.getInt(AudioEffect.EXTRA_AUDIO_SESSION, -1) ?: -1
                if (id > 0 && attrs?.usage == AudioAttributes.USAGE_MEDIA &&
                    attrs.contentType == AudioAttributes.CONTENT_TYPE_MUSIC
                ) id to controller.packageName else null
            }.getOrNull()
        }
        return playing to next
    }

    private fun publish(playing: Boolean, next: Pair<Int, String>?) {
        if (MediaEqState.playing.value != playing) {
            EqTrace.event(if (playing) EqTrace.Event.PLAY else EqTrace.Event.IDLE)
            MediaEqState.playing.value = playing
        }
        if (next != extra) {
            extra?.let { sessions.removeHint(it.first, it.second) }
            extra = next
            next?.let { sessions.hint(it.first, it.second) }
        }
    }

    fun stop() {
        running = false
        main.removeCallbacks(query)
        queries.launch {
            runCatching { audio?.unregisterAudioPlaybackCallback(audioChanges) }
            if (observing) runCatching { manager?.removeOnActiveSessionsChangedListener(sessionListener) }
            observing = false
            watchedControllers.update(emptyList())
            lastPlayingToken = null
        }
        extra?.let { sessions.removeHint(it.first, it.second) }
        extra = null
        MediaEqState.playing.value = false
    }
}

// Keep the original conservative global fallback if controller evidence is
// missing or multiple players compete. Callback coverage does not confer
// authority on a token or alter which players can supply an effect ID.
internal enum class MediaEqPlaybackSignal { PLAYING, IDLE, UNKNOWN }

internal fun mediaEqIsPlaying(local: List<MediaEqPlaybackSignal>, fallback: () -> Boolean): Boolean = when {
    MediaEqPlaybackSignal.PLAYING in local -> true
    local.singleOrNull() == MediaEqPlaybackSignal.IDLE -> false
    else -> fallback()
}

internal fun <T> firstPlayingEqSession(
    local: List<Pair<T, MediaEqPlaybackSignal>>,
    readMusicSession: (T) -> Pair<Int, String>?,
): Pair<Int, String>? = local.firstNotNullOfOrNull { (controller, signal) ->
    if (signal == MediaEqPlaybackSignal.PLAYING) readMusicSession(controller) else null
}

// MediaSessionManager can supply new MediaController wrappers for the same
// token. Retain the actually registered wrapper so unregister is symmetric.
internal class MediaEqControllerWatches<T, K>(
    private val tokenOf: (T) -> K,
    private val attach: (T) -> Boolean,
    private val detach: (T) -> Unit,
) {
    private val watched = mutableMapOf<K, T>()

    fun update(controllers: List<T>) {
        val current = controllers.associateBy(tokenOf)
        (watched.keys - current.keys).forEach { token -> watched.remove(token)?.let(detach) }
        current.forEach { (token, controller) ->
            if (token !in watched && attach(controller)) watched[token] = controller
        }
    }
}

internal fun MediaEqStatus.panelLabel(playing: Boolean): Int = when (this) {
    MediaEqStatus.WAITING -> if (playing) R.string.wm_eq_playback else R.string.wm_eq_standby
    MediaEqStatus.ATTACHED -> if (playing) R.string.wm_eq_connected else R.string.wm_eq_connected_idle
    else -> label()
}

// Main-confined. A burst before the read costs one query. Signals during the
// query guarantee exactly one follow-up, without starving continuous playback.
internal class EqRefreshGate {
    private var pending = false
    private var dirty = false
    fun signal(): Boolean {
        dirty = true
        if (pending) return false
        pending = true
        return true
    }
    fun begin() { dirty = false }
    fun finish(): Boolean {
        pending = dirty
        return pending
    }
}
