package com.wasimaster.wmkeyboard.core.media.eq

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.audiofx.AudioEffect
import android.os.Build
import androidx.core.content.ContextCompat

// The broadcast and AudioAttributes use different numeric constants.
internal fun acceptsEqAnnouncement(content: Int): Boolean =
    content == AudioEffect.CONTENT_TYPE_MUSIC || content == AudioEffect.CONTENT_TYPE_MOVIE

/** An announcement never starts the service or turns the EQ on. */
class MediaEqReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (Build.VERSION.SDK_INT < 28) return
        val (id, player, music) = runCatching {
            Triple(
                intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1),
                intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME),
                // OPEN defaults to music only for an omitted extra, never for a malformed value.
                !intent.hasExtra(AudioEffect.EXTRA_CONTENT_TYPE) ||
                    acceptsEqAnnouncement(intent.getIntExtra(AudioEffect.EXTRA_CONTENT_TYPE, -1)),
            )
        }.getOrNull() ?: return
        if (player.isNullOrBlank() || player == context.packageName) return
        if (Build.VERSION.SDK_INT >= 34 && sentFromPackage?.let { it != player } == true) return
        when (intent.action) {
            AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION -> sessions.open(id, player, music)
            AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION -> sessions.close(id, player)
        }
    }

    companion object {
        internal val sessions = MediaEqSessions()
        private var registered = false

        // Receive implicit broadcasts while WM is alive, even before the user
        // opens the panel. A manifest delivery for the same ID is idempotent.
        fun listen(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < 28) return false
            if (registered) return true
            val filter = IntentFilter().apply {
                addAction(AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION)
                addAction(AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION)
            }
            registered = runCatching {
                ContextCompat.registerReceiver(
                    context.applicationContext, MediaEqReceiver(), filter,
                    android.Manifest.permission.MODIFY_AUDIO_SETTINGS, null, ContextCompat.RECEIVER_EXPORTED,
                )
            }.isSuccess
            return registered
        }
    }
}
