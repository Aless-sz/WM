package com.wasimaster.wmkeyboard.app.resources

import java.util.Locale
import kotlin.math.abs
import kotlin.math.pow
import kotlin.math.roundToInt

/** Only numerical aggregates. No key, title, session id, package or precise timestamp. */
internal enum class Gauge(val tag: String, val title: String, val unit: String, val hint: String = "") {
    BAT_TEMP("BAT", "Temperatura de batería", "°C"),
    BAT("BATERÍA", "Nivel de batería", "%"),
    RAM("RAM", "RAM del teléfono", "%", "Porcentaje de la RAM accesible que Android no indica como disponible. La memoria en caché puede contarse de otra forma en Ajustes."),
    AMP("BAT", "Corriente de batería", "mA", "Positiva al cargar y negativa al descargar, según el sensor."),
    POWER("≈ BAT", "Potencia estimada", "W", "Magnitud de la corriente de batería por el voltaje informado. Estima el flujo de energía de la batería, que puede diferir del consumo del teléfono al cargar."),
    HZ("PANEL", "Frecuencia de pantalla", "Hz", "Frecuencia que informa la pantalla. No indica los FPS de una aplicación."),
    CPU("CPU", "Uso total de CPU", "%", "Android puede restringir los contadores del sistema."),
    CORE("CPU", "Uso por núcleo", "%", "Selecciona el núcleo. Los núcleos desconectados o restringidos aparecen sin datos."),
    CPU_TEMP("CPU", "Temperatura CPU", "°C", "Mediana de las zonas térmicas de CPU identificadas y accesibles. Puede diferir de la batería y del núcleo más caliente."),
    GPU_TEMP("GPU", "Temperatura GPU", "°C", "Mediana de las zonas térmicas de GPU identificadas y accesibles."),
    GLOBAL_FPS("FPS", "FPS de otras apps", "fps", "No disponible. Android no proporciona sus fotogramas a WM."),
    PSS("WM RAM", "RAM de WM", "MiB", "PSS del proceso principal. Android distribuye la memoria compartida entre procesos."),
    NATIVE("WM NAT", "Memoria nativa", "MiB"),
    GRAPHICS("WM GPU", "Memoria gráfica", "MiB", "El controlador puede omitir esta lectura."),
    PROCESS("WM CPU", "Uso de CPU de WM", "%", "100 % equivale a un núcleo ocupado. Puede superar 100 %."),
    TIME("WM CPU", "Tiempo de procesador", "s", "Acumulado desde el inicio del proceso."),
    FPS("WM FPS", "FPS del teclado", "fps", "Fotogramas dibujados por el teclado por segundo. Una imagen estática puede dar 0."),
    JANK("WM LAG", "Cuadros lentos", "%", "Porcentaje marcado por JankStats entre los fotogramas dibujados por el teclado."),
    LATENCY("WM TECLA", "Latencia de procesamiento", "ms", "Tiempo medio en procesar una tecla en WM. Excluye la espera de la app y la pantalla. No guarda lo escrito."),
    SERVICES("WM SERV", "Servicios activos", ""),
    MODELS("WM IA", "Modelos cargados", ""),
    EQ("WM EQ", "EQ y sesiones de audio", "", "Muestra las sesiones directas. «Global ?» indica que Android recibió la solicitud global, sin confirmar el resultado audible."),
    // Append to preserve the default positions of every existing gauge.
    AVAILABLE("DISP.", "RAM disponible", "GiB", "Estimación de Android. Incluye memoria recuperable y puede superar la RAM libre."),
    LINUX_RAM("RAM L", "RAM Linux", "%", "Uso según MemAvailable del sistema. Es independiente de Shizuku. Si el teléfono restringe la lectura, aparece un guion."),
    ;

    val phone get() = ordinal < PSS.ordinal || this == AVAILABLE || this == LINUX_RAM
    val temperature get() = unit == "°C"
    // A missing source is not a zero. WM process CPU can exceed 100% on multiple cores.
    fun valid(value: Double?): Double? = value?.takeIf { v ->
        v.isFinite() && when (this) {
            BAT, RAM, LINUX_RAM, CPU, CORE, JANK -> v in 0.0..100.0
            HZ, PSS, NATIVE, GRAPHICS -> v > 0
            GLOBAL_FPS -> false
            BAT_TEMP -> v in -100.0..150.0
            CPU_TEMP, GPU_TEMP -> v in 1.0..150.0
            AMP -> true
            EQ -> v >= -3.0 && v == v.toInt().toDouble()
            else -> v >= 0
        }
    }

    fun label(value: Double?): String {
        if (value == null || valid(value) == null) return "—"
        if (this == EQ) return when (value.toInt()) {
            -3 -> "Global ?"
            -2 -> "Error"
            -1 -> "Apagado"
            0 -> "En espera"
            else -> "Activo · ${value.toInt()}"
        }
        val number = if ((this == POWER || this == LATENCY || this == AVAILABLE) && abs(value) < 100)
            String.format(Locale.getDefault(), "%.1f", value) else value.roundToInt().toString()
        return number + unit
    }
}

