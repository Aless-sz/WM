package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaEqRouteTest {
    private val events = mutableListOf<String>()
    private val request = EqRequest(mapOf(19 to 1L), MediaEqProfile.flat, 0f)

    private fun handle(id: String, fail: Boolean = false): EqEffect {
        events += "+$id"
        return object : EqEffect {
            override fun apply(bands: List<MediaEqBand>, preamp: Float) { check(!fail) }
            override fun release() { events += "-$id" }
        }
    }

    @Test fun selectedSessionsNeverSpillIntoTheMixOrAnotherApp() {
        val ledger = MediaEqSessions()
        var visible = emptyMap<Int, Long>()
        val targets = EqSessionTargets(ledger) { visible = it }
        ledger.start(targets)
        val engine = MediaEqEngine { id, _ -> handle(id.toString()) }
        val selected = EqAppFilter(true, setOf("music"))
        fun sync(filter: EqAppFilter = selected) = engine.reconcile(
            request.copy(route = EqRoute.SESSION, sessions = filter.select(visible, ledger)),
        )
        ledger.open(19, "music", true)
        ledger.open(42, "video", true)
        ledger.open(90, "game", false)
        targets.update(setOf("music", "video", "game"), null)
        repeat(30) { assertEquals(1, sync().attachedCount) }
        assertEquals(listOf("+19"), events)
        assertEquals(MediaEqStatus.WAITING, sync(EqAppFilter(true)).status)
        assertEquals(listOf("+19", "-19"), events)
        assertEquals(2, sync(EqAppFilter()).attachedCount)
        sync()
        ledger.close(19, "music")
        ledger.open(19, "video", true)
        targets.update(emptySet(), null)
        assertEquals(MediaEqStatus.WAITING, sync().status)
        assertEquals(setOf("video"), ledger.announced.value)
        targets.update(setOf("unknown"), null)
        assertEquals(MediaEqStatus.WAITING, sync().status)
        assertEquals(listOf("+19", "-19", "+19", "+42", "-42", "-19"), events)
        targets.stop()
        engine.release()
    }

    @Test fun selectedHintTakesPriorityWithoutBlockingDiscovery() {
        val playing = listOf("a", "b").map { it to MediaEqPlaybackSignal.PLAYING }
        fun pick(apps: Set<String>) = preferredPlayingEqHint(playing, EqAppFilter(true, apps)) {
            (if (it == "a") 30 else 31) to it
        }?.first
        assertEquals("b", pick(setOf("b")))
        assertEquals("a", pick(emptySet()))
        assertEquals("a", pick(setOf("notAvailable")))
    }

    @Test fun globalWithoutSessionSurvivesPlayerChurnAndOutputChanges() {
        val engine = MediaEqEngine { id, _ -> handle(id.toString()) }
        val mix = request.copy(route = EqRoute.GLOBAL, sessions = emptyMap())
        for (step in 0..30) {
            val sessions = if (step % 2 == 0) emptyMap() else mapOf(step to 1L)
            val result = engine.reconcile(mix.copy(sessions = sessions, routeGeneration = step / 10L))
            assertEquals(0, result.attachedCount)
            assertEquals(MediaEqStatus.GLOBAL_REQUESTED, result.status)
        }
        engine.release()
        assertEquals(listOf("+0", "-0"), events)
    }

    @Test fun switchesNeverStackOrRestartHealthyPlayer() {
        val engine = MediaEqEngine { id, _ -> handle(id.toString()) }
        engine.reconcile(request)
        engine.reconcile(request.copy(route = EqRoute.SESSION))
        val mix = request.copy(route = EqRoute.GLOBAL)
        repeat(20) { assertEquals(MediaEqStatus.GLOBAL_REQUESTED, engine.reconcile(mix).status) }
        engine.reconcile(request)
        engine.release()
        assertEquals(listOf("+19", "-19", "+0", "-0", "+19", "-19"), events)
    }

    @Test fun directOnlyWaitsAndRejectsMixEvenAfterAnAutoRequest() {
        val engine = MediaEqEngine { id, _ -> handle(id.toString()) }
        val absent = request.copy(sessions = emptyMap())
        engine.reconcile(absent)
        repeat(20) { assertEquals(MediaEqStatus.WAITING, engine.reconcile(absent.copy(route = EqRoute.SESSION)).status) }
        assertEquals(listOf("+0", "-0"), events)
    }

    @Test fun fixedFallbackIsExplicitAndReleasesBeforeReconnect() {
        val engine = MediaEqEngine({ handle("fixed") }) { id, _ -> handle(id.toString(), fail = id == 0) }
        assertEquals(MediaEqStatus.EFFECT_UNAVAILABLE, engine.reconcile(request.copy(sessions = emptyMap())).status)
        repeat(50) {
            val result = engine.reconcile(request.copy(route = EqRoute.GLOBAL, preamp = -it / 10f))
            assertEquals(0, result.attachedCount)
            assertEquals(MediaEqStatus.GLOBAL_FIXED, result.status)
        }
        assertEquals(MediaEqStatus.ATTACHED, engine.reconcile(request).status)
        assertEquals(listOf("+0", "-0", "+0", "-0", "+fixed", "-fixed", "+19"), events)
    }

    @Test fun rejectedEnginesWaitForDeviceChange() {
        val engine = MediaEqEngine({ handle("fixed", true) }) { _, _ -> handle("mix", true) }
        val global = request.copy(route = EqRoute.GLOBAL)
        repeat(40) { assertEquals(MediaEqStatus.GLOBAL_FAILED, engine.reconcile(global.copy(preamp = -it / 2f)).status) }
        assertEquals(4, events.size)
        engine.reconcile(global.copy(routeGeneration = 1))
        engine.release()
        assertEquals(List(2) { listOf("+mix", "-mix", "+fixed", "-fixed") }.flatten(), events)
    }

    @Test fun fixedBandsRespectFrequencyUnitsHeadroomAndDeviceRange() {
        val bands = listOf(MediaEqBand(160, 3), MediaEqBand(1800, -4), MediaEqBand(8000, 1))
        val centres = intArrayOf(60000, 160000, 160001, 1800000, 14000000)
        val result = fixedLevels(centres, -600, 600, bands, -1f)
        assertEquals(listOf(-100, -100, -600, -600, -300), result.map { it.toInt() })
        assertTrue(runCatching { fixedLevels(intArrayOf(0), -600, 600, bands, 0f) }.isFailure)
    }
}
