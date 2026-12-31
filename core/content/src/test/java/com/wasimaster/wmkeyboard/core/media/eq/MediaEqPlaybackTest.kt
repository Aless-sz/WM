package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaEqPlaybackTest {
    @Test fun pauseRetainsOnlyTheSameExplicitSession() {
        val known = "token" to (73 to "spotify")
        assertEquals(known, retainPausedEqSession(known, known))
        assertNull(retainPausedEqSession(known, "other" to known.second))
        assertNull(retainPausedEqSession(known, "token" to (74 to "spotify")))
        assertNull(retainPausedEqSession(known, null))
        assertNull(retainPausedEqSession(null, known))
    }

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

    @Test fun compatiblePlayingControllerCanFollowAnIncompatiblePlayer() {
        val players = listOf(
            "paused" to MediaEqPlaybackSignal.IDLE,
            "video" to MediaEqPlaybackSignal.PLAYING,
            "spotify" to MediaEqPlaybackSignal.PLAYING,
            "other" to MediaEqPlaybackSignal.PLAYING,
        )
        val queried = mutableListOf<String>()
        val selected = preferredPlayingEqHint(players, null) { player ->
            queried.add(player)
            if (player == "video") null else 73 to player
        }
        assertEquals("spotify" to (73 to "spotify"), selected)
        assertEquals(listOf("video", "spotify"), queried)
    }

    @Test fun pausedOrMissingSessionNeverProvidesAnEffectId() {
        val players = listOf(
            "spotify" to MediaEqPlaybackSignal.IDLE,
            "unknown" to MediaEqPlaybackSignal.UNKNOWN,
            "video" to MediaEqPlaybackSignal.PLAYING,
        )
        assertNull(preferredPlayingEqHint(players, null) { if (it == "video") null else 42 to it })
    }

    private data class FakeController(val token: String, val wrapper: Int)

    @Test fun twoPausedControllersStayObservedAcrossUnchangedSessionMembership() {
        val activeCallbacks = mutableSetOf<FakeController>()
        val watches = MediaEqControllerWatches(
            tokenOf = FakeController::token,
            attach = { activeCallbacks.add(it) },
            detach = { activeCallbacks.remove(it); Unit },
        )
        val spotify = FakeController("spotify", 1)
        val other = FakeController("other", 1)
        watches.update(listOf(spotify, other))
        assertEquals(setOf(spotify, other), activeCallbacks)
        watches.update(listOf(spotify.copy(wrapper = 2), other.copy(wrapper = 2)))
        assertEquals(setOf(spotify, other), activeCallbacks)
        watches.update(listOf(spotify.copy(wrapper = 2)))
        assertEquals(setOf(spotify), activeCallbacks)
        watches.update(emptyList())
        assertTrue(activeCallbacks.isEmpty())
    }

    @Test fun failedRegistrationCanRetryWithSameToken() {
        val controller = FakeController("spotify", 1)
        var attempts = 0
        val activeCallbacks = mutableSetOf<FakeController>()
        val watches = MediaEqControllerWatches(
            tokenOf = FakeController::token,
            attach = { ++attempts > 1 && activeCallbacks.add(it) },
            detach = { activeCallbacks.remove(it); Unit },
        )
        watches.update(listOf(controller))
        assertTrue(activeCallbacks.isEmpty())
        watches.update(listOf(controller.copy(wrapper = 2)))
        assertEquals(setOf(controller.copy(wrapper = 2)), activeCallbacks)
    }
}
