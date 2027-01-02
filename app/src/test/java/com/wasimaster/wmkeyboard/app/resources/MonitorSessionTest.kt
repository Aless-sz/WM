package com.wasimaster.wmkeyboard.app.resources

import android.app.Application
import android.content.Context
import android.os.Looper
import android.view.MotionEvent
import java.util.concurrent.TimeUnit
import org.robolectric.Shadows.shadowOf
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowSettings

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class MonitorSessionTest {
    private val context: Context get() = RuntimeEnvironment.getApplication()
    private val ram = Gauge.RAM
    private val cpu = Gauge.CPU_TEMP
    private val start = Badge.defaultFor(ram)
    private val session = MonitorSession

    @Before fun setUp() {
        ShadowSettings.setCanDrawOverlays(true)
        session.reset(context)
    }

    @After fun tearDown() {
        session.reset(context)
        ShadowSettings.setCanDrawOverlays(false)
    }

    @Test fun stableTextSkipsRepaintButAlertsAndOpenHistoryStillRefresh() {
        val badge = MonitorBadge(context, Gauge.GPU_TEMP)
        val config = Badge(style = DisplayStyle.VALUE, warning = 45)
        val shadow = shadowOf(badge)
        var points = emptyList<Reading>()
        fun paint(v: Double, style: DisplayStyle = DisplayStyle.VALUE): Boolean {
            points = points.appendReading(Reading(points.size.toLong(), v))
            shadow.clearWasInvalidated()
            badge.render(config.copy(style = style), android.graphics.Color.WHITE, points)
            return shadow.wasInvalidated()
        }
        assertTrue(paint(44.8))
        assertFalse(paint(44.9))
        val before = badge.contentDescription
        assertTrue(paint(45.0))
        assertNotEquals(before, badge.contentDescription)
        assertFalse(paint(45.1))
        badge.reveal = 1f
        assertTrue(paint(45.1))
        badge.reveal = 0f
        for (style in listOf(DisplayStyle.LINE, DisplayStyle.ARC)) {
            paint(45.1, style)
            assertTrue(paint(45.1, style))
        }
    }

    @Test fun stickyRestartRecoversOnlyCommittedBadgesAfterLongLock() {
        val saved = start.copy(x = .8f, y = .6f, size = 80)
        session.save(context, ram, saved, true)
        session.save(context, cpu, Badge.defaultFor(cpu), false)
        shadowOf(Looper.getMainLooper()).idleFor(2, TimeUnit.HOURS)
        session.active.value = emptyMap()
        session.shown.value = emptyMap()
        session.recover(context)
        assertEquals(mapOf(ram to session.load(context, ram)), session.shown.value)
        assertEquals(80, session.shown.value[ram]?.size)
        session.hideAll()
        session.hidden.value = emptySet()
        session.recover(context)
        assertTrue(session.shown.value.isEmpty())
        session.save(context, ram, saved, true)
        session.stopAll()
        session.recover(context)
        assertTrue(session.shown.value.isEmpty())
        session.save(context, ram, saved, true)
        session.active.value = emptyMap()
        session.shown.value = emptyMap()
        ShadowSettings.setCanDrawOverlays(false)
        session.recover(context)
        assertTrue(session.shown.value.isEmpty())
    }

    @Test fun ramAndAvailableShareTheSameReadingAndExpireTogether() {
        val service = checkNotNull(context.getSystemService(android.app.ActivityManager::class.java))
        val info = android.app.ActivityManager.MemoryInfo().apply {
            totalMem = 15L shl 30
            availMem = 6L shl 30
        }
        shadowOf(service).setMemoryInfo(info)
        val sampler = MonitorSampler(context)
        val due = mapOf(Gauge.RAM to Badge(), Gauge.AVAILABLE to Badge())
        val first = sampler.sample(due)
        assertEquals(60.0, first[Gauge.RAM])
        assertEquals(6.0, first[Gauge.AVAILABLE])
        info.availMem = 3L shl 30
        shadowOf(service).setMemoryInfo(info)
        assertEquals(first, sampler.sample(due))
        shadowOf(Looper.getMainLooper()).idleFor(500, TimeUnit.MILLISECONDS)
        val next = sampler.sample(due)
        assertEquals(80.0, next[Gauge.RAM])
        assertEquals(3.0, next[Gauge.AVAILABLE])
    }

    @Test fun liveChangesAndSaveKeepTheLastDragEvenWithOldEditorCoordinates() {
        session.save(context, ram, start, true)
        session.save(context, cpu, Badge.defaultFor(cpu), true)
        val draft = BadgeDraft(ram, start, true)
        session.begin(draft)
        val style = start.copy(size = 80, shape = BadgeShape.PILL)
        session.preview(context, draft, style, true)
        session.move(context, ram, .82f, .36f)
        session.move(context, ram, .74f, .22f)
        val recolored = style.copy(tint = -123, opacity = 50)
        session.preview(context, draft, recolored, true)
        val expected = recolored.copy(x = 1f, y = .22f)
        assertEquals(expected, session.shown.value[ram])
        assertEquals(start, session.active.value[ram])
        assertEquals(start, session.load(context, ram))
        session.commit(context, draft, recolored, true)
        session.cancel(context, draft) // sheet disposal after Save
        assertEquals(expected, session.load(context, ram))
        assertEquals(expected, session.shown.value[ram])
        assertEquals(expected, session.active.value[ram])
        assertEquals(Badge.defaultFor(cpu), session.shown.value[cpu])
    }

    @Test fun cancelRestoresOriginalAndDoesNotRollBackAnotherGauge() {
        val original = start.copy(x = 1f, y = .9f)
        session.save(context, ram, original, true)
        session.save(context, cpu, Badge.defaultFor(cpu), true)
        val draft = BadgeDraft(ram, original, true)
        session.begin(draft)
        session.preview(context, draft, original.copy(opacity = 40), true)
        session.move(context, ram, .2f, .6f)
        session.move(context, cpu, .85f, .3f)
        assertEquals(0f, session.shown.value[ram]?.x)
        session.cancel(context, draft)
        assertEquals(original, session.shown.value[ram])
        assertEquals(original, session.load(context, ram))
        assertEquals(Badge.defaultFor(cpu).copy(x = 1f, y = .3f), session.shown.value[cpu])
    }

    @Test fun previewCanShowAnInactiveGaugeOrHideAnActiveOneTemporarily() {
        val draft = BadgeDraft(ram, start, false)
        session.begin(draft)
        session.preview(context, draft, start, true)
        assertTrue(session.active.value.isEmpty())
        assertEquals(start, session.shown.value[ram])
        session.cancel(context, draft)
        assertTrue(session.shown.value.isEmpty())

        session.save(context, ram, start, true)
        session.begin(draft)
        session.preview(context, draft, start, false)
        assertTrue(session.shown.value.isEmpty())
        session.cancel(context, draft)
        assertEquals(start, session.shown.value[ram])
    }

    @Test fun hideAndRestoreUseOnlyCommittedGaugesAndInvalidateOldPreviews() {
        session.save(context, ram, start, true)
        val draft = BadgeDraft(cpu, Badge.defaultFor(cpu), false)
        session.begin(draft)
        session.preview(context, draft, draft.badge, true)
        session.hideAll()
        assertTrue(session.shown.value.isEmpty())
        assertEquals(setOf(ram), session.hidden.value)
        session.preview(context, draft, draft.badge, true)
        session.commit(context, draft, draft.badge, true)
        assertTrue(session.shown.value.isEmpty())
        session.restore(context)
        assertEquals(mapOf(ram to start), session.shown.value)
        assertTrue(session.hidden.value.isEmpty())
        session.hideAll()
        session.stopAll()
        session.restore(context)
        assertTrue(session.shown.value.isEmpty())
    }

    @Test fun deniedRestoreCanBeRetriedButExplicitActivationReplacesHiddenSet() {
        session.save(context, ram, start, true)
        session.hideAll()
        ShadowSettings.setCanDrawOverlays(false)
        session.restore(context)
        assertTrue(session.shown.value.isEmpty())
        assertEquals(setOf(ram), session.hidden.value)
        ShadowSettings.setCanDrawOverlays(true)
        session.save(context, cpu, Badge.defaultFor(cpu), true)
        assertTrue(session.hidden.value.isEmpty())
        assertEquals(setOf(cpu), session.shown.value.keys)
    }

    @Test fun canceledCorePreviewDoesNotMixReadings() {
        val metric = Gauge.CORE
        val initial = Badge.defaultFor(metric)
        session.save(context, metric, initial, true)
        val original = listOf(Reading(10, 44.0))
        session.history.value = mapOf(metric to original)
        val draft = BadgeDraft(metric, initial, true)
        session.begin(draft)
        session.preview(context, draft, initial.copy(core = 3), true)
        assertNull(session.history.value[metric])
        session.history.value = mapOf(metric to listOf(Reading(20, 50.0)))
        session.cancel(context, draft)
        assertEquals(original, session.history.value[metric])
        assertEquals(initial, session.shown.value[metric])
    }

    @Test fun onlyReleasingADragCommitsCoordinates() {
        val badge = MonitorBadge(context, ram)
        val held = mutableListOf<Boolean>()
        badge.holdDock = { held.add(it) }
        var releases = 0
        var cancels = 0
        badge.move = { _, _, done -> if (done) releases++ }
        badge.cancelMove = { cancels++ }
        fun touch(action: Int, x: Float) {
            val event = MotionEvent.obtain(0, 0, action, x, 0f, 0)
            try { badge.onTouchEvent(event) } finally { event.recycle() }
        }
        touch(MotionEvent.ACTION_DOWN, 0f)
        touch(MotionEvent.ACTION_UP, 0f)
        assertEquals(listOf(true, false), held)
        held.clear()
        touch(MotionEvent.ACTION_DOWN, 0f)
        touch(MotionEvent.ACTION_CANCEL, 0f)
        assertEquals(listOf(true, false), held)
        touch(MotionEvent.ACTION_DOWN, 0f)
        touch(MotionEvent.ACTION_MOVE, 300f)
        touch(MotionEvent.ACTION_CANCEL, 300f)
        assertEquals(0, releases)
        assertEquals(1, cancels)
        touch(MotionEvent.ACTION_DOWN, 0f)
        touch(MotionEvent.ACTION_MOVE, 300f)
        assertEquals(0, releases)
        touch(MotionEvent.ACTION_UP, 300f)
        assertEquals(1, releases)
    }

    @Test fun historyUsesTapsOnlyAndNeverInterceptsPassThrough() {
        val badge = MonitorBadge(context, ram)
        var taps = 0
        badge.setOnClickListener { taps++ }
        badge.move = { _, _, _ -> }
        fun touch(action: Int, x: Float = 0f) {
            val event = MotionEvent.obtain(0, 0, action, x, 0f, 0)
            try { badge.onTouchEvent(event) } finally { event.recycle() }
        }
        touch(MotionEvent.ACTION_DOWN)
        touch(MotionEvent.ACTION_UP)
        assertEquals(1, taps)
        touch(MotionEvent.ACTION_DOWN)
        touch(MotionEvent.ACTION_MOVE, 300f)
        touch(MotionEvent.ACTION_UP, 300f)
        touch(MotionEvent.ACTION_DOWN)
        touch(MotionEvent.ACTION_CANCEL)
        badge.render(start.copy(pass = true), 0, emptyList())
        touch(MotionEvent.ACTION_DOWN)
        touch(MotionEvent.ACTION_UP)
        assertEquals(1, taps)
    }

    @Test fun delayedKeyguardDismissalRestoresBothBubblesWithoutChangingTheirPositions() {
        session.save(context, ram, start, true)
        session.save(context, cpu, start.copy(x = 1f, y = .85f), true)
        val before = session.shown.value
        var ready = false
        var windows = before
        val gate = MonitorWakeGate({ ready }) { windows = if (it) session.shown.value else emptyMap() }
        val clock = shadowOf(Looper.getMainLooper())
        repeat(3) {
            ready = false
            gate.sleep()
            assertTrue(windows.isEmpty())
            gate.wake()
            gate.wake()
            clock.idleFor(350, TimeUnit.MILLISECONDS)
            assertTrue(windows.isEmpty())
            ready = true
            clock.idleFor(400, TimeUnit.MILLISECONDS)
            assertEquals(before, windows)
            assertEquals(before, session.active.value)
        }
        gate.sleep()
    }

    @Test fun lockingAgainCancelsRetriesAndLongLocksDoNotPollForever() {
        var checks = 0
        var shown = true
        val gate = MonitorWakeGate({ checks++; false }) { shown = it }
        val clock = shadowOf(Looper.getMainLooper())
        gate.wake()
        gate.sleep()
        clock.idleFor(10, TimeUnit.SECONDS)
        assertEquals(1, checks)
        assertFalse(shown)
        gate.wake()
        clock.idleFor(10, TimeUnit.SECONDS)
        assertEquals(8, checks)
        clock.idleFor(60, TimeUnit.SECONDS)
        assertEquals(8, checks)
        assertFalse(shown)
    }

    @Test fun overnightLockDoesNotPollOrRestoreDisabledIndicators() {
        session.save(context, ram, start, true)
        session.save(context, cpu, start.copy(x = 1f), true)
        session.save(context, cpu, start.copy(x = 1f), false)
        val expected = mapOf(ram to start)
        var checks = 0
        var ready = true
        var windows = expected
        val gate = MonitorWakeGate({ checks++; ready }) { windows = if (it) session.shown.value else emptyMap() }
        val clock = shadowOf(Looper.getMainLooper())
        gate.sleep()
        ready = false
        clock.idleFor(8, TimeUnit.HOURS)
        assertEquals(0, checks)
        assertTrue(windows.isEmpty())
        gate.wake() // Screen on with keyguard still present.
        clock.idleFor(1, TimeUnit.MINUTES)
        assertEquals(7, checks)
        assertTrue(windows.isEmpty())
        gate.wake() // USER_PRESENT arrives before the animation finishes.
        clock.idleFor(2, TimeUnit.SECONDS)
        assertTrue(windows.isEmpty())
        ready = true
        clock.idleFor(2, TimeUnit.SECONDS)
        assertEquals(expected, windows)
        gate.sleep()
        session.stopAll()
        gate.wake()
        assertTrue(windows.isEmpty())
    }

    @Test fun both573BadgesBecomeOneAndKeepAndroidPosition() {
        val original = start.copy(y = .4f, size = 72)
        val prefs = context.getSharedPreferences("wm_indicators", Context.MODE_PRIVATE)
        prefs.edit().putStringSet("running_indicators", setOf("RAM", "LINUX_RAM", "GPU_TEMP"))
            .putString("RAM", original.encode()).putString("LINUX_RAM", start.encode()).apply()
        session.recover(context)
        assertEquals(setOf(ram, Gauge.GPU_TEMP), session.shown.value.keys)
        assertEquals(original, session.shown.value[ram])
        assertEquals(setOf("RAM", "GPU_TEMP"), prefs.getStringSet("running_indicators", null))
    }

    @Test fun linuxOnlyMigratesOnceAndRespectsOverlayDenial() {
        val old = start.copy(x = 1f, y = .64f, size = 84)
        val prefs = context.getSharedPreferences("wm_indicators", Context.MODE_PRIVATE)
        prefs.edit().putStringSet("running_indicators", setOf("LINUX_RAM"))
            .putString("LINUX_RAM", old.encode()).apply()
        session.recover(context)
        assertEquals(mapOf(ram to old), session.shown.value)
        assertEquals(setOf("RAM"), prefs.getStringSet("running_indicators", null))
        session.reset(context)
        prefs.edit().putStringSet("running_indicators", setOf("LINUX_RAM")).apply()
        ShadowSettings.setCanDrawOverlays(false)
        session.recover(context)
        assertTrue(session.shown.value.isEmpty())
    }
}
