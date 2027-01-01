package com.wasimaster.wmkeyboard.core.media.eq

import android.media.AudioAttributes
import android.media.audiofx.AudioEffect
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class MediaEqSessionsTest {
    @Test fun directMediaSessionsIncludeVideoWithoutAcceptingCallsOrGames() {
        assertEquals(true, acceptsEqAnnouncement(AudioEffect.CONTENT_TYPE_MOVIE))
        assertEquals(true, acceptsEqAnnouncement(AudioEffect.CONTENT_TYPE_MUSIC))
        assertEquals(false, acceptsEqAnnouncement(AudioEffect.CONTENT_TYPE_VOICE))
        assertEquals(false, acceptsEqAnnouncement(AudioEffect.CONTENT_TYPE_GAME))
        assertEquals(false, acceptsEqAnnouncement(-1))
        assertEquals(true, acceptsEqAttributes(AudioAttributes.USAGE_MEDIA, AudioAttributes.CONTENT_TYPE_MOVIE))
        assertEquals(true, acceptsEqAttributes(AudioAttributes.USAGE_MEDIA, AudioAttributes.CONTENT_TYPE_MUSIC))
        assertEquals(false, acceptsEqAttributes(AudioAttributes.USAGE_VOICE_COMMUNICATION, AudioAttributes.CONTENT_TYPE_MUSIC))
        assertEquals(false, acceptsEqAttributes(AudioAttributes.USAGE_GAME, AudioAttributes.CONTENT_TYPE_MOVIE))
    }

    private val ledger = MediaEqSessions()
    private val events = mutableListOf<Int>()
    private fun output() = object : MediaEqSessions.Output {
        override fun open(id: Int) { events.add(id) }
        override fun close(id: Int) { events.add(-id) }
    }

    @Test fun playbackAnnouncedBeforePanelReplaysOnceWhenEnabled() {
        ledger.open(73, "music", true)
        assertEquals(emptyList<Int>(), events)
        ledger.start(output())
        ledger.open(73, "music", true)
        assertEquals(listOf(73), events)
    }

    @Test fun playbackWithoutAnnouncementCannotFabricateAnId() {
        ledger.start(output())
        assertEquals(emptyList<Int>(), events)
    }

    @Test fun stopAndRestartWithoutAnotherPlayReattachesKnownSession() {
        val first = output()
        ledger.start(first)
        ledger.open(73, "music", true)
        ledger.stop(first)
        assertEquals(listOf(73, -73), events)
        ledger.start(output())
        assertEquals(listOf(73, -73, 73), events)
    }

    @Test fun reentryAndServiceReplacementDoNotDuplicateEffects() {
        val first = output()
        ledger.start(first)
        ledger.open(73, "music", true)
        ledger.start(first)
        assertEquals(listOf(73), events)
        ledger.start(output())
        ledger.stop(first)
        ledger.close(73, "music")
        assertEquals(listOf(73, -73, 73, -73), events)
    }

    @Test fun closeWhileOffInvalidatesReplay() {
        val first = output()
        ledger.start(first)
        ledger.open(73, "music", true)
        ledger.stop(first)
        ledger.close(73, "music")
        ledger.start(output())
        assertEquals(listOf(73, -73), events)
    }

    @Test fun processDeathForgetsIds() {
        ledger.open(12, "player", true)
        MediaEqSessions().start(output())
        assertEquals(emptyList<Int>(), events)
    }

    @Test fun filtersUnsafeSessionsAndForeignClose() {
        ledger.start(output())
        ledger.open(0, "music", true)
        ledger.open(-1, "music", true)
        ledger.open(4, "", true)
        ledger.open(5, "other", false)
        ledger.open(6, "music", true)
        ledger.close(6, "other")
        ledger.open(6, "music", false)
        assertEquals(listOf(6, -6), events)
    }

    @Test fun addingNeutralBandRetainsItThroughPresetEditAndReload() {
        val base = MediaEqProfile.flat
        assertEquals(MediaEqProfile.InvalidBand.EMPTY, MediaEqProfile.validate("", "0", base))
        assertNull(MediaEqProfile.validate("500", "0", base))
        val added = MediaEqProfile.normalize(base + MediaEqBand(500, 0))
        assertEquals(MediaEqProfile.InvalidBand.DUPLICATE, MediaEqProfile.validate("500", "0", added))
        assertNull(MediaEqProfile.validate("500", "-2", added, 500))
        val edited = added.map { if (it.hz == 500) it.copy(db = -2f) else it }
        val loaded = MediaEqProfile.decode(MediaEqProfile.encode(MediaEqProfile.withPreset(edited, MediaEqPreset.SOFT)))
        assertEquals(MediaEqBand(500, -2), loaded.single { it.hz == 500 })
        assertEquals(MediaEqProfile.preset(MediaEqPreset.SOFT), loaded.filterNot { it.hz == 500 })
    }

    @Test fun boundsAndCapacityAreExplicit() {
        val base = MediaEqProfile.flat
        assertNull(MediaEqProfile.validate("20", "-6", base))
        assertNull(MediaEqProfile.validate("31", "-6", base))
        assertNull(MediaEqProfile.validate("16000", "6", base))
        for (hz in listOf("19", "16001", "0", "abc")) {
            assertEquals(MediaEqProfile.InvalidBand.FREQUENCY, MediaEqProfile.validate(hz, "0", base))
        }
        assertEquals(MediaEqProfile.InvalidBand.GAIN, MediaEqProfile.validate("500", "7", base))
        assertEquals(MediaEqProfile.InvalidBand.DUPLICATE, MediaEqProfile.validate("160", "0", base))
        val full = base + (1..5).map { MediaEqBand(it * 100, 0) }
        assertEquals(MediaEqProfile.InvalidBand.FULL, MediaEqProfile.validate("700", "0", full))
        assertNull(MediaEqProfile.validate("700", "0", full, 500))
    }

    @Test fun graphScaleAndGainFollowTheSliders() {
        assertEquals(0f, MediaEqProfile.position(20), 0.0001f)
        assertEquals(1f, MediaEqProfile.position(16000), 0.0001f)
        assertEquals(566, MediaEqProfile.frequency(0.5f))
        assertEquals(0.5f, MediaEqProfile.position(566), 0.0001f)
        assertEquals(3f, MediaEqProfile.dragGain(0, -0.25f), 0f)
        assertEquals(6f, MediaEqProfile.dragGain(2, -0.8f), 0f)
        assertEquals(-6f, MediaEqProfile.dragGain(-3, 0.8f), 0f)
    }

    @Test fun playerSuppliedIdIsRemovedOnPauseButBroadcastKeepsOwnership() {
        ledger.start(output())
        ledger.hint(12, "music")
        ledger.removeHint(12, "music")
        ledger.hint(14, "music")
        ledger.open(14, "music", true)
        ledger.removeHint(14, "music")
        assertEquals(listOf(12, -12, 14), events)
        ledger.close(14, "music")
        assertEquals(listOf(12, -12, 14, -14), events)
    }
}
