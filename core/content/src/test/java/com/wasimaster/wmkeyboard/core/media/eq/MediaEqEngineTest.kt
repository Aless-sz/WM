package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaEqEngineTest {
    private val events = mutableListOf<String>()
    private val engine = MediaEqEngine { id, count ->
        events += "open $id $count"
        object : EqEffect {
            override fun apply(bands: List<MediaEqBand>, preamp: Float) { events += "write $id $preamp" }
            override fun release() { events += "close $id" }
        }
    }
    private val playing = EqRequest(mapOf(94 to 1L), MediaEqProfile.flat, 0f)

    @Test fun trackRefreshPausePlayAndSliderDoNotRecreateKnownSession() {
        val sessions = MediaEqSessions()
        val sink = object : MediaEqSessions.Output {
            override fun open(id: Int) { engine.reconcile(playing) }
            override fun close(id: Int) { engine.release() }
        }
        sessions.open(94, "local", true)
        sessions.start(sink)
        repeat(50) {
            sessions.hint(94, "local")
            sessions.removeHint(94, "local")
            sessions.open(94, "local", true)
            engine.reconcile(playing.copy(preamp = -2f))
        }
        assertEquals(1, events.count { it.startsWith("open") })
        assertEquals(0, events.count { it.startsWith("close") })
        sessions.stop(sink)
        assertEquals("close 94", events.last())
        sessions.start(sink)
        assertEquals(2, events.count { it.startsWith("open") })
    }

    @Test fun realCloseOpenReusingAnIdAndTopologyChangeReplaceExactlyOnce() {
        engine.reconcile(playing)
        val reopened = playing.copy(sessions = mapOf(94 to 2L))
        engine.reconcile(reopened)
        engine.reconcile(reopened.copy(bands = playing.bands + MediaEqBand(12000, 0)))
        assertEquals(listOf("open 94 3", "close 94", "open 94 3", "close 94", "open 94 4"),
            events.filterNot { it.startsWith("write") })
    }

    @Test fun burstAndPendingStopCannotReviveAnEffect() {
        val queue = mutableListOf<() -> Unit>()
        val observed = mutableListOf<Int>()
        val pump = EqPump(engine, { queue += it }) { observed += it.attachedCount }
        repeat(101) { pump.submit(playing.copy(preamp = -(it / 10f))) }
        assertEquals(1, queue.size)
        queue.removeAt(0)()
        assertEquals(listOf("open 94 3", "write 94 -10.0"), events)
        pump.submit(playing)
        pump.stop()
        pump.submit(playing)
        queue.single()()
        assertEquals("close 94", events.last())
        assertEquals(3, events.size)
        assertEquals(listOf(1), observed)
    }

    @Test fun unsupportedDeviceDoesNotRetryEverySampleOrBlockAnotherPlayer() {
        var failed = 0
        var released = 0
        val test = MediaEqEngine { id, _ ->
            object : EqEffect {
                override fun apply(bands: List<MediaEqBand>, preamp: Float) {
                    if (id == 94) { failed++; error("unsupported") }
                }
                override fun release() { released++ }
            }
        }
        val both = playing.copy(sessions = mapOf(94 to 1L, 95 to 2L))
        repeat(80) { assertEquals(EqResult(1), test.reconcile(both)) }
        assertEquals(1, failed)
        assertEquals(1, released)
        test.release()
        assertEquals(2, released)
        assertEquals(EqResult(0, global = true), test.reconcile(playing))
        assertEquals(2, failed)
    }

    @Test fun automaticCompensationAndManualTrimWriteGainOnlyWhenNeeded() {
        val gains = mutableListOf<Float>()
        var writes = 0
        val writer = MediaEqWriter({ gains += it }, { _, _ -> writes++ })
        val bands = MediaEqProfile.preset(MediaEqPreset.BASS)
        writer.applyBands(bands)
        writer.applyBands(bands, -4f)
        writer.applyBands(bands, -4f)
        writer.applyBands(bands, 0f)
        assertEquals(listOf(-3f, -7f, -3f), gains)
        assertEquals(3, writes)
    }

    @Test fun oneQueryPerBurstAndOneFollowUpForChangesDuringRead() {
        val gate = EqRefreshGate()
        assertTrue(gate.signal())
        repeat(99) { assertFalse(gate.signal()) }
        gate.begin()
        assertFalse(gate.finish())
        assertTrue(gate.signal())
        gate.begin()
        repeat(30) { assertFalse(gate.signal()) }
        assertTrue(gate.finish())
        gate.begin()
        assertFalse(gate.finish())
    }

    private val noSession = playing.copy(sessions = emptyMap())

    @Test fun globalIsNeverCountedAsAPlayerAndChangesRoutesWithoutOverlap() {
        val mix = engine.reconcile(noSession)
        assertEquals(0, mix.attachedCount)
        assertEquals(MediaEqStatus.GLOBAL_REQUESTED, mix.status)
        repeat(50) { engine.reconcile(noSession.copy(preamp = -2f)) }
        assertEquals("write 0 -2.0", events.last())
        assertEquals(MediaEqStatus.ATTACHED, engine.reconcile(playing).status)
        assertEquals(EqResult(2), engine.reconcile(playing.copy(sessions = mapOf(94 to 1L, 95 to 2L))))
        assertEquals(mix, engine.reconcile(noSession))
        engine.release()
        assertEquals(listOf("open 0 3", "close 0", "open 94 3", "open 95 3", "close 94", "close 95",
            "open 0 3", "close 0"), events.filterNot { it.startsWith("write") })
    }

    @Test fun rejectedPlayerFallsBackOnceAndDoesNotBounceOnEveryEdit() {
        val attempts = mutableListOf<Int>()
        val test = MediaEqEngine { id, _ ->
            attempts += id
            if (id == 94) throw IllegalStateException()
            object : EqEffect {
                override fun apply(bands: List<MediaEqBand>, preamp: Float) = Unit
                override fun release() { events += "close $id" }
            }
        }
        repeat(80) {
            assertEquals(EqResult(0, global = true), test.reconcile(playing.copy(preamp = -it / 10f)))
        }
        assertEquals(listOf(94, 0), attempts)
        assertTrue(events.isEmpty())
        assertEquals(EqResult(1), test.reconcile(playing.copy(sessions = mapOf(94 to 1L, 95 to 2L))))
        assertEquals(listOf("close 0"), events)
        assertEquals(listOf(94, 0, 95), attempts)
    }

    @Test fun deniedMixReportsUnavailableAndRetriesOnlyOnTopologyChangeOrRestart() {
        val attempts = mutableListOf<Int>()
        val test = MediaEqEngine { id, _ ->
            attempts += id
            if (id == 0) throw SecurityException()
            throw UnsupportedOperationException()
        }
        repeat(50) {
            assertEquals(MediaEqStatus.EFFECT_UNAVAILABLE, test.reconcile(noSession.copy(preamp = -it / 10f)).status)
        }
        assertEquals(listOf(0), attempts)
        assertEquals(EqResult(0), test.reconcile(playing))
        assertEquals(EqResult(0), test.reconcile(playing.copy(bands = playing.bands + MediaEqBand(12000, 0))))
        assertEquals(listOf(0, 94, 94, 0), attempts)
        test.release()
        assertEquals(EqResult(0), test.reconcile(noSession))
        assertEquals(listOf(0, 94, 94, 0, 0), attempts)
    }

    @Test fun routeConnectionChangeRetriesFailedEffectsWithoutRecreatingHealthyOnes() {
        val attempts = mutableListOf<Int>()
        var available = false
        val test = MediaEqEngine { id, _ ->
            attempts += id
            if (!available && id == 94) error("unsupported")
            object : EqEffect {
                override fun apply(bands: List<MediaEqBand>, preamp: Float) = Unit
                override fun release() { events += "close $id" }
            }
        }
        repeat(10) { assertEquals(EqResult(0, global = true), test.reconcile(playing)) }
        available = true
        val changed = playing.copy(routeGeneration = 1)
        assertEquals(EqResult(1), test.reconcile(changed))
        repeat(10) { assertEquals(EqResult(1), test.reconcile(changed.copy(routeGeneration = 2))) }
        assertEquals(listOf(94, 0, 94), attempts)
        assertEquals(listOf("close 0"), events)
    }

    @Test fun globalEnableFailureReleasesHandleAndDoesNotDisableNextMusicSession() {
        val test = MediaEqEngine { id, _ ->
            object : EqEffect {
                override fun apply(bands: List<MediaEqBand>, preamp: Float) { check(id > 0) }
                override fun release() { events += "close $id" }
            }
        }
        repeat(50) { assertEquals(EqResult(0), test.reconcile(noSession)) }
        assertEquals(listOf("close 0"), events)
        assertEquals(EqResult(1), test.reconcile(playing))
        test.release()
        assertEquals(listOf("close 0", "close 94"), events)
    }

    @Test fun stopReleasesMixWithoutReopeningOnLateSignalsOrQueuedSessionChanges() {
        val queue = mutableListOf<() -> Unit>()
        val observed = mutableListOf<EqResult>()
        val pump = EqPump(engine, { queue += it }) { observed += it }
        pump.submit(noSession)
        queue.removeAt(0)()
        pump.submit(playing)
        pump.stop()
        pump.stop()
        pump.submit(noSession)
        queue.single()()
        assertEquals(listOf("open 0 3", "write 0 0.0", "close 0"), events)
        assertEquals(listOf(EqResult(0, global = true)), observed)
    }

    @Test fun pausedMusicAnnouncementCannotHidePlayingVideoAndResumesWithoutNewOpen() {
        val ledger = MediaEqSessions()
        val targets = EqSessionTargets(ledger) { engine.reconcile(playing.copy(sessions = it)) }
        ledger.open(94, "music", true)
        ledger.start(targets)
        assertTrue(events.isEmpty())
        repeat(80) { targets.update(setOf("music"), null) }
        repeat(80) { targets.update(setOf("video"), null) }
        repeat(80) { targets.update(setOf("otherVideo"), null) }
        repeat(80) { targets.update(setOf("video", "music"), null) }
        targets.stop()
        engine.release()
        assertEquals(listOf("open 94 3", "write 94 0.0", "close 94", "open 0 3", "write 0 0.0", "close 0",
            "open 94 3", "write 94 0.0", "close 94"), events)
    }

    @Test fun controllerHintsAreSwappedAtomicallyAndUnknownPlayersKeepExplicitSessions() {
        val ledger = MediaEqSessions()
        val observed = mutableListOf<Set<Int>>()
        val targets = EqSessionTargets(ledger) { observed += it.keys }
        ledger.start(targets)
        targets.update(setOf("music"), 94 to "music")
        targets.update(setOf("music"), 95 to "music")
        ledger.open(95, "music", true)
        targets.update(emptySet(), null)
        targets.ready()
        targets.stop()
        assertEquals(listOf(setOf(94), setOf(95)), observed)
    }

    @Test fun absentControllerReadDoesNotBlockTheMixOrReviveItAfterStop() {
        val ledger = MediaEqSessions()
        val observed = mutableListOf<Set<Int>>()
        val targets = EqSessionTargets(ledger) { observed += it.keys }
        ledger.start(targets)
        repeat(20) { targets.ready() }
        ledger.open(94, "music", true)
        targets.stop()
        ledger.close(94, "music")
        assertEquals(listOf(emptySet(), setOf(94)), observed)
    }
}
