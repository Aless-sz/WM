package com.wasimaster.wmkeyboard.core.media.eq

import java.util.Collections
import java.util.Random
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sin
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaEqCompatibilityTest {
    @Test fun integerProfilesFrom569KeepValuesAndMovedQuickBands() {
        val random = Random(570)
        val defaults = listOf(160, 1800, 8000)
        for (count in 3..20) repeat(100) { sample ->
            val frequencies = defaults.toSortedSet()
            while (frequencies.size < count) frequencies.add(20 + random.nextInt(15981))
            val roles = frequencies.toMutableList()
            Collections.shuffle(roles, random)
            val quick = if (sample % 2 == 0) defaults else roles.take(3)
            val bands = frequencies.map { MediaEqBand(it, random.nextInt(41) - 20, it in quick) }
            // Construct the 569 format independently of the current encoder.
            val raw = bands.joinToString(";") {
                val suffix = when {
                    it.quick == (it.hz in defaults) -> ""
                    it.quick -> ":q"
                    else -> ":x"
                }
                "${it.hz}:${it.db.toInt()}$suffix"
            }
            val restored = MediaEqProfile.decode(raw)
            assertEquals(bands, restored)
            assertEquals(raw, MediaEqProfile.encode(restored))
        }
    }

    // A single peak between flat regions can fit in three bands. Force real
    // merges as well, measuring the editor model before driver processing.
    @Test fun reducingComplexProfilesReportsLossWhileSplitsAreExact() {
        val grid = (0..256).map { MediaEqProfile.frequency(it / 256f) }
        for (alternating in listOf(false, true)) {
            var reductions = 0
            var meanSum = 0.0
            var peak = 0.0
            for (size in 3..20) {
                val source = adaptBands(MediaEqProfile.flat, size).mapIndexed { index, band ->
                    val gain = when {
                        !alternating -> (35 * sin(index * 0.95)).roundToInt() / 10f
                        index % 2 == 0 -> 5.7f
                        else -> -5.7f
                    }
                    band.copy(db = gain)
                }
                val points = (grid + source.map { it.hz }).distinct()
                for (target in 3..20) {
                    val result = adaptBands(source, target)
                    assertEquals(target, result.size)
                    assertEquals(result, MediaEqProfile.decode(MediaEqProfile.encode(result)))
                    val errors = points.map { abs(source.gainAt(it) - result.gainAt(it)).toDouble() }
                    if (target >= size) {
                        assertEquals(0.0, errors.max(), 0.0)
                    } else {
                        meanSum += errors.average()
                        peak = maxOf(peak, errors.max())
                        reductions++
                    }
                }
            }
            assertEquals(153, reductions)
            val mean = meanSum / reductions
            println("Alternating=$alternating, mean absolute dB=$mean, peak absolute dB=$peak")
            // Baselines rounded up to the next 0.01 dB.
            assertTrue(mean <= if (alternating) 2.46 else 0.49)
            assertTrue(peak <= if (alternating) 8.91 else 4.61)
        }
    }
}
