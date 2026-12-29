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
            override fun close(id: Int) { engine.reconcile(playing.copy(sessions = emptyMap())) }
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
        val pump = EqPump(engine, { queue += it }) { count, _ -> observed += count }
        repeat(101) { pump.submit(playing.copy(preamp = -(it / 10f))) }
        assertEquals(1, queue.size)
        queue.removeAt(0)()
        assertEquals(listOf("open 94 3", "write 94 -10.0"), events)
        pump.submit(playing)
        pump.submit(playing, stop = true)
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
        repeat(80) { assertEquals(1, test.reconcile(both)) }
        assertEquals(1, failed)
        assertEquals(1, released)
        assertEquals(0, test.reconcile(playing.copy(sessions = emptyMap())))
        assertEquals(2, released)
        assertEquals(0, test.reconcile(playing))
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
}
