package com.wasimaster.wmkeyboard.core.media.eq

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
    private var observing = false
    private var player: MediaController? = null
    private var lastPlayingToken: MediaSession.Token? = null
    private var extra: Pair<Int, String>? = null
    private var running = false
    private val sessionListener = MediaSessionManager.OnActiveSessionsChangedListener { refresh() }
    private val callback = object : MediaController.Callback() {
        override fun onPlaybackStateChanged(state: PlaybackState?) = refresh()
        override fun onExtrasChanged(extras: Bundle?) = refresh()
        override fun onSessionDestroyed() = refresh()
    }
    private val audioChanges = object : AudioManager.AudioPlaybackCallback() {
        override fun onPlaybackConfigChanged(configs: MutableList<android.media.AudioPlaybackConfiguration>?) = refresh()
    }

    fun start() {
        running = true
        runCatching { audio?.registerAudioPlaybackCallback(audioChanges, main) }
        refresh()
    }

    fun refresh() {
        if (!running) return
        if (!observing) observing = runCatching {
            manager?.addOnActiveSessionsChangedListener(sessionListener, listener, main)
        }.isSuccess
        val localPlayers = runCatching {
            manager?.getActiveSessions(listener).orEmpty().mapNotNull { controller ->
                val info = controller.playbackInfo ?: return@mapNotNull null
                if (info.playbackType != MediaController.PlaybackInfo.PLAYBACK_TYPE_LOCAL) return@mapNotNull null
                val state = controller.playbackState?.state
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
        MediaEqState.playing.value = mediaEqIsPlaying(localPlayers.map { it.second }) {
            runCatching { audio?.isMusicActive == true }.getOrDefault(false)
        }
        // Watch the paused player too so its next Play is observed even with
        // an unchanged active-session list. Only live playback can hint an ID.
        val watched = current ?: localPlayers.singleOrNull()?.first
        if (watched?.sessionToken != player?.sessionToken) {
            runCatching { player?.unregisterCallback(callback) }
            player = watched
            runCatching { watched?.registerCallback(callback, main) }
        }
        val next = runCatching {
            val attrs = current?.playbackInfo?.audioAttributes
            val id = current?.extras?.getInt(AudioEffect.EXTRA_AUDIO_SESSION, -1) ?: -1
            if (id > 0 && attrs?.usage == AudioAttributes.USAGE_MEDIA &&
                attrs.contentType == AudioAttributes.CONTENT_TYPE_MUSIC
            ) id to current.packageName else null
        }.getOrNull()
        if (next != extra) {
            extra?.let { sessions.removeHint(it.first, it.second) }
            extra = next
            next?.let { sessions.hint(it.first, it.second) }
        }
    }

    fun stop() {
        running = false
        runCatching { audio?.unregisterAudioPlaybackCallback(audioChanges) }
        if (observing) runCatching { manager?.removeOnActiveSessionsChangedListener(sessionListener) }
        runCatching { player?.unregisterCallback(callback) }
        player = null
        lastPlayingToken = null
        extra?.let { sessions.removeHint(it.first, it.second) }
        extra = null
        MediaEqState.playing.value = false
    }
}

// A single known local music controller's explicit pause/stop is a stronger
// signal than the global audio flag, which cannot identify the source. Keep
// that fallback when controller evidence is missing or other players compete.
internal enum class MediaEqPlaybackSignal { PLAYING, IDLE, UNKNOWN }

internal fun mediaEqIsPlaying(local: List<MediaEqPlaybackSignal>, fallback: () -> Boolean): Boolean = when {
    MediaEqPlaybackSignal.PLAYING in local -> true
    local.singleOrNull() == MediaEqPlaybackSignal.IDLE -> false
    else -> fallback()
}

internal fun MediaEqStatus.panelLabel(playing: Boolean): Int = when (this) {
    MediaEqStatus.WAITING -> if (playing) R.string.wm_eq_playback else R.string.wm_eq_standby
    MediaEqStatus.ATTACHED -> if (playing) R.string.wm_eq_connected else R.string.wm_eq_connected_idle
    else -> label()
}
