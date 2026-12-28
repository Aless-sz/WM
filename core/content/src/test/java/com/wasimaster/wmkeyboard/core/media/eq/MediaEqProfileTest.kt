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

    @Test fun logarithmicGraphCanReachEveryIntegerFrequency() {
        for (hz in MediaEqProfile.MIN_HZ..MediaEqProfile.MAX_HZ) {
            assertEquals(hz, MediaEqProfile.frequency(MediaEqProfile.position(hz)))
        }
    }

    @Test fun pointCanCrossOtherBandsWithoutMergingOrChangingTheirGains() {
        val source = MediaEqBand(160, 0)
        val others = listOf(MediaEqBand(1800, 2), MediaEqBand(8000, -2), MediaEqBand(1799, 1))
        fun dragTo(hz: Int) = MediaEqProfile.dragged(source, others,
            MediaEqProfile.position(hz) - MediaEqProfile.position(source.hz), -.25f)
        assertEquals(source.copy(hz = 1798, db = 3), dragTo(1800))
        assertEquals(source.copy(hz = 10000, db = 3), dragTo(10000))
        assertEquals(source.copy(hz = 40, db = -6), MediaEqProfile.dragged(source, others, -2f, 2f))
        assertEquals(source.copy(hz = 16000, db = 6), MediaEqProfile.dragged(source, others, 2f, -2f))
        assertEquals(others.sortedBy { it.hz },
            MediaEqProfile.normalize(others + dragTo(10000)).filterNot { it.hz == 10000 })
    }

    @Test fun movedBaseBandsAndReusedFrequenciesSurviveSavingAndPresetsAtCapacity() {
        val legacy = "160:2;500:0;1800:-1;8000:0"
        assertEquals(legacy, MediaEqProfile.encode(MediaEqProfile.decode(legacy)))
        val moved = MediaEqProfile.flat.map { it.copy(hz = it.hz + 100) }
        val extras = listOf(160, 500, 1800, 3000, 8000).map { MediaEqBand(it, -2, quick = false) }
        val profile = (moved + extras).sortedBy { it.hz }
        assertEquals(profile, MediaEqProfile.decode(MediaEqProfile.encode(profile)))
        val bass = MediaEqProfile.withPreset(profile, MediaEqPreset.BASS)
        assertEquals(extras, bass.filterNot { it.quick })
        assertEquals(listOf(260, 1900, 8100), bass.filter { it.quick }.map { it.hz })
        assertEquals(listOf(3, 0, -1), bass.filter { it.quick }.map { it.db })
        assertEquals(MediaEqProfile.InvalidBand.FULL, MediaEqProfile.validate("600", "0", bass))
    }
}
