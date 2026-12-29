package com.wasimaster.wmkeyboard.app.resources

import org.junit.Assert.*
import org.junit.Test

class MonitorModelTest {
    @Test fun roundTrip() {
        for (g in Gauge.entries) for (style in DisplayStyle.entries) for (shape in BadgeShape.entries) {
            val b = Badge(shape, style, 66, -55394, 35, 500, 41, false, true, true, .721f, .54f, 7)
            assertEquals(b, Badge.decode(g, b.encode()))
        }
    }
    @Test fun corruptValuesAreSafe() {
        assertEquals(Badge.defaultFor(Gauge.PSS), Badge.decode(Gauge.PSS, "wrong"))
        val corrupt = Badge(size = -1, opacity = 400, interval = 0, x = Float.NaN, y = 2f, core = -8)
        assertEquals(Badge(size = 36, opacity = 100, y = 1f), Badge.decode(Gauge.BAT, corrupt.encode()))
    }
    @Test fun dragDoesNotEscapeAndDockChangesPositionOnlyAtRelease() {
        assertEquals(1f, Badge().moved(.6f, -.1f).x)
        assertEquals(.6f, Badge(dock = false).moved(.6f, -.1f).x)
        assertEquals(0f, Badge().moved(.1f, -.1f).y)
    }
    @Test fun overlappingPassThroughWindowsObserveCombinedLimit() {
        for (count in 1..24) {
            val alpha = safeOpacity(100, count, .8f)
            assertTrue(1.0 - Math.pow(1.0 - alpha, count.toDouble()) <= .8)
        }
        assertEquals(.2f, safeOpacity(20, 1, .8f))
    }
    @Test fun cpuIsAnIntervalAndGuestTimeIsNotCountedTwice() {
        val before = cpuCounters("cpu3  10 10 10 70 0 0 0 0 100 100")
        val after = cpuCounters("cpu3  20 20 20 130 10 0 0 0 100 100")
        assertEquals(CpuTicks(30,100), before)
        assertEquals(30.0, after?.percentSince(before))
        assertNull(before?.percentSince(null))
        assertNull(before?.percentSince(after))
        assertNull(cpuCounters("cpu 0 0 0 NA"))
    }
    @Test fun powerUsesMicroampsAndMillivolts() {
        assertEquals(2.0, estimatedWatts(-500_000, 4000))
        assertNull(estimatedWatts(Int.MIN_VALUE, 4000))
        assertNull(estimatedWatts(1543, null))
    }
    @Test fun historyIsBoundedAndExportHasNoUserData() {
        var points = emptyList<Reading>()
        repeat(300) { points = points.appendReading(Reading(it.toLong(), null)) }
        assertEquals(HISTORY_LIMIT, points.size)
        val csv = monitorCsv(mapOf(Gauge.PSS to points))
        assertTrue(csv.startsWith("metric,elapsed_ms,value,unit\nPSS,180,,MiB\n"))
        assertTrue(csv.endsWith("PSS,299,,MiB\n"))
    }
    @Test fun timingAndLabels() {
        assertEquals(listOf(500L, 1000L, 2000L, 5000L, 10000L), monitorRates)
        assertEquals("—", Gauge.GPU_TEMP.label(null))
        assertEquals("En espera", Gauge.EQ.label(0.0))
        assertEquals("Activo · 1", Gauge.EQ.label(1.0))
        assertEquals("Apagado", Gauge.EQ.label(-1.0))
    }
}
