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
