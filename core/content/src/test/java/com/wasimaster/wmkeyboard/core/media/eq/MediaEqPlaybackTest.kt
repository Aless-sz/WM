package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaEqPlaybackTest {
    @Test fun explicitPauseOrStopWinsOverStaleGlobalFlagForSoleMusicController() {
        assertFalse(mediaEqIsPlaying(listOf(MediaEqPlaybackSignal.IDLE)) { true })
    }

    @Test fun anotherLocalPlayerThatIsPlayingWinsOverPause() {
        assertTrue(mediaEqIsPlaying(listOf(MediaEqPlaybackSignal.IDLE, MediaEqPlaybackSignal.PLAYING)) { false })
    }

    @Test fun absentOrAmbiguousControllerEvidenceKeepsGlobalFallback() {
        assertTrue(mediaEqIsPlaying(emptyList()) { true })
        assertTrue(mediaEqIsPlaying(listOf(MediaEqPlaybackSignal.UNKNOWN)) { true })
        assertTrue(mediaEqIsPlaying(listOf(MediaEqPlaybackSignal.IDLE, MediaEqPlaybackSignal.UNKNOWN)) { true })
        assertFalse(mediaEqIsPlaying(emptyList()) { false })
    }
}
