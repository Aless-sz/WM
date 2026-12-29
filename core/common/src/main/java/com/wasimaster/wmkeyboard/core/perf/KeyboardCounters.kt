package com.wasimaster.wmkeyboard.core.perf

import java.util.concurrent.atomic.AtomicLong

/** Opt-in process totals. Never stores characters, coordinates, app identity or key timestamps. */
object KeyboardCounters {
    @Volatile var frameTracking = false
        private set
    @Volatile var measuringKeys = false
        private set

    private val frames = AtomicLong()
    private val slow = AtomicLong()
    private val keys = AtomicLong()
    private val nanos = AtomicLong()
    internal var refreshFrames: (() -> Unit)? = null

    /** UI thread only. No listeners or timing calls while disabled. */
    fun enable(trackFrames: Boolean, trackKeys: Boolean) {
        measuringKeys = trackKeys
        if (frameTracking == trackFrames) return
        frameTracking = trackFrames
        refreshFrames?.invoke()
    }

    internal fun frame(isSlow: Boolean) {
        if (isSlow) slow.incrementAndGet()
        frames.incrementAndGet()
    }

    fun key(durationNanos: Long) {
        nanos.addAndGet(durationNanos)
        keys.incrementAndGet()
    }

    data class Totals(val frames: Long, val slow: Long, val keys: Long, val nanos: Long)
    fun read() = Totals(frames.get(), slow.get(), keys.get(), nanos.get())
}
