package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class MediaEqTraceTest {
    @Test fun diagnosticsAreOptionalBoundedAndClearedOnDisable() {
        assertEquals(false, EqTrace.enabled.value)
        EqTrace.event(EqTrace.Event.PLAY)
        assertTrue(EqTrace.entries.value.isEmpty())
        try {
            EqTrace.toggle(true)
            EqTrace.failure(EqTrace.Event.GLOBAL_ERROR, true, SecurityException("private detail"))
            EqTrace.failure(EqTrace.Event.FIXED_ERROR, false, IllegalStateException("private detail"))
            assertTrue(EqTrace.entries.value.first().endsWith("GLOBAL_ERROR · CREATE · SECURITY"))
            assertTrue(EqTrace.entries.value.last().endsWith("FIXED_ERROR · APPLY · STATE"))
            assertTrue(EqTrace.entries.value.none { "private" in it })
            repeat(250) { EqTrace.event(EqTrace.Event.CREATE) }
            EqTrace.event(EqTrace.Event.RELEASE)
            val events = EqTrace.entries.value
            assertEquals(64, events.size)
            assertTrue(events.last().endsWith("RELEASE"))
            assertTrue(events.all { Regex("""\+\d+ ms · (CREATE|RELEASE)""").matches(it) })
        } finally {
            EqTrace.toggle(false)
        }
        assertTrue(EqTrace.entries.value.isEmpty())
    }
}