internal enum class BadgeShape(val text: String) {
    CIRCLE("Círculo"), RECT("Rectángulo"), PILL("Cápsula"), TEXT("Solo texto")
}
internal enum class DisplayStyle(val text: String) { VALUE("Valor"), LINE("Gráfico"), ARC("Arco") }

internal val monitorRates = listOf(500L, 1000L, 2000L, 5000L, 10000L)

internal enum class AlertLevel(val prefix: String, val label: String) {
    EARLY("!", "Aviso previo"), HIGH("!!", "Límite alcanzado")
}

internal val earlyColor = 0xffffd166.toInt()
internal val highColor = 0xffff8772.toInt()

internal data class Badge(
    val shape: BadgeShape = BadgeShape.CIRCLE,
    val style: DisplayStyle = DisplayStyle.VALUE,
    val size: Int = 52,
    val tint: Int? = null,
    val opacity: Int = 75,
    val interval: Long = 2000L,
    val warning: Int = 0,
    val pass: Boolean = false,
    val immersive: Boolean = false,
    val x: Float = 0f,
    val y: Float = .25f,
    val core: Int = 0,
    val early: Int = 0,
    val earlyTint: Int = earlyColor,
    val highTint: Int = highColor,
) {
    fun normalized() = copy(
        size = size.coerceIn(36, 112), opacity = opacity.coerceIn(20, 100),
        interval = interval.takeIf { it in monitorRates } ?: 2000L,
        warning = warning.takeIf { it in 25..110 } ?: 0,
        early = early.takeIf { warning in 26..110 && it in 25 until warning } ?: 0,
        earlyTint = earlyTint or 0xff000000.toInt(),
        highTint = highTint or 0xff000000.toInt(),
        x = x.takeIf { it.isFinite() }?.coerceIn(0f, 1f) ?: 0f,
        y = y.takeIf { it.isFinite() }?.coerceIn(0f, 1f) ?: .25f,
        core = core.coerceIn(0, 127),
    )

    fun alert(metric: Gauge, reading: Double?): AlertLevel? {
        if (!metric.temperature || warning !in 25..110) return null
        val value = metric.valid(reading) ?: return null
        return when {
            value >= warning -> AlertLevel.HIGH
            early in 25 until warning && value >= early -> AlertLevel.EARLY
            else -> null
        }
    }

    fun moved(left: Float, top: Float) =
        copy(x = if (left < .5f) 0f else 1f, y = top).normalized()

    // Keep field 7 in the on-disk layout for older versions. Snapping is now automatic.
    fun encode() = listOf(shape, style, size, tint, opacity, interval, warning,
        true, pass, immersive, x, y, core, early, earlyTint, highTint).joinToString("|")

    companion object {
        fun defaultFor(g: Gauge) = Badge(
            y = when (g) {
                Gauge.AVAILABLE, Gauge.LINUX_RAM -> .96f
                else -> .07f + .085f * (g.ordinal % 11)
            },
            x = if (g.phone && g != Gauge.LINUX_RAM) 0f else 1f,
        )

        fun decode(g: Gauge, raw: String?): Badge = runCatching {
            val f = requireNotNull(raw).take(160).split('|')
            Badge(BadgeShape.valueOf(f[0]), DisplayStyle.valueOf(f[1]), f[2].toInt(),
                f[3].toIntOrNull(), f[4].toInt(), f[5].toLong(), f[6].toInt(),
                f[8].toBooleanStrict(), f[9].toBooleanStrict(),
                f[10].toFloat(), f[11].toFloat(), f[12].toInt(),
                f.getOrNull(13)?.toIntOrNull() ?: 0,
                f.getOrNull(14)?.toIntOrNull() ?: earlyColor,
                f.getOrNull(15)?.toIntOrNull() ?: highColor).normalized()
        }.getOrElse { defaultFor(g) }
    }
}

/** The sheet owns style, the actual overlay owns coordinates. Only Reset replaces both. */
internal class BadgeDraft(val metric: Gauge, initial: Badge, var enabled: Boolean) {
    var badge = initial
        private set

    fun configure(style: Badge) {
        badge = style.copy(x = badge.x, y = badge.y).normalized()
    }

    fun move(x: Float, y: Float) {
        badge = badge.moved(x, y)
    }

    fun place(left: Float? = null, top: Float? = null) {
        badge = badge.copy(x = left ?: badge.x, y = top ?: badge.y).normalized()
    }

    fun reset() {
        badge = Badge.defaultFor(metric)
        enabled = false
    }

    fun overlayOn(committed: Map<Gauge, Badge>): Map<Gauge, Badge> =
        if (enabled) committed + (metric to badge) else committed - metric
}

// Match complete sensor names, including Qualcomm's cpu-0-1-usr and cpu1-silver-usr.
// A prefix alone also matches control, trip, cooling, limit and virtual zones.
private val thermalSensor = Regex(
    """(cpu|gpu)(?:-?[0-9]+){0,3}(?:-?(?:silver|gold|prime|big|little|mid|cluster)[0-9]*)?(?:-?(?:usr|thermal|therm|temp|sensor))?"""
)

