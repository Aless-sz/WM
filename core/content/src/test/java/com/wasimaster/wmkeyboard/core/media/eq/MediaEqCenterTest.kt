package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.*
import org.junit.Test

class MediaEqCenterTest {
    private val curve = listOf(31, 63, 125, 250, 1000, 2000, 4000, 16000).mapIndexed { i, hz ->
        MediaEqBand(hz, 0, quick = i == 2 || i == 4 || i == 7)
    }

    @Test fun factoryPresetsReplaceExtraGainsAndMatchAllBands() {
        for (count in 3..20) {
            val base = adaptBands(curve, count)
            for (preset in MediaEqPreset.entries) {
                val source = base.map { it.copy(db = -4.7f) }
                val applied = MediaEqProfile.withPreset(source, preset)
                assertEquals(base, applied.map { it.copy(db = 0f) })
                assertTrue(MediaEqProfile.matches(applied, preset))
                assertEquals(applied, MediaEqProfile.withPreset(base, preset))
                if (preset == MediaEqPreset.FLAT) assertEquals(base, applied)
                for (i in applied.indices) {
                    val dirty = applied.toMutableList()
                    dirty[i] = dirty[i].copy(db = dirty[i].db + .1f)
                    assertFalse(MediaEqProfile.matches(dirty, preset))
                }
            }
        }
    }

    @Test fun firstBassControlSurvivesFlatAndUnevenReductions() {
        val edited = curve.mapIndexed { i, band -> band.copy(db = i * .3f - 1f) }
        for (source in listOf(curve, edited)) for (n in 3..20) {
            val result = adaptBands(source, n)
            assertEquals(n, result.size)
            assertEquals(source.first().hz, result.first().hz)
            assertEquals(source.first().db, result.first().db, 0f)
            assertEquals(16000, result.last().hz)
            assertEquals(result, MediaEqProfile.decode(MediaEqProfile.encode(result)))
        }
        assertEquals(listOf(31, 250, 2000, 16000), adaptBands(curve, 4).map { it.hz })
        val old = listOf(1000, 2000, 4000, 16000).map { MediaEqBand(it, 2, it != 4000) }
        for (n in listOf(3, 5, 10)) {
            val fixed = adaptBands(old, n)
            assertEquals(31, fixed.first().hz)
            assertTrue(fixed.all { it.db == 2f })
        }
    }

    @Test fun zeroIsEasierToHoldThanToEnterAndManualTenthsStillWork() {
        for (max in MediaEqLimits.gainChoices) for (sign in listOf(1f, -1f)) {
            val radius = maxOf(.35f, .05f * max)
            assertEquals(0f, touchGain(sign * radius, 2f, max), 0f)
            assertEquals(0f, touchGain(sign * radius * 1.4f, 0f, max), 0f)
            assertNotEquals(0f, touchGain(sign * radius * 1.4f, 2f, max), 0f)
            assertNotEquals(0f, touchGain(sign * radius * 1.7f, 0f, max), 0f)
            assertEquals(sign * .1f, (sign * .1f).tenth(max), 0f)
        }
    }
}
