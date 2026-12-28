package com.wasimaster.wmkeyboard.core.media.eq

import android.app.Activity
import android.media.audiofx.AudioEffect
import android.os.Build
import android.os.Bundle
import com.wasimaster.wmkeyboard.app.MainActivityContract

/**
 * A player can hand its current session to the equalizer it opens, even
 * after a missed OPEN. Never turn the EQ on on behalf of a third party.
 */
class MediaEqPanelActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent.action == AudioEffect.ACTION_DISPLAY_AUDIO_EFFECT_CONTROL_PANEL) {
            runCatching {
                val player = callingPackage ?: if (Build.VERSION.SDK_INT >= 35) launchedFromPackage else null
                val requested = intent.getStringExtra(AudioEffect.EXTRA_PACKAGE_NAME)
                val id = intent.getIntExtra(AudioEffect.EXTRA_AUDIO_SESSION, -1)
                val type = intent.getIntExtra(AudioEffect.EXTRA_CONTENT_TYPE, -1)
                if (player != null && player != packageName && (requested == null || requested == player) &&
                    type == AudioEffect.CONTENT_TYPE_MUSIC && id > 0
                ) {
                    MediaEqReceiver.sessions.open(id, player, true)
                }
            }
            startActivity(MainActivityContract.intent(this, "tool/MEDIA_EQ"))
        }
        finish()
    }
}
