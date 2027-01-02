package com.wasimaster.wmkeyboard.core.media.eq

import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.roundToInt

// A band keeps its role even when it crosses another point or vacates a
// factory frequency. The default also reads the original two-field profiles.
data class MediaEqBand(
    val hz: Int,
    val db: Float,
    val quick: Boolean = hz in MediaEqProfile.quickFrequencies,
) {
    constructor(hz: Int, db: Int, quick: Boolean = hz in MediaEqProfile.quickFrequencies) :
        this(hz, db.toFloat(), quick)
}

internal fun Float.tenth(limit: Int = MediaEqProfile.MAX_DB): Float =
    if (isFinite()) (coerceIn(-limit.toFloat(), limit.toFloat()) * 10).roundToInt() / 10f else 0f

// Keep the detent narrower than one step, regardless of the display range.
// Approach zero inside 0.04 dB, release at 0.08. A small Schmitt band around
// each other midpoint prevents jitter and symmetric rounding avoids a sign bias.
internal fun touchGain(raw: Float, previous: Float, maxDb: Int): Float {
    if (!raw.isFinite()) return previous
    val level = raw.coerceIn(-maxDb.toFloat(), maxDb.toFloat())
    val magnitude = abs(level)
    if (magnitude <= .04f || previous == 0f && magnitude < .08f) return 0f
    if (previous != 0f && abs(previous) <= maxDb && abs(level - previous) < .06f) return previous
    val tenths = (magnitude * 10f).roundToInt().coerceAtLeast(1)
    return (if (level < 0f) -tenths else tenths) / 10f
}

private val gainPattern = Regex("""[+-]?[0-9]{1,3}(?:[.,][0-9])?""")
internal fun String.readGain(): Float? =
    takeIf { gainPattern.matches(it) }?.replace(',', '.')?.toFloatOrNull()

private fun Float.storedGain() = if (this == toInt().toFloat()) toInt().toString() else toString()

enum class MediaEqPreset(val gains: List<Int>) {
    FLAT(listOf(0, 0, 0)), BASS(listOf(3, 0, -1)), SOFT(listOf(1, 0, -3)),
}

// Editor limits stay independent of the storage format. A narrow editor
// must never truncate a preset that was saved with a wider range.
data class MediaEqLimits(val maxBands: Int = 8, val maxDb: Int = 6) {
    init {
        require(maxBands in bandChoices && maxDb in gainChoices)
    }

    // The stored legacy ceiling follows a growing curve. It must not disable
    // manual insertion now that the count control resizes the curve directly.
    internal fun forManualEdit() = copy(maxBands = bandChoices.last())

    fun including(bands: List<MediaEqBand>): MediaEqLimits {
        val peak = bands.maxOfOrNull { kotlin.math.ceil(abs(it.db.tenth())).toInt() } ?: 0
        return MediaEqLimits(
            bandChoices.first { it >= maxOf(maxBands, bands.size.coerceAtMost(20)) },
            gainChoices.first { it >= maxOf(maxDb, peak) },
        )
    }

    companion object {
        val bandChoices = (3..20).toList()
        val gainChoices = listOf(6, 10, 12, 15, 20)
    }
}

object MediaEqProfile {
    const val MAX_CUSTOM = 17
    const val MIN_HZ = 20
    const val MAX_HZ = 16000
    const val MAX_DB = 20
    private val logRange = ln(MAX_HZ.toDouble() / MIN_HZ)
    val quickFrequencies = listOf(160, 1800, 8000)
    val flat = quickFrequencies.map { MediaEqBand(it, 0) }

    enum class InvalidBand { EMPTY, FREQUENCY, GAIN, DUPLICATE, FULL }

    fun validate(
        hz: String, db: String, bands: List<MediaEqBand>, previous: Int? = null,
        limits: MediaEqLimits = MediaEqLimits(),
    ): InvalidBand? = when {
        hz.isBlank() -> InvalidBand.EMPTY
        (hz.toIntOrNull() ?: 0) !in MIN_HZ..MAX_HZ -> InvalidBand.FREQUENCY
        (db.readGain() ?: Float.NaN) !in -limits.maxDb.toFloat()..limits.maxDb.toFloat() -> InvalidBand.GAIN
        bands.any { it.hz == hz.toInt() && it.hz != previous } -> InvalidBand.DUPLICATE
        previous == null && bands.size >= limits.maxBands -> InvalidBand.FULL
        else -> null
    }

    // The three controls mark upper edges. Apply their ranges to every split,
    // including frequencies below the first and above the last control.
    private inline fun visitPreset(
        bands: List<MediaEqBand>, preset: MediaEqPreset, visit: (MediaEqBand, Float) -> Unit,
    ) {
        var index = 0
        for (band in bands) {
            visit(band, preset.gains[index].toFloat())
            if (band.quick && index < preset.gains.lastIndex) index++
        }
    }

    internal fun matches(bands: List<MediaEqBand>, preset: MediaEqPreset): Boolean {
        visitPreset(bands, preset) { band, db -> if (band.db != db) return false }
        return bands.isNotEmpty()
    }

    fun withPreset(bands: List<MediaEqBand>, preset: MediaEqPreset): List<MediaEqBand> =
        buildList { visitPreset(normalize(bands), preset) { band, db -> add(band.copy(db = db)) } }

