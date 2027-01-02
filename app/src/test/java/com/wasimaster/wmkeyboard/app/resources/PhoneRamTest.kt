package com.wasimaster.wmkeyboard.app.resources

import org.junit.Assert.*
import org.junit.Test

class PhoneRamTest {
    @Test fun calculateAgainstAccessibleTotalEvenIfRetailAmountIsHigher() {
        val gib = 1L shl 30
        val sample = PhoneRam(15 * gib, 6 * gib, false, 16 * gib)
        assertEquals(60.0, sample.usedPercent)
        assertEquals(6.0, sample.availableGiB)
        assertEquals("60%", Gauge.RAM.label(sample.usedPercent))
        assertEquals(Gauge.AVAILABLE, Gauge.valueOf("AVAILABLE"))
        assertTrue(Gauge.AVAILABLE.phone)
        assertFalse(Gauge.PSS.phone)
    }

    @Test fun noPercentOrAvailableValueFromInvalidSnapshots() {
        for ((total, available) in listOf(0L to 0L, 10L to 11L, 10L to -1L)) {
            val sample = PhoneRam(total, available, false, null)
            assertNull(sample.usedPercent)
            assertNull(sample.availableGiB)
        }
        assertEquals(100.0, PhoneRam(100, 0, true, null).usedPercent)
        assertEquals(0.0, PhoneRam(100, 100, false, null).usedPercent)
    }

    @Test fun cacheComponentsAreDeductedOnce() {
        val parsed = checkNotNull(RamBreakdown.parse("16,000,000\n10,100,000 5,000,000 2,100,000 3,000,000\n"))
        assertEquals(36.875, parsed.activePercent, 1e-9)
        assertEquals(5000000L, parsed.cachedProcessesKiB)
        assertEquals(2100000L, parsed.cachedKernelKiB)
        assertEquals(3000000L, parsed.freeKiB)
        assertEquals(100.0, RamBreakdown.parse("100\n0 0 0 0")?.activePercent)
    }

    @Test fun availableAndCacheAdjustedReadingsCanDifferWithoutAnyFixedOffset() {
        // Illustrative totals in the proportions of the two settings screens.
        // They do not imply a particular OEM formula or a measured kernel cache.
        val sample = PhoneRam(16000000, 7040000, false, null)
        val details = checkNotNull(RamBreakdown.parse("16000000\n8700000 3700000 100000 4900000"))
        assertEquals(56.0, sample.usedPercent)
        assertEquals(45.625, details.activePercent, 1e-9)
    }

    @Test fun groupedFieldsAndAlignmentAreAcceptedWithoutWeakeningChecks() {
        val expected = RamBreakdown(16000000, 10100000, 5000000, 2100000, 3000000)
        assertEquals(expected, RamBreakdown.parse("16.000.000\r\n  10.100.000  5.000.000\t2.100.000 3.000.000"))
        assertNull(RamBreakdown.parse("16.000.000\n10,100,000 5,000,000 2,100,000 3,000,000"))
        assertNull(RamBreakdown.parse("16.00.000\n10 1 4 5"))
    }

    @Test fun malformedOrMixedSystemReportsHaveNoEstimate() {
        for (input in listOf(null, "", "denied", "0\n0 0 0 0", "1\n2 0 2 0", "16\n10 5 2 2",
            "16\n10 5 2 3\n16", "16\n10 5 2", "1,6\n10 5 2 3", "16\n10 -1 8 3", "9".repeat(200))) {
            assertNull(RamBreakdown.parse(input))
        }
    }

    @Test fun linuxAvailabilityDoesNotSubtractFileCacheTwice() {
        val linux = checkNotNull(LinuxRam.parse(sequenceOf(
            "MemTotal:       16000000 kB", "MemFree:        1000000 kB",
            "MemAvailable:    8958400 kB", "Buffers: 6000 kB", "Cached: 8000000 kB",
            "SwapCached: 0 kB",
        )))
        assertEquals(44.01, linux.usedPercent, 1e-8)
        assertEquals(1000000L, linux.freeKiB)
        assertEquals(8000000L, linux.fileCacheKiB)
        assertEquals(50.0, PhoneRam(16000000, 8000000, false, null).usedPercent)
    }

