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
        check(effect.hasControl())
        writer.applyBands(bands, preamp)
        if (!enabled) {
            check(effect.setEnabled(true) == AudioEffect.SUCCESS)
            enabled = true
            check(effect.enabled && effect.hasControl())
        }
    }

    override fun release() {
        runCatching { if (enabled) effect.setEnabled(false) }
        effect.release()
    }
}

internal enum class EqRoute { AUTO, SESSION, GLOBAL }

/** The generation distinguishes CLOSE + OPEN reusing an ID from duplicate notifications. */
internal data class EqRequest(
    val sessions: Map<Int, Long>,
    val bands: List<MediaEqBand>,
    val preamp: Float,
    val routeGeneration: Long = 0L,
    val route: EqRoute = EqRoute.AUTO,
)

/** Zero is Android's legacy output mix, never an ID supplied by a player. */
private const val OUTPUT_MIX = 0

internal data class EqResult(
    val attachedCount: Int,
    val global: Boolean = false,
    val fixed: Boolean = false,
    val route: EqRoute = EqRoute.AUTO,
) {
    val status: MediaEqStatus get() = when {
        attachedCount > 0 -> MediaEqStatus.ATTACHED
        fixed -> MediaEqStatus.GLOBAL_FIXED
        route == EqRoute.SESSION -> MediaEqStatus.WAITING
        global -> MediaEqStatus.GLOBAL_REQUESTED
        route == EqRoute.GLOBAL -> MediaEqStatus.GLOBAL_FAILED
        else -> MediaEqStatus.EFFECT_UNAVAILABLE
    }
}

/** Confined to a single worker. Native handles never escape to Compose or the main thread. */
internal class MediaEqEngine(
    private val createFixed: () -> EqEffect = ::FixedMixEffect,
    private val create: (Int, Int) -> EqEffect,
) {
    private var route = EqRoute.AUTO
    private var fixed: EqEffect? = null
    private var fixedRejected = false

    private fun releaseFixed() {
        fixed?.let {
            runCatching { it.release() }
            EqTrace.event(EqTrace.Event.GLOBAL_RELEASE)
        }
        fixed = null
    }

    private fun tryFixed(next: EqRequest) {
        if (fixedRejected) return
        try {
            val effect = fixed ?: createFixed().also {
                fixed = it
                EqTrace.event(EqTrace.Event.FIXED_CREATE)
            }
            effect.apply(next.bands, next.preamp)
        } catch (failure: RuntimeException) {
            EqTrace.failure(EqTrace.Event.FIXED_ERROR, fixed == null, failure)
            releaseFixed()
            fixedRejected = true
        }
    }

    private class Slot(val generation: Long, val count: Int, val effect: EqEffect)
    private val slots = mutableMapOf<Int, Slot>()
    private val rejected = mutableMapOf<Int, Pair<Long, Int>>()
    private var routeGeneration = 0L

    private fun dispose(id: Int) {
        val slot = slots.remove(id) ?: return
        runCatching { slot.effect.release() }
        EqTrace.event(if (id == OUTPUT_MIX) EqTrace.Event.GLOBAL_RELEASE else EqTrace.Event.RELEASE)
    }

    fun release() {
        releaseFixed()
        fixedRejected = false
        slots.keys.toList().forEach(::dispose)
        rejected.clear()
    }

    private fun apply(id: Int, generation: Long, next: EqRequest) {
        val count = next.bands.size
        // A rejected topology must not cause native construction on every slider sample.
        if (rejected[id] == (generation to count)) return
        rejected.remove(id)
        // An untried player always has priority. Tear down the mix BEFORE enabling
        // any player effect. Keep the mix intact for already rejected players.
        if (id != OUTPUT_MIX) dispose(OUTPUT_MIX)
        try {
            val slot = slots.getOrPut(id) {
                Slot(generation, count, create(id, count)).also {
                    EqTrace.event(if (id == OUTPUT_MIX) EqTrace.Event.GLOBAL_CREATE else EqTrace.Event.CREATE)
                }
            }
            slot.effect.apply(next.bands, next.preamp)
        } catch (failure: RuntimeException) {
            val event = if (id == OUTPUT_MIX) EqTrace.Event.GLOBAL_ERROR else EqTrace.Event.ERROR
            EqTrace.failure(event, id !in slots, failure)
            dispose(id)
            rejected[id] = generation to count
        }
    }

    fun reconcile(next: EqRequest): EqResult {
        if (route != next.route) {
            route = next.route
            releaseFixed()
            fixedRejected = false
            rejected.clear()
        }
        if (routeGeneration != next.routeGeneration) {
            fixedRejected = false
            routeGeneration = next.routeGeneration
            rejected.clear()
        }
        val sessions = if (route == EqRoute.GLOBAL) emptyMap() else next.sessions
        if (route == EqRoute.SESSION) dispose(OUTPUT_MIX)
        val count = next.bands.size
        slots.keys.toList().forEach { id ->
            val slot = slots.getValue(id)
            if (slot.count != count || (id != OUTPUT_MIX && sessions[id] != slot.generation)) dispose(id)
        }
        rejected.keys.removeAll { it != OUTPUT_MIX && it !in sessions }
        for ((id, generation) in sessions) {
            if (id > 0) apply(id, generation, next)
        }
        if (slots.isNotEmpty() && OUTPUT_MIX !in slots) {
            rejected.remove(OUTPUT_MIX)
            return EqResult(slots.size)
        }
        if (route == EqRoute.SESSION) return EqResult(0, route = route)
        // Deprecated on Android. Success only acknowledges a request, never the
        // audible route. Do not count it as an identified music session.
        if (fixed == null) apply(OUTPUT_MIX, 0L, next)
        if (route == EqRoute.GLOBAL && OUTPUT_MIX !in slots) tryFixed(next)
        return EqResult(0, global = OUTPUT_MIX in slots || fixed != null, fixed = fixed != null, route = route)
    }
}

/** All service generations share a FIFO lane so teardown precedes a rapid off/on.
 * Conflate pending drag samples. A native call already in progress always finishes. */
internal class EqPump(
    private val engine: MediaEqEngine,
    private val dispatch: (() -> Unit) -> Unit = { action -> worker.launch { action() } },
    private val result: (EqResult) -> Unit,
) {
    private var pending: EqRequest? = null
    private var scheduled = false
    private var stopped = false

    fun submit(request: EqRequest) = schedule(request)
    fun stop() = schedule(null)

    @Synchronized private fun schedule(request: EqRequest?) {
        if (stopped) return
        stopped = request == null
        pending = request
        if (scheduled) return
        scheduled = true
        dispatch {
            while (true) {
                val next = synchronized(this) {
                    if (pending == null && !stopped) {
                        scheduled = false
                        return@dispatch
                    }
                    pending.also { pending = null }
                }
                if (next == null) {
                    engine.release()
                    break
                }
                val active = engine.reconcile(next)
                synchronized(this) {
                    if (pending == null && !stopped) result(active)
                }
            }
        }
    }

    private companion object {
        val worker by lazy { CoroutineScope(Dispatchers.IO.limitedParallelism(1)) }
    }
}
