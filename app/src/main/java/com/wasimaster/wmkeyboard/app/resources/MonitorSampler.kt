package com.wasimaster.wmkeyboard.app.resources

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.display.DisplayManager
import android.os.BatteryManager
import android.os.Build
import android.os.SystemClock
import android.view.Display
import com.wasimaster.wmkeyboard.core.media.eq.MediaEqState
import com.wasimaster.wmkeyboard.core.media.eq.MediaEqStatus
import com.wasimaster.wmkeyboard.core.perf.KeyboardCounters
import com.wasimaster.wmkeyboard.ime.resources.ResidentModels
import java.io.File

/** Coalesce expensive calls when Resources is open at the same time as the indicators. */
internal object SharedResources {
    private class Recent<T : Any> {
        private var last: T? = null
        private var at = 0L
        @Synchronized fun sample(read: () -> T): T {
            val now = SystemClock.elapsedRealtime()
            return last?.takeIf { now - at < 450 } ?: read().also { at = now; last = it }
        }
    }
    private val phone = Recent<PhoneRam>()
    fun phoneRam(context: Context) = phone.sample { readPhoneRam(context) }

    // A manual comparison needs a fresh reading alongside /proc/meminfo.
    fun readPhoneRam(context: Context): PhoneRam {
        val info = ActivityManager.MemoryInfo()
        context.getSystemService(ActivityManager::class.java)?.getMemoryInfo(info)
        val advertised = if (Build.VERSION.SDK_INT >= 34) info.advertisedMem.takeIf { it > 0 } else null
        return PhoneRam(info.totalMem, info.availMem, info.lowMemory, advertised)
    }
    private val ram = Recent<ResourceProbe.Memory>()
    private val services = Recent<List<String>>()
    fun memory() = ram.sample { ResourceProbe.readMemory() }
    fun services(context: Context) = services.sample { ResourceProbe.runningServices(context) }
}

// Do not use a generic hwmon name or an unlabelled channel. A device may expose
// unrelated sensors. Read only each GPU label’s corresponding tempN_input.
internal fun gpuChannels(root: File): List<File> {
    val label = Regex("""temp[0-9]+_label""")
    return root.listFiles().orEmpty().asSequence()
        .filter { it.name.matches(Regex("""hwmon[0-9]+""")) }
        .flatMap { it.listFiles().orEmpty().asSequence() }
        .filter { label.matches(it.name) }
        .filter { runCatching { thermalGauge(it.readText()) }.getOrNull() == Gauge.GPU_TEMP }
        .map { File(it.parentFile, it.name.removeSuffix("_label") + "_input") }
        .toList()
}

internal fun readThermal(files: List<File>) = thermalMedian(files.mapNotNull { file ->
    runCatching { thermalCelsius(file.readText()) }.getOrNull()
})

/** One instance per visible monitoring session. All reads take place on a worker. */
internal class MonitorSampler(private val context: Context) {
    private val proc = File("/proc/stat").takeIf { it.canRead() }
    private val ticks = mutableMapOf<Gauge, Pair<String, CpuTicks>>()
    private var cpu: Pair<Long, Long>? = null
    private val frames = mutableMapOf<Gauge, Pair<Long, KeyboardCounters.Totals>>()

    // Called after collectLatest has joined the previous sample, before the next one.
    fun keepOnly(enabled: Set<Gauge>) {
        ticks.keys.retainAll(enabled)
        frames.keys.retainAll(enabled)
        if (Gauge.PROCESS !in enabled) cpu = null
    }

    // Only explicitly named, readable sensors. Do not infer CPU or GPU from skin/battery.
    private val zones by lazy {
        runCatching { File("/sys/class/thermal").listFiles() }.getOrNull().orEmpty().asSequence()
            .filter { it.name.startsWith("thermal_zone") }
            .mapNotNull { dir ->
                val file = File(dir, "temp")
                val type = File(dir, "type")
                if (!type.canRead()) return@mapNotNull null
                val metric = runCatching { thermalGauge(type.readText()) }.getOrNull()
                    ?: return@mapNotNull null
                if (!file.canRead() && metric != Gauge.GPU_TEMP) return@mapNotNull null
                metric to file
            }.groupBy({ it.first }, { it.second })
    }

    private val gpuInputs by lazy {
        runCatching { gpuChannels(File("/sys/class/hwmon")) }.getOrDefault(emptyList())
    }
    var gpuSource: GpuSource? = null
        private set

    private fun gpuTemperature(): Double? {
        val named = zones[Gauge.GPU_TEMP].orEmpty()
        readThermal(named)?.let {
            gpuSource = GpuSource.ZONE
            return it
        }
        val fallback = readThermal(gpuInputs)
        gpuSource = when {
            fallback != null -> GpuSource.HWMON
            named.isNotEmpty() || gpuInputs.isNotEmpty() -> GpuSource.INVALID
            else -> GpuSource.UNAVAILABLE
        }
        return fallback
    }

