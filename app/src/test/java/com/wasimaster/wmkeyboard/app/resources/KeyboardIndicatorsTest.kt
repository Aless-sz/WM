package com.wasimaster.wmkeyboard.app.resources

import android.app.Application
import android.content.Context
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowSettings

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class KeyboardIndicatorsTest {
    private val context: Context get() = RuntimeEnvironment.getApplication()
    private val controls = KeyboardIndicators
    private val session = MonitorSession

    @Before fun setUp() {
        session.reset(context)
        ShadowSettings.setCanDrawOverlays(true)
    }

    @After fun tearDown() {
        session.reset(context)
        ShadowSettings.setCanDrawOverlays(false)
    }

    @Test fun toolbarHoldRestoresOnlyTheLastSelectionWithItsSettings() {
        assertFalse(controls.toggleVisibility(context))
        val ram = Badge.defaultFor(Gauge.RAM).copy(x = .73f, y = .56f, size = 87, interval = 5000)
        session.save(context, Gauge.RAM, ram, false)
        assertTrue(controls.setEnabled(context, Gauge.RAM, true, -1))
        session.save(context, Gauge.BAT, Badge.defaultFor(Gauge.BAT), true)
        val expected = session.active.value
        assertEquals(ram, expected[Gauge.RAM])
        assertTrue(controls.toggleVisibility(context))
        assertTrue(session.shown.value.isEmpty())
        assertTrue(controls.toggleVisibility(context))
        assertEquals(expected, session.shown.value)
        controls.setEnabled(context, Gauge.BAT, false, -1)
        assertEquals(mapOf(Gauge.RAM to ram), session.active.value)
        session.stopAll()
        assertFalse(controls.toggleVisibility(context))
    }

    @Test fun quickStyleDoesNotStartDisabledOrHiddenGauges() {
        val g = Gauge.CPU_TEMP
        session.save(context, g, Badge(), true)
        session.hideAll()
        ShadowSettings.setCanDrawOverlays(false)
        for (metric in listOf(g, Gauge.BAT_TEMP)) {
            val draft = BadgeDraft(metric, session.load(context, metric), false)
            assertTrue(session.beginQuickEdit(draft))
            session.commit(context, draft, draft.badge.copy(warning = 50), false)
            assertEquals(50, session.load(context, metric).warning)
            assertTrue(session.shown.value.isEmpty())
            assertEquals(setOf(g), session.hidden.value)
        }
        ShadowSettings.setCanDrawOverlays(true)
        session.restore(context)
        assertEquals(mapOf(g to Badge(warning = 50)), session.active.value)
    }

    @Test fun quickPreviewRetainsDragAndRespectsConcurrentEditorsAndStop() {
        val g = Gauge.RAM
        session.save(context, g, Badge(), true)
        val draft = BadgeDraft(g, Badge(), true)
        val other = BadgeDraft(g, Badge(), true)
        assertTrue(session.beginQuickEdit(draft))
        session.preview(context, draft, Badge(size = 78), true)
        session.move(context, g, .8f, .65f)
        assertEquals(Badge(), session.active.value[g])
        assertFalse(session.beginQuickEdit(other))
        assertTrue(session.owns(draft))
        session.commit(context, draft, Badge(size = 72), true)
        val current = Badge(size = 72, x = 1f, y = .65f)
        assertEquals(current, session.load(context, g))
        assertTrue(session.beginQuickEdit(other))
        session.preview(context, other, Badge(), true)
        session.cancel(context, other)
        assertEquals(current, session.shown.value[g])
        assertTrue(session.beginQuickEdit(draft))
        session.stopAll()
        assertFalse(session.owns(draft))
        session.commit(context, draft, Badge(), true)
        assertTrue(session.shown.value.isEmpty())
        assertEquals(current, session.load(context, g))
    }

    @Test fun missingPermissionDoesNotStartOrForgetTheHiddenSelection() {
        controls.setEnabled(context, Gauge.RAM, true, -1)
        controls.toggleVisibility(context)
        ShadowSettings.setCanDrawOverlays(false)
        assertFalse(controls.setEnabled(context, Gauge.BAT, true, -1))
        assertFalse(controls.toggleVisibility(context))
        assertTrue(session.active.value.isEmpty())
        assertEquals(setOf(Gauge.RAM), session.hidden.value)
        ShadowSettings.setCanDrawOverlays(true)
        assertTrue(controls.toggleVisibility(context))
        assertEquals(setOf(Gauge.RAM), session.active.value.keys)
    }
}