    fun position(hz: Int): Float =
        ln(hz.coerceIn(MIN_HZ, MAX_HZ).toFloat() / MIN_HZ) / logRange.toFloat()

    fun frequency(position: Float): Int =
        (MIN_HZ * exp(position.coerceIn(0f, 1f) * logRange))
            .roundToInt().coerceIn(MIN_HZ, MAX_HZ)

    // Always use the original touch offset. At a collision, stay one free
    // Hz away rather than merging bands or shifting the stationary point.
    fun dragged(
        original: MediaEqBand, others: List<MediaEqBand>, across: Float, down: Float,
        maxDb: Int = 6,
    ): MediaEqBand = original.copy(
        hz = draggedHz(original.hz, others, across),
        db = dragGain(original.db, down, maxDb),
    )

    internal fun draggedHz(startHz: Int, others: List<MediaEqBand>, across: Float): Int {
        if (across == 0f) return startHz
        val target = frequency(position(startHz) + across)
        return if (others.none { it.hz == target }) target else {
            val towardStart = if (target > startHz) -1 else 1
            (1..others.size + 1).firstNotNullOfOrNull { distance ->
                val candidate = target + distance * towardStart
                candidate.takeIf { it in MIN_HZ..MAX_HZ && others.none { other -> other.hz == it } }
            } ?: startHz
        }
    }

    fun dragGain(initial: Number, fractionDown: Float, maxDb: Int = 6): Float =
        (initial.toFloat() - 2 * maxDb * fractionDown).tenth(maxDb)

    fun normalize(bands: List<MediaEqBand>): List<MediaEqBand> {
        fun MediaEqBand.safe() = copy(db = db.tenth())
        val valid = bands.filter { it.hz in MIN_HZ..MAX_HZ }
        val quick = valid.filter { it.quick }.associateBy { it.hz }.values
            .take(quickFrequencies.size).map { it.safe() }.toMutableList()
        val extra = valid.filter { !it.quick && quick.none { q -> q.hz == it.hz } }
            .distinctBy { it.hz }.take(MAX_CUSTOM).map { it.safe() }
        // Only malformed or incomplete profiles need missing bands restored.
        for (hz in quickFrequencies) {
            if (quick.size == quickFrequencies.size) break
            if (quick.any { it.hz == hz }) continue
            val free = generateSequence(hz) { it + 1 }.first { n ->
                quick.none { it.hz == n } && extra.none { it.hz == n }
            }
            quick += MediaEqBand(free, 0, quick = true)
        }
        return (quick + extra).sortedBy { it.hz }
    }

    fun preset(preset: MediaEqPreset): List<MediaEqBand> =
        quickFrequencies.zip(preset.gains).map { (hz, db) -> MediaEqBand(hz, db) }

    fun encode(bands: List<MediaEqBand>): String = normalize(bands).joinToString(";") {
        val role = when {
            it.quick == (it.hz in quickFrequencies) -> ""
            it.quick -> ":q"
            else -> ":x"
        }
        "${it.hz}:${it.db.storedGain()}$role"
    }

    fun decode(raw: String?): List<MediaEqBand> = normalize(raw.orEmpty().take(384).split(';').mapNotNull {
        val parts = it.split(':')
        if (parts.size !in 2..3) return@mapNotNull null
        val hz = parts[0].toIntOrNull() ?: return@mapNotNull null
        val db = parts[1].readGain() ?: return@mapNotNull null
        val quick = when (parts.getOrNull(2)) {
            null -> hz in quickFrequencies
            "q" -> true
            "x" -> false
            else -> return@mapNotNull null
        }
        MediaEqBand(hz, db, quick)
    })

    fun headroom(bands: List<MediaEqBand>): Float = normalizedHeadroom(normalize(bands))

    internal fun normalizedHeadroom(bands: List<MediaEqBand>): Float =
        -bands.maxOf { it.db }.coerceAtLeast(0f)
}

/** One writer per attached effect. Only receives immutable, sorted, normalized profiles.
 * The service recreates the effect and its writer when the band count changes. */
internal class MediaEqWriter(
    private val setGain: (Float) -> Unit,
    private val setBand: (Int, MediaEqBand) -> Unit,
) {
    private var last: List<MediaEqBand>? = null
    private var gain = 0f

    fun applyBands(next: List<MediaEqBand>, preamp: Float = 0f) {
        val old = last
        val targetGain = MediaEqProfile.normalizedHeadroom(next) + preamp.coerceIn(-20f, 0f)
        if (next == old && targetGain == gain) return
        // Attenuate before boosting, release headroom only after the old peak is gone.
        if (old == null || targetGain < gain) setGain(targetGain)
        if (old == null) {
            next.forEachIndexed(setBand)
        } else {
            check(old.size == next.size)
            // Keep cutoffs ordered even between two native calls when points cross.
            for (i in next.indices) {
                if (next[i].hz < old[i].hz ||
                    (next[i].hz == old[i].hz && next[i].db != old[i].db)) setBand(i, next[i])
            }
            for (i in next.lastIndex downTo 0) {
                if (next[i].hz > old[i].hz) setBand(i, next[i])
            }
            if (targetGain > gain) setGain(targetGain)
        }
        gain = targetGain
        last = next
    }
}