    fun sample(due: Map<Gauge, Badge>): Map<Gauge, Double?> {
        val now = SystemClock.elapsedRealtime()
        val battery by lazy {
            context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                ?.takeIf { it.getBooleanExtra(BatteryManager.EXTRA_PRESENT, true) }
        }
        fun extra(key: String) = battery?.getIntExtra(key, Int.MIN_VALUE)?.takeUnless { it == Int.MIN_VALUE }
        val amps by lazy { context.getSystemService(BatteryManager::class.java)
            ?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW)?.takeUnless { it == Int.MIN_VALUE } }
        val usage by lazy {
            proc?.useLines { lines ->
                requestedCpuTicks(lines, Gauge.CPU in due, due[Gauge.CORE]?.core)
            }
        }
        val processMs by lazy { ResourceProbe.processCpuMs() }
        val phone by lazy { SharedResources.phoneRam(context) }
        val memory by lazy { SharedResources.memory() }
        val totals by lazy { KeyboardCounters.read() }
        return due.mapValues { (metric, config) ->
            runCatching {
                when (metric) {
                    Gauge.BAT -> {
                        val scale = extra(BatteryManager.EXTRA_SCALE)?.takeIf { it > 0 }
                        val level = extra(BatteryManager.EXTRA_LEVEL)
                        if (level != null && scale != null && level in 0..scale) 100.0 * level / scale else null
                    }
                    Gauge.BAT_TEMP -> extra(BatteryManager.EXTRA_TEMPERATURE)?.div(10.0)
                    Gauge.AMP -> amps?.div(1000.0)
                    Gauge.POWER -> estimatedWatts(amps, extra(BatteryManager.EXTRA_VOLTAGE))
                    Gauge.HZ -> context.getSystemService(DisplayManager::class.java)
                        ?.getDisplay(Display.DEFAULT_DISPLAY)?.refreshRate?.toDouble()
                    Gauge.RAM -> phone.usedPercent
                    Gauge.LINUX_RAM -> LinuxRam.read()?.usedPercent
                    Gauge.AVAILABLE -> phone.availableGiB
                    Gauge.CPU_TEMP -> readThermal(zones[metric].orEmpty())
                    Gauge.GPU_TEMP -> gpuTemperature()
                    Gauge.CPU, Gauge.CORE -> {
                        val name = if (metric == Gauge.CPU) "cpu" else "cpu${config.core}"
                        val value = usage?.get(name)
                        val old = ticks.remove(metric)?.takeIf { it.first == name }
                        if (value != null) ticks[metric] = name to value
                        value?.percentSince(old?.second)
                    }
                    Gauge.GLOBAL_FPS -> null
                    Gauge.PSS -> memory.totalPssKb / 1024.0
                    Gauge.NATIVE -> memory.nativeHeapKb / 1024.0
                    Gauge.GRAPHICS -> memory.graphicsKb.takeIf { it > 0 }?.div(1024.0)
                    Gauge.PROCESS -> {
                        val last = cpu
                        val ms = processMs
                        cpu = now to ms
                        if (last != null && now > last.first) 100.0 * (ms - last.second) / (now - last.first) else null
                    }
                    Gauge.TIME -> processMs / 1000.0
                    Gauge.FPS, Gauge.JANK, Gauge.LATENCY -> {
                        val last = frames.put(metric, now to totals)
                        val old = last?.second
                        val drawn = totals.frames - (old?.frames ?: 0)
                        when {
                            old == null || last.first >= now -> null
                            metric == Gauge.FPS -> 1000.0 * drawn / (now - last.first)
                            metric == Gauge.JANK && drawn > 0 -> 100.0 * (totals.slow - old.slow) / drawn
                            metric == Gauge.LATENCY && totals.keys > old.keys ->
                                (totals.nanos - old.nanos).toDouble() / (totals.keys - old.keys) / 1e6
                            else -> null
                        }
                    }
                    Gauge.MODELS -> ResidentModels.loaded(context).size.toDouble()
                    Gauge.SERVICES -> SharedResources.services(context).size.toDouble()
                    Gauge.EQ -> when (MediaEqState.status.value) {
                        MediaEqStatus.GLOBAL_REQUESTED, MediaEqStatus.GLOBAL_FIXED -> -3.0
                        MediaEqStatus.OFF -> -1.0
                        MediaEqStatus.GLOBAL_FAILED, MediaEqStatus.EFFECT_UNAVAILABLE, MediaEqStatus.START_FAILED -> -2.0
                        MediaEqStatus.ATTACHED -> MediaEqState.attachedCount.value.toDouble()
                        else -> 0.0
                    }
                }
            }.getOrNull()?.let(metric::valid)
        }
    }
}
