package com.wasimaster.wmkeyboard.core.media.eq

import android.content.ComponentName
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.audiofx.AudioEffect
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.annotation.RequiresApi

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
        val current = runCatching {
            manager?.getActiveSessions(listener)?.firstOrNull {
                it.playbackState?.state == PlaybackState.STATE_PLAYING &&
                    it.playbackInfo?.playbackType == MediaController.PlaybackInfo.PLAYBACK_TYPE_LOCAL
            }
        }.getOrNull()
        MediaEqState.playing.value = current != null || runCatching { audio?.isMusicActive == true }.getOrDefault(false)
        if (current?.sessionToken != player?.sessionToken) {
            runCatching { player?.unregisterCallback(callback) }
            player = current
            runCatching { current?.registerCallback(callback, main) }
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
        extra?.let { sessions.removeHint(it.first, it.second) }
        extra = null
        MediaEqState.playing.value = false
    }
}
