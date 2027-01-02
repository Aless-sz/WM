package com.wasimaster.wmkeyboard.app.resources

import org.junit.Assert.*
import org.junit.Test

class MonitorModelTest {
    @Test fun cpuStopsReadingAfterRequestedCounters() {
        val lines = listOf("cpu  5 1 4 20", "cpu0 1 1 1 5", "cpu1 3 0 0 5", "cpu2 1 0 3 10", "intr 2")
        var visits = 0
        fun rows() = lines.asSequence().onEach { visits++ }
        assertEquals(mapOf("cpu" to CpuTicks(10, 30)), requestedCpuTicks(rows(), true, null))
        assertEquals(1, visits)
        visits = 0
        assertEquals(mapOf("cpu" to CpuTicks(10, 30), "cpu1" to CpuTicks(3, 8)), requestedCpuTicks(rows(), true, 1))
        assertEquals(3, visits)
        assertTrue(requestedCpuTicks(rows(), false, 7).isEmpty())
        assertEquals(mapOf("cpu2" to CpuTicks(4, 14)), requestedCpuTicks(rows(), false, 2))
    }

    @Test fun newSamplesKeepThePreviousExportAndTheLatestWindow() {
        val previous = List(HISTORY_LIMIT) { Reading(it.toLong(), it.toDouble()) }
        val copy = previous.toList()
        val next = previous.appendReading(Reading(120L, null))
        assertEquals(copy, previous)
        assertEquals(HISTORY_LIMIT, next.size)
        assertEquals(previous.drop(1), next.dropLast(1))
        assertNull(next.last().value)
    }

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
    @Test fun thermalAlertsAreOptInAndRejectMissingOrUnrelatedValues() {
        val b = Badge(warning = 60, early = 43, earlyTint = -42, highTint = -105)
        for (g in listOf(Gauge.CPU_TEMP, Gauge.GPU_TEMP, Gauge.BAT_TEMP)) {
            assertEquals(b, Badge.decode(g, b.encode()))
            assertNull(Badge().alert(g, 70.0))
            assertNull(b.alert(g, null))
            assertNull(b.alert(g, Double.NaN))
            assertNull(b.alert(g, Double.POSITIVE_INFINITY))
            assertNull(b.alert(g, 151.0))
            assertNull(b.alert(g, 42.99))
            assertEquals(AlertLevel.EARLY, b.alert(g, 43.0))
            assertEquals(AlertLevel.HIGH, b.alert(g, 60.0))
        }
        assertNull(b.alert(Gauge.CPU, 90.0))
        assertEquals(0, b.copy(early = 60).normalized().early)
        assertEquals(0, b.copy(warning = 0).normalized().early)
    }

    @Test fun existingTemperatureLimitsAndOtherPreferencesSurviveUpgrade() {
        val old = "CIRCLE|VALUE|52|null|75|2000|41|true|true|false|1.0|0.4|3"
        val b = Badge.decode(Gauge.BAT_TEMP, old)
        assertEquals(Badge(x = 1f, y = .4f, core = 3, pass = true, warning = 41), b)
        assertNull(b.alert(Gauge.BAT_TEMP, 40.99))
        assertEquals(AlertLevel.HIGH, b.alert(Gauge.BAT_TEMP, 41.0))
        assertEquals(b, Badge.decode(Gauge.BAT_TEMP, "$old|wrong|wrong|wrong"))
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

    @Test fun gpuAliasesMustBeCompleteAndHwmonMustNameTheChannel() {
        listOf("gpuss-0-usr", "GPU_CORE0", "Adreno", "kgsl-3d0", "gpu-therm-1").forEach {
            assertEquals(it, Gauge.GPU_TEMP, thermalGauge(it))
        }
        listOf("gpu-max", "gpu-virtual", "gpu-limit", "kgsl-3d0-trip", "gpu0-skin", "soc").forEach {
            assertNull(it, thermalGauge(it))
        }
        val root = java.nio.file.Files.createTempDirectory("wm-gpu").toFile()
        try {
            val device = root.resolve("hwmon1").apply { mkdir() }
            device.resolve("name").writeText("GPU")
            device.resolve("temp1_input").writeText("85000")
            device.resolve("temp2_label").writeText("CPU")
            device.resolve("temp2_input").writeText("66000")
            assertTrue(gpuChannels(root).isEmpty())
            device.resolve("temp3_label").writeText("gpuss-0-usr")
            val sensor = device.resolve("temp3_input")
            assertEquals(listOf(sensor), gpuChannels(root))
            assertNull(readThermal(gpuChannels(root)))
            sensor.writeText("44")
            assertNull(readThermal(gpuChannels(root)))
            sensor.writeText("44250")
            assertEquals(44.25, readThermal(gpuChannels(root)))
        } finally {
            root.deleteRecursively()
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
        // Temporarily enable touch handling, move vertically by dragging, then restore pass-through.
        draft.configure(draft.badge.copy(pass = false))
        draft.move(1f, .85f)
        draft.configure(start.copy(size = 64))
        assertEquals(start.copy(x = 1f, y = .85f, size = 64), draft.badge)
        draft.configure(draft.badge.copy(pass = false))
        draft.move(1f, 1.2f)
        assertEquals(1f, draft.badge.y)
        draft.configure(draft.badge.copy(pass = true))
        draft.place(left = 1f)
        assertTrue(draft.badge.pass)
        assertEquals(draft.badge, Badge.decode(Gauge.RAM, draft.badge.encode()))
    }

    @Test fun dockingUsesHalfTheAvailableWidthInEitherOrientation() {
        assertEquals(0L, dockDuration(500, 1000, false))
        assertEquals(0L, dockDuration(1, 1000, true))
        assertEquals(dockDuration(80, 500, true), dockDuration(240, 1500, true))
        assertTrue(dockDuration(40, 1000, true) < dockDuration(400, 1000, true))
        assertEquals(800L, dockDuration(500, 1000, true))
        assertEquals(800L, dockDuration(1200, 2400, true))
        assertEquals(560L, dockDuration(125, 1000, true))
    }

    @Test fun rejectMissingAndInvalidDataWithoutClampingValidValues() {
        for (metric in Gauge.entries) {
            assertNull(metric.valid(null))
            assertNull(metric.valid(Double.NaN))
            assertNull(metric.valid(Double.POSITIVE_INFINITY))
        }
        for (metric in listOf(Gauge.CPU, Gauge.CORE, Gauge.BAT, Gauge.RAM, Gauge.JANK)) {
            assertNull(metric.valid(101.0))
            assertNull(metric.valid(-1.0))
            assertEquals(0.0, metric.valid(0.0))
        }
        assertEquals(217.5, Gauge.PROCESS.valid(217.5))
        assertEquals(-200.0, Gauge.AMP.valid(-200.0))
        assertNull(Gauge.GLOBAL_FPS.valid(144.0))
        assertNull(Gauge.HZ.valid(0.0))
        assertEquals(0.0, Gauge.FPS.valid(0.0))
        assertEquals("—", Gauge.NATIVE.label(0.0))
        assertEquals("—", Gauge.PSS.label(-1.0))
        assertEquals("—", Gauge.LATENCY.label(-1.0))
    }
}
