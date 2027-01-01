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

    @Test fun flatBassPeaksAndCutsAcrossEveryCountPair() {
        val grid = (0..256).map { MediaEqProfile.frequency(it / 256f) }
        var worst = 0.0
        var mean = 0.0
        var cases = 0
        for (size in 3..20) {
            val base = adaptBands(MediaEqProfile.flat, size)
            val curves = listOf(base, adaptBands(MediaEqProfile.preset(MediaEqPreset.BASS), size),
                base.mapIndexed { i, b -> if (i == size / 2) b.copy(db = 5.7f) else b },
                base.mapIndexed { i, b -> if (i == size / 2) b.copy(db = -5.7f) else b })
            for (curve in curves) for (target in 3..20) {
                val result = adaptBands(curve, target)
                val errors = (grid + curve.map { it.hz }).distinct().map {
                    kotlin.math.abs(result.gainAt(it) - curve.gainAt(it)).toDouble()
                }
                if (target >= size || curve == base) assertEquals(0.0, errors.max(), 0.0)
                else {
                    worst = maxOf(worst, errors.max())
                    mean += errors.average()
                    cases++
                }
                val lo = curve.minOf { it.db }
                val hi = curve.maxOf { it.db }
                assertTrue(result.all { it.db in lo..hi })
            }
        }
        println("Reduced nonflat curves: cases=$cases, mean absolute dB=${mean / cases}, peak absolute dB=$worst")
    }

    @Test fun fixedBandDriverUsesTenthsAfterHeadroom() {
        val bands = listOf(MediaEqBand(160, 1.2f), MediaEqBand(1800, -.3f), MediaEqBand(8000, .9f))
        val output = fixedLevels(intArrayOf(50000, 800000, 6000000), -1500, 1500, bands, 0f)
        assertEquals(listOf<Short>(0, -150, -30), output)
    }
}
