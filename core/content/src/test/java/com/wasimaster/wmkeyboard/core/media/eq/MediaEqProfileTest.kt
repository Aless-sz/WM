package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaEqProfileTest {
    @Test fun fractionalGainSurvivesEncodingAndAcceptsLocalDecimalSeparator() {
        for (i in -200..200) {
            val curve = flatWithGain(i / 10f)
            assertEquals(curve, MediaEqProfile.decode(MediaEqProfile.encode(curve)))
        }
        assertEquals(-1.2f, checkNotNull("-1,2".readGain()), 0f)
        for (bad in listOf("NaN", "1e2", "-1.25", "1,2.3")) assertEquals(null, bad.readGain())
    }

    private fun flatWithGain(gain: Float) = MediaEqProfile.flat.map { it.copy(db = gain) }

    @Test fun missingOrBrokenProfileIsFlat() {
        assertEquals(MediaEqProfile.flat, MediaEqProfile.decode(null))
        assertEquals(MediaEqProfile.flat, MediaEqProfile.decode("invalid;2:30;NaN:3;100:invalid"))
    }

    @Test fun profileIsBoundedUniqueAndSorted() {
        val normalized = MediaEqProfile.normalize(
            listOf(MediaEqBand(160, 100), MediaEqBand(160, -100), MediaEqBand(19, 6)) +
                (100..129).map { MediaEqBand(it, 90) },
        )
        assertEquals(20, normalized.size)
        assertEquals(normalized.sortedBy { it.hz }, normalized)
        assertTrue(normalized.all { it.db in -20f..20f && it.hz in 20..16_000 })
        assertEquals(-20f, normalized.first { it.hz == 160 }.db, 0f)
        assertEquals(normalized, MediaEqProfile.decode(MediaEqProfile.encode(normalized)))
    }

    @Test fun lowFrequencyBandsValidateAndSurvivePresetStorage() {
        val profile = MediaEqProfile.flat + listOf(MediaEqBand(20, -3), MediaEqBand(31, -4))
        assertEquals(null, MediaEqProfile.validate("20", "-3", MediaEqProfile.flat))
        assertEquals(null, MediaEqProfile.validate("31", "-4", MediaEqProfile.flat))
        assertEquals(MediaEqProfile.InvalidBand.FREQUENCY,
            MediaEqProfile.validate("19", "0", MediaEqProfile.flat))
        assertEquals(MediaEqProfile.InvalidBand.FREQUENCY,
            MediaEqProfile.validate("16001", "0", MediaEqProfile.flat))
        val restored = MediaEqProfile.decode(MediaEqProfile.encode(profile))
        assertEquals(MediaEqProfile.normalize(profile), restored)
        assertEquals(listOf(20, 31), restored.filter { !it.quick }.map { it.hz })
    }

    @Test fun boostReducesInputRatherThanClipping() {
        assertEquals(-3f, MediaEqProfile.headroom(MediaEqProfile.preset(MediaEqPreset.BASS)), 0f)
        assertEquals(0f, MediaEqProfile.headroom(MediaEqProfile.flat), 0f)
    }

    @Test fun eightBandDragWritesOnlyTheChangedCutoffAndANewSessionGetsAllBands() {
        var profile = (MediaEqProfile.flat + listOf(80, 250, 400, 4000, 12000)
            .map { MediaEqBand(it, -2) }).sortedBy { it.hz }
        var gainWrites = 0
        var bandWrites = 0
        fun writer() = MediaEqWriter({ gainWrites++ }, { _, _ -> bandWrites++ })
        val active = writer()
        active.applyBands(profile)
        active.applyBands(profile)
        assertEquals(9, gainWrites + bandWrites)
        gainWrites = 0
        bandWrites = 0
        repeat(100) { step ->
            profile = profile.map { if (it.hz == 400 + step) it.copy(hz = it.hz + 1) else it }
            active.applyBands(profile)
        }
        assertEquals(100, bandWrites)
        assertEquals(0, gainWrites)
        writer().applyBands(profile)
        assertEquals(108, bandWrites)
        assertEquals(1, gainWrites)
    }

    @Test fun crossingAndChangingPeaksKeepCutoffsOrderedAndHeadroomSafe() {
        val applied = mutableListOf<MediaEqBand>()
        var gain = 0f
        val writer = MediaEqWriter({ gain = it }, { index, band ->
            if (index == applied.size) applied.add(band) else applied[index] = band
            assertTrue(applied.zipWithNext().all { (a, b) -> a.hz < b.hz })
            assertTrue(applied.all { it.db + gain <= 0 })
        })
        val random = kotlin.random.Random(43)
        repeat(500) {
            val next = (20..16000).let { range ->
                List(8) { range.first + random.nextInt(range.last - range.first) }.distinct().sorted()
            }
            if (next.size == 8) {
                val bands = next.mapIndexed { index, hz -> MediaEqBand(hz, random.nextInt(-6, 7), index < 3) }
                writer.applyBands(bands)
                assertEquals(bands.map { it.hz to it.db }, applied.map { it.hz to it.db })
                assertEquals(MediaEqProfile.headroom(bands), gain, 0f)
                for (preset in MediaEqPreset.entries) assertEquals(
                    MediaEqProfile.withPreset(bands, preset) == bands, MediaEqProfile.matches(bands, preset))
            }
        }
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
        assertEquals(source.copy(hz = 1798, db = 3f), dragTo(1800))
        assertEquals(source.copy(hz = 10000, db = 3f), dragTo(10000))
        assertEquals(source.copy(hz = 20, db = -6f), MediaEqProfile.dragged(source, others, -2f, 2f))
        assertEquals(source.copy(hz = 16000, db = 6f), MediaEqProfile.dragged(source, others, 2f, -2f))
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
        assertEquals(extras.map { it.hz }, bass.filterNot { it.quick }.map { it.hz })
        assertEquals(listOf(3f, 0f, 0f, -1f, -1f), bass.filterNot { it.quick }.map { it.db })
        assertEquals(listOf(260, 1900, 8100), bass.filter { it.quick }.map { it.hz })
        assertEquals(listOf(3f, 0f, -1f), bass.filter { it.quick }.map { it.db })
        assertEquals(MediaEqProfile.InvalidBand.FULL, MediaEqProfile.validate("600", "0", bass))
    }

    @Test fun allConfiguredLimitsApplyToGesturesAndExactInput() {
        for (count in MediaEqLimits.bandChoices) for (db in MediaEqLimits.gainChoices) {
            val limits = MediaEqLimits(count, db)
            val full = MediaEqProfile.flat + List(count - 3) { MediaEqBand(40 + it, -db) }
            assertEquals(MediaEqProfile.InvalidBand.FULL, MediaEqProfile.validate("600", "0", full, limits = limits))
            assertEquals(null, MediaEqProfile.validate("600", db.toString(), full, 160, limits))
            assertEquals(MediaEqProfile.InvalidBand.GAIN,
                MediaEqProfile.validate("600", (db + 1).toString(), full, 160, limits))
            assertEquals(db.toFloat(), MediaEqProfile.dragGain(0, -.5f, db), 0f)
            assertEquals(-db.toFloat(), MediaEqProfile.dragGain(0, .5f, db), 0f)
            assertEquals(MediaEqProfile.normalize(full), MediaEqProfile.decode(MediaEqProfile.encode(full)))
        }
    }
}
