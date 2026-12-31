package com.wasimaster.wmkeyboard.core.media.eq

import android.media.audiofx.AudioEffect
import android.media.audiofx.Equalizer
import kotlin.math.roundToInt

/** Hardware EQ uses millihertz and millibels. Project the upper-edge profile
 * onto its fixed centres. Fold compensation into each level, never boost. */
internal fun fixedLevels(
    centres: IntArray,
    low: Int,
    high: Int,
    bands: List<MediaEqBand>,
    preamp: Float,
): List<Short> {
    require(low < 0 && high >= 0 && centres.isNotEmpty())
    val gain = MediaEqProfile.normalizedHeadroom(bands) + preamp.coerceIn(-20f, 0f)
    return centres.map { centre ->
        require(centre > 0)
        val band = bands.firstOrNull { it.hz * 1000 >= centre } ?: bands.last()
        ((gain + band.db) * 100).roundToInt().coerceIn(low, high).toShort()
    }
}

/** Explicit Global mode only. Release the primary effect before trying this one. */
internal class FixedMixEffect : EqEffect {
    private val eq = Equalizer(0, 0)
    private var initial: Equalizer.Settings? = null
    private var centres = intArrayOf()
    private var range = shortArrayOf()
    private var last: List<Short>? = null
    private var enabled = false

    override fun apply(bands: List<MediaEqBand>, preamp: Float) {
        check(eq.hasControl())
        if (initial == null) {
            check(!eq.enabled)
            val count = eq.numberOfBands.toInt()
            check(count in 1..128)
            centres = IntArray(count) { eq.getCenterFreq(it.toShort()) }
            range = eq.bandLevelRange
            initial = eq.properties
        }
        val levels = fixedLevels(centres, range[0].toInt(), range[1].toInt(), bands, preamp)
        if (last != levels) {
            eq.properties = Equalizer.Settings().apply {
                curPreset = -1
                numBands = levels.size.toShort()
                bandLevels = levels.toShortArray()
            }
            last = levels
        }
        if (!enabled) {
            check(eq.setEnabled(true) == AudioEffect.SUCCESS)
            enabled = true
        }
        check(eq.enabled && eq.hasControl())
    }

    override fun release() {
        runCatching { if (enabled && eq.hasControl()) eq.setEnabled(false) }
        runCatching { initial?.let { if (eq.hasControl()) eq.properties = it } }
        eq.release()
    }
}
