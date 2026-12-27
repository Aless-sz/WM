package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaEqProfileTest {
    @Test fun missingOrBrokenProfileIsFlat() {
        assertEquals(MediaEqProfile.flat, MediaEqProfile.decode(null))
        assertEquals(MediaEqProfile.flat, MediaEqProfile.decode("invalid;2:30;NaN:3;100:invalid"))
    }

    @Test fun profileIsBoundedUniqueAndSorted() {
        val normalized = MediaEqProfile.normalize(
            listOf(MediaEqBand(160, 100), MediaEqBand(160, -100), MediaEqBand(22, 6)) +
                (100..109).map { MediaEqBand(it, 90) },
        )
        assertEquals(8, normalized.size)
        assertEquals(normalized.sortedBy { it.hz }, normalized)
        assertTrue(normalized.all { it.db in -6..6 && it.hz in 40..16_000 })
        assertEquals(-6, normalized.first { it.hz == 160 }.db)
        assertEquals(normalized, MediaEqProfile.decode(MediaEqProfile.encode(normalized)))
    }

    @Test fun boostReducesInputRatherThanClipping() {
        assertEquals(-3f, MediaEqProfile.headroom(MediaEqProfile.preset(MediaEqPreset.BASS)), 0f)
        assertEquals(0f, MediaEqProfile.headroom(MediaEqProfile.flat), 0f)
    }
}
