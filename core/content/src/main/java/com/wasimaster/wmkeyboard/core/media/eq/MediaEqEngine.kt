package com.wasimaster.wmkeyboard.core.media.eq

import android.media.audiofx.AudioEffect
import android.media.audiofx.DynamicsProcessing
import androidx.annotation.RequiresApi
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

internal interface EqEffect {
    fun apply(bands: List<MediaEqBand>, preamp: Float)
    fun release()
}

@RequiresApi(28)
internal class NativeEqEffect(id: Int, count: Int) : EqEffect {
    private val effect = DynamicsProcessing(0, id, DynamicsProcessing.Config.Builder(
        DynamicsProcessing.VARIANT_FAVOR_TIME_RESOLUTION, 2, true, count, false, 0, false, 0, false,
    ).build())
    private val writer = MediaEqWriter(
        setGain = { effect.setInputGainAllChannelsTo(it) },
        setBand = { index, band ->
            effect.setPreEqBandAllChannelsTo(index,
                DynamicsProcessing.EqBand(true, band.hz.toFloat(), band.db.toFloat()))
        },
    )
    private var enabled = false
    override fun apply(bands: List<MediaEqBand>, preamp: Float) {
        if (!enabled) check(effect.hasControl())
        writer.applyBands(bands, preamp)
        if (!enabled) {
            check(effect.setEnabled(true) == AudioEffect.SUCCESS)
            enabled = true
        }
    }

    override fun release() {
        runCatching { if (enabled) effect.setEnabled(false) }
        effect.release()
    }
}

/** The generation distinguishes CLOSE + OPEN reusing an ID from duplicate notifications. */
internal data class EqRequest(
    val sessions: Map<Int, Long>,
    val bands: List<MediaEqBand>,
    val preamp: Float,
)

/** Confined to a single worker. Native handles never escape to Compose or the main thread. */
internal class MediaEqEngine(private val create: (Int, Int) -> EqEffect) {
    private class Slot(val generation: Long, val count: Int, val effect: EqEffect)
    private val slots = mutableMapOf<Int, Slot>()
    private val rejected = mutableMapOf<Int, Pair<Long, Int>>()

    private fun dispose(id: Int) {
        val slot = slots.remove(id) ?: return
        runCatching { slot.effect.release() }
        EqTrace.event(EqTrace.Event.RELEASE)
    }

    fun reconcile(next: EqRequest): Int {
        val count = next.bands.size
        slots.keys.toList().forEach { id ->
            val slot = slots.getValue(id)
            if (next.sessions[id] != slot.generation || slot.count != count) dispose(id)
        }
        // A device rejecting a topology must not trigger native construction on
        // every slider sample. Retry on a new OPEN, a count change or reactivation.
        rejected.keys.retainAll(next.sessions.keys)
        for ((id, generation) in next.sessions) {
            if (rejected[id] == (generation to count)) continue
            rejected.remove(id)
            try {
                val slot = slots.getOrPut(id) {
                    Slot(generation, count, create(id, count)).also { EqTrace.event(EqTrace.Event.CREATE) }
                }
                slot.effect.apply(next.bands, next.preamp)
            } catch (_: RuntimeException) {
                dispose(id)
                rejected[id] = generation to count
                EqTrace.event(EqTrace.Event.ERROR)
            }
        }
        return slots.size
    }
}

/** All service generations share a FIFO lane so teardown precedes a rapid off/on.
 * Conflate pending drag samples. A native call already in progress always finishes. */
internal class EqPump(
    private val engine: MediaEqEngine,
    private val dispatch: (() -> Unit) -> Unit = { action -> worker.launch { action() } },
    private val result: (Int, Boolean) -> Unit,
) {
    private var pending: EqRequest? = null
    private var scheduled = false
    private var stopped = false

    @Synchronized fun submit(request: EqRequest, stop: Boolean = false) {
        if (stopped) return
        stopped = stop
        pending = if (stop) request.copy(sessions = emptyMap()) else request
        if (scheduled) return
        scheduled = true
        dispatch {
            while (true) {
                val next = synchronized(this) {
                    pending.also { pending = null; if (it == null) scheduled = false }
                } ?: break
                val active = engine.reconcile(next)
                synchronized(this) {
                    if (pending == null && !stopped) result(active, next.sessions.isNotEmpty())
                }
            }
        }
    }

    private companion object {
        val worker by lazy { CoroutineScope(Dispatchers.IO.limitedParallelism(1)) }
    }
}
