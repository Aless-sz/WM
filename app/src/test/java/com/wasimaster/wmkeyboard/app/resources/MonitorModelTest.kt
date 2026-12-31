package com.wasimaster.wmkeyboard.app.resources

import org.junit.Assert.*
import org.junit.Test

class MonitorModelTest {
    @Test fun globalRequestDoesNotCountAsAnAttachedSession() {
        assertEquals("Global ?", Gauge.EQ.label(-3.0))
        assertEquals("En espera", Gauge.EQ.label(0.0))
        assertEquals("Activo · 1", Gauge.EQ.label(1.0))
    }
    @Test fun roundTrip() {
        for (g in Gauge.entries) for (style in DisplayStyle.entries) for (shape in BadgeShape.entries) {
            val b = Badge(shape, style, 66, -55394, 35, 500, 41, true, true, .721f, .54f, 7)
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
        val legacy = Badge.decode(Gauge.RAM, "CIRCLE|VALUE|52|null|75|2000|0|false|true|false|0.6|0.4|0")
        assertEquals(.6f, legacy.x)
        assertTrue(legacy.pass)
        assertEquals(1f, legacy.moved(.6f, -.1f).x)
        assertEquals(0f, Badge().moved(.1f, -.1f).y)
    }
    @Test fun thermalZonesRequireAnExplicitSensorName() {
        listOf("CPU", "cpu7", "cpu-0-1-usr", "cpu0-thermal", "cpu1-silver-usr", "cpu_temp").forEach {
            assertEquals(it, Gauge.CPU_TEMP, thermalGauge(it))
        }
        listOf("gpu", " GPU-0-usr ", "gpu_thermal").forEach {
            assertEquals(it, Gauge.GPU_TEMP, thermalGauge(it))
        }
        listOf("cpu-trip", "cpu-0-0-step", "cpu-limit", "cpu-virtual", "cpu_max", "cpufreq",
            "cpu-battery", "gpu-cooling", "gpu-throttle", "skin", "tsens_tz_sensor0", "soc").forEach {
            assertNull(it, thermalGauge(it))
        }
    }

    @Test fun temperaturesAreMillidegreesAndIsolatedExtremesDoNotDominate() {
        val readings = listOf("36500", " 37000\n", "105000", "0", "-1", "invalid").mapNotNull(::thermalCelsius)
        assertEquals(listOf(36.5, 37.0, 105.0), readings)
        assertEquals(37.0, thermalMedian(readings))
        assertEquals(105.0, thermalMedian(listOf(105.0)))
        assertEquals(105.0, thermalMedian(listOf(105.0, 105.0, 38.0)))
        assertEquals(37.5, thermalMedian(listOf(38.0, 37.0)))
        assertNull(thermalMedian(emptyList()))
        assertNull(thermalCelsius("2147483647"))
        assertNull(thermalCelsius("37"))
    }

    @Test fun previewAndResetDoNotMutateCommittedBadges() {
        val original = Badge.defaultFor(Gauge.RAM).copy(x = 1f)
        val committed = mapOf(Gauge.RAM to original, Gauge.BAT to Badge.defaultFor(Gauge.BAT))
        val draft = BadgeDraft(Gauge.RAM, original, true)
        draft.configure(original.copy(opacity = 80))
        draft.move(.34f, .82f)
        draft.configure(original.copy(size = 100))
        assertEquals(original.copy(x = 0f, y = .82f, size = 100), draft.overlayOn(committed)[Gauge.RAM])
        draft.move(.73f, .68f)
        assertEquals(1f, draft.badge.x)
        draft.reset()
        assertEquals(Badge.defaultFor(Gauge.RAM), draft.badge)
        assertEquals(committed - Gauge.RAM, draft.overlayOn(committed))
        assertEquals(original, committed[Gauge.RAM])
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

    @Test fun positionShortcutsKeepOtherAxisAndSurviveStaleStyle() {
        val start = Badge.defaultFor(Gauge.RAM).copy(pass = true)
        val draft = BadgeDraft(Gauge.RAM, start, true)
        draft.place(left = 1f)
        assertEquals(start.y, draft.badge.y)
        draft.place(top = .85f)
        draft.configure(start.copy(size = 64))
        assertEquals(start.copy(x = 1f, y = .85f, size = 64), draft.badge)
        draft.place(top = 1.2f)
        assertEquals(1f, draft.badge.y)
        draft.place(left = 1f)
        assertEquals(draft.badge, Badge.decode(Gauge.RAM, draft.badge.encode()))
    }

    @Test fun dockingRespectsMotionAndScalesWithDistanceInDp() {
        assertEquals(0L, dockDuration(500, 2f, false))
        assertEquals(0L, dockDuration(2, 2f, true))
        assertEquals(dockDuration(80, 1f, true), dockDuration(240, 3f, true))
        assertTrue(dockDuration(40, 2f, true) < dockDuration(400, 2f, true))
        assertEquals(800L, dockDuration(4000, 1f, true))
        assertEquals(800L, dockDuration(420, 3f, true))
        assertEquals(560L, dockDuration(105, 3f, true))
    }
}
