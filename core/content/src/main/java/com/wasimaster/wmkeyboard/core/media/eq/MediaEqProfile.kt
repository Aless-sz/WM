package com.wasimaster.wmkeyboard.core.media.eq

import kotlin.math.ln
import kotlin.math.roundToInt

data class MediaEqBand(val hz: Int, val db: Int)

enum class MediaEqPreset(val gains: List<Int>) {
    FLAT(listOf(0, 0, 0)), BASS(listOf(3, 0, -1)), SOFT(listOf(1, 0, -3)),
}

object MediaEqProfile {
    const val MAX_CUSTOM = 5
    const val MIN_HZ = 40
    const val MAX_HZ = 16000
    const val MAX_DB = 6
    val quickFrequencies = listOf(160, 1800, 8000)
    val flat = quickFrequencies.map { MediaEqBand(it, 0) }

    enum class InvalidBand { EMPTY, FREQUENCY, GAIN, DUPLICATE, FULL }

    fun validate(hz: String, db: String, bands: List<MediaEqBand>, previous: Int? = null): InvalidBand? = when {
        hz.isBlank() -> InvalidBand.EMPTY
        (hz.toIntOrNull() ?: 0) !in MIN_HZ..MAX_HZ -> InvalidBand.FREQUENCY
        (db.toIntOrNull() ?: Int.MAX_VALUE) !in -MAX_DB..MAX_DB -> InvalidBand.GAIN
        bands.any { it.hz == hz.toInt() && it.hz != previous } -> InvalidBand.DUPLICATE
        previous == null && bands.count { it.hz !in quickFrequencies } >= MAX_CUSTOM -> InvalidBand.FULL
        else -> null
    }

    fun withPreset(bands: List<MediaEqBand>, preset: MediaEqPreset): List<MediaEqBand> =
        normalize(bands.filterNot { it.hz in quickFrequencies } + preset(preset))

    fun position(hz: Int): Float =
        ln(hz.coerceIn(MIN_HZ, MAX_HZ).toFloat() / MIN_HZ) / ln(MAX_HZ.toFloat() / MIN_HZ)

    fun dragGain(initial: Int, fractionDown: Float): Int =
        (initial - 2 * MAX_DB * fractionDown).roundToInt().coerceIn(-MAX_DB, MAX_DB)

    fun normalize(bands: List<MediaEqBand>): List<MediaEqBand> {
        val quick = quickFrequencies.map { hz ->
            MediaEqBand(hz, (bands.lastOrNull { it.hz == hz }?.db ?: 0).coerceIn(-MAX_DB, MAX_DB))
        }
        val extra = bands.filter { it.hz in MIN_HZ..MAX_HZ && it.hz !in quickFrequencies }
            .distinctBy { it.hz }.take(MAX_CUSTOM).map { it.copy(db = it.db.coerceIn(-MAX_DB, MAX_DB)) }
        return (quick + extra).sortedBy { it.hz }
    }

    fun preset(preset: MediaEqPreset): List<MediaEqBand> =
        quickFrequencies.zip(preset.gains).map { (hz, db) -> MediaEqBand(hz, db) }

    fun encode(bands: List<MediaEqBand>): String = normalize(bands).joinToString(";") { "${it.hz}:${it.db}" }

    fun decode(raw: String?): List<MediaEqBand> = normalize(raw.orEmpty().take(160).split(';').mapNotNull {
        val parts = it.split(':')
        if (parts.size != 2) return@mapNotNull null
        MediaEqBand(parts[0].toIntOrNull() ?: return@mapNotNull null, parts[1].toIntOrNull() ?: return@mapNotNull null)
    })

    fun headroom(bands: List<MediaEqBand>): Float = -normalize(bands).maxOf { it.db }.coerceAtLeast(0).toFloat()
}