    @Test fun incompleteKernelDataNeverBecomesFakeUsage() {
        assertNull(LinuxRam.parse(emptySequence()))
        assertNull(LinuxRam.parse(sequenceOf("MemTotal: 10 kB", "MemFree: 4 kB", "Cached: 1 kB")))
        for (bad in listOf("-3 kB", "11 kB", "4 MB", "5", "3.5 kB", "1".repeat(80) + " kB")) {
            assertNull(LinuxRam.parse(sequenceOf("MemTotal: 10 kB", "MemAvailable: $bad")))
        }
        assertNull(LinuxRam.parse(sequenceOf("MemTotal: 0 kB", "MemAvailable: 0 kB")))
        assertEquals("—", Gauge.RAM.label(null))
        assertNull(Gauge.RAM.valid(101.0))
    }

    @Test fun optionalFieldsAndUnrelatedCountersCannotChangeTheReading() {
        for (available in listOf(0, 10)) {
            val sample = checkNotNull(LinuxRam.parse(sequenceOf(
                "MemAvailable:\t$available kB", "SwapCached: 7 kB", "MemTotal: 10 kB", "MemFree: 11 kB",
            )))
            assertNull(sample.fileCacheKiB)
            assertNull(sample.freeKiB)
            assertEquals(100.0 - 10.0 * available, sample.usedPercent, 0.0)
        }
    }

    @Test fun boundedReadStopsEarly() {
        var reads = 0
        val rows = listOf("MemTotal: 30 kB", "MemFree: 1 kB", "MemAvailable: 10 kB", "Cached: 9 kB")
        assertNotNull(LinuxRam.parse((rows + "Other: 1 kB").asSequence().onEach { reads++ }))
        assertEquals(4, reads)
        reads = 0
        assertNull(LinuxRam.parse(generateSequence { reads++; "Unrelated: 42 kB" }))
        assertEquals(16, reads)
    }

    @Test fun onlyOnePhoneRamPercentageAndOptInDiagnostics() {
        assertFalse(Gauge.entries.any { it.name == "LINUX_RAM" })
        val rows = sequenceOf("MemTotal: 10 kB", "MemAvailable: 5 kB", "MemFree: 2 kB", "Cached: 4 kB",
            "Active: 6 kB", "Inactive(anon): 2 kB", "Shmem: 21 kB", "Other: 3 kB")
        assertTrue(checkNotNull(LinuxRam.parse(rows)).counters.isEmpty())
        val detailed = checkNotNull(LinuxRam.parse(rows, true))
        assertEquals(mapOf("Active" to 6L, "Inactive(anon)" to 2L), detailed.counters)
        assertEquals(50.0, detailed.usedPercent, 0.0)
    }

    @Test fun timerReadsEachSourceOnceOnlyAfterDelay() = kotlinx.coroutines.runBlocking {
        val events = mutableListOf<String>()
        for (timed in listOf(true, false)) {
            events.clear()
            val result = captureRam(timed, {
                events.add("Android")
                PhoneRam(100, 41, false, null)
            }, { detailed ->
                events.add("Linux:$detailed")
                null
            }, { ms -> events.add("wait:$ms") })
            val expected = if (timed) listOf("wait:10000", "Android", "Linux:true") else listOf("Android", "Linux:false")
            assertEquals(expected, events)
            assertEquals(59.0, result.android?.usedPercent)
            assertNull(result.linux)
        }
    }

    @Test fun closingTimerPreventsBothReads() = kotlinx.coroutines.runBlocking {
        try {
            captureRam(true, { error("unexpected Android") }, { error("unexpected Linux") },
                { throw kotlinx.coroutines.CancellationException() })
            fail("cancelled measurement returned")
        } catch (_: kotlinx.coroutines.CancellationException) {
            // The dialog owns the timer.
        }
    }
}