// Only GPU-specific names with explicit sensor, subsystem or core suffixes.
// Reject generic SoC, max, battery, control, virtual and shutdown zones.
private val gpuSensor = Regex(
    """(?:gpu(?:ss)?|adreno|kgsl-3d0)(?:-?(?:core|top|bottom|therm|thermal|temp|sensor))?(?:-?[0-9]+){0,3}(?:-(?:usr|therm|thermal|temp|sensor))?"""
)

internal fun thermalGauge(type: String): Gauge? {
    val name = type.trim().lowercase().replace('_', '-')
    if (gpuSensor.matches(name)) return Gauge.GPU_TEMP
    val match = thermalSensor.matchEntire(name) ?: return null
    return if (match.groupValues[1] == "cpu") Gauge.CPU_TEMP else Gauge.GPU_TEMP
}

// Linux thermal_zone*/temp is in millidegrees Celsius. A bare 37, for example,
// is ambiguous here. Never rescale to match a battery reading or clamp a hot sensor.
internal fun thermalCelsius(raw: String): Double? =
    raw.trim().toLongOrNull()?.takeIf { it in 1_000L..150_000L }?.div(1000.0)

internal fun thermalMedian(values: List<Double>): Double? {
    if (values.isEmpty()) return null
    val sorted = values.sorted()
    return (sorted[(sorted.size - 1) / 2] + sorted[sorted.size / 2]) / 2
}

internal data class CpuTicks(val busy: Long, val total: Long) {
    fun percentSince(old: CpuTicks?): Double? {
        if (old == null || total <= old.total || busy < old.busy) return null
        return (100.0 * (busy - old.busy) / (total - old.total)).takeIf { it <= 100 }
    }
}

private val counterSeparator = Regex("""\s+""")

// Keep only requested rows. In particular, CPU alone needs the first line.
internal fun requestedCpuTicks(lines: Sequence<String>, total: Boolean, core: Int?): Map<String, CpuTicks?> {
    val name = core?.let { "cpu$it" }
    val needed = (if (total) 1 else 0) + (if (core != null) 1 else 0)
    if (needed == 0) return emptyMap()
    val result = HashMap<String, CpuTicks?>(2)
    for (line in lines) {
        if (!line.startsWith("cpu")) break
        val key = line.takeWhile { !it.isWhitespace() }
        if ((total && key == "cpu") || key == name) result[key] = cpuCounters(line)
        if (result.size == needed) break
    }
    return result
}

/** guest and guest_nice are already included in user and nice. */
internal fun cpuCounters(line: String): CpuTicks? {
    val ticks = line.trim().split(counterSeparator).drop(1).take(8).map {
        it.toLongOrNull()?.takeIf { n -> n >= 0 } ?: return null
    }
    if (ticks.size < 4) return null
    val sum = ticks.sum()
    return CpuTicks(sum - ticks[3] - (ticks.getOrNull(4) ?: 0), sum)
}

internal fun estimatedWatts(microAmps: Int?, milliVolts: Int?): Double? =
    if (microAmps == null || microAmps == Int.MIN_VALUE || milliVolts == null || milliVolts <= 0) null
    else abs(microAmps.toDouble() * milliVolts) / 1e9

// Android combines the opacity of every overlapping overlay from the same UID.
internal fun safeOpacity(requested: Int, overlapping: Int, ceiling: Float): Float =
    minOf(requested / 100f, (1 - (1 - ceiling.coerceIn(0f, 1f).toDouble()).pow(
        1.0 / overlapping.coerceAtLeast(1))).toFloat() * .999f)

internal enum class GpuSource(val status: String) {
    ZONE("Zona térmica"), HWMON("Sensor hwmon"),
    UNAVAILABLE("Sin sensor GPU identificable y accesible"),
    INVALID("Sensor GPU identificado sin lectura válida"),
}

internal data class Reading(val elapsed: Long, val value: Double?, val gpuSource: GpuSource? = null)
internal const val HISTORY_LIMIT = 120
internal fun List<Reading>.appendReading(point: Reading): List<Reading> {
    // Keep published snapshots immutable for the chart and simultaneous CSV exports.
    val start = (size - HISTORY_LIMIT + 1).coerceAtLeast(0)
    val next = ArrayList<Reading>(size - start + 1)
    for (i in start until size) next.add(this[i])
    next.add(point)
    return next
}

internal fun monitorCsv(history: Map<Gauge, List<Reading>>) = buildString {
    appendLine("metric,elapsed_ms,value,unit")
    for ((metric, points) in history) for (point in points) {
        appendLine("${metric.name},${point.elapsed},${point.value ?: ""},${metric.unit}")
    }
}

// 800 ms for a full slide at 1x animation scale. Zero means immediate.
internal fun dockDuration(distancePx: Int, travelWidthPx: Int, motion: Boolean): Long {
    if (!motion || travelWidthPx <= 0 || distancePx <= 1) return 0L
    val fraction = (2f * distancePx / travelWidthPx).coerceIn(0f, 1f)
    return (320 + 480 * kotlin.math.sqrt(fraction)).roundToInt().toLong()
}
