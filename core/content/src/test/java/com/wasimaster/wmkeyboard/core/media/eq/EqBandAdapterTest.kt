package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.*
import org.junit.Test

class EqBandAdapterTest {
    @Test fun splittingPreservesAllLevelsAndDoesNotMoveExistingPoints() {
        val source = MediaEqProfile.normalize(MediaEqProfile.preset(MediaEqPreset.BASS) +
            listOf(MediaEqBand(20, -20), MediaEqBand(31, 15), MediaEqBand(16000, -1)))
        val expanded = adaptBands(source, 20)
        assertTrue(expanded.containsAll(source))
        for (hz in 20..16000) assertEquals(source.gainAt(hz), expanded.gainAt(hz))
        assertEquals(MediaEqProfile.headroom(source), MediaEqProfile.headroom(expanded))
    }

    @Test fun everyConversionKeepsStorageAndQuickRolesValid() {
        val full = adaptBands(MediaEqProfile.flat, 20).mapIndexed { i, b -> b.copy(db = i * 2f - 19.9f) }
        for (size in 3..20) {
            val source = adaptBands(full, size)
            for (count in 3..20) {
                val result = adaptBands(source, count)
                assertEquals(count, result.map { it.hz }.distinct().size)
                assertEquals(3, result.count { it.quick })
                assertEquals(result, MediaEqProfile.decode(MediaEqProfile.encode(result)))
                if (size == count) assertEquals(source, result)
            }
        }
    }

    @Test fun mergingOnlyRedundantSplitsPreservesResponse() {
        val source = MediaEqProfile.preset(MediaEqPreset.SOFT)
        val reduced = adaptBands(adaptBands(source, 20), 3)
        for (hz in 20..16000) assertEquals(source.gainAt(hz), reduced.gainAt(hz))
    }
}
