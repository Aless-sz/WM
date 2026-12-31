package com.wasimaster.wmkeyboard.core.media.eq

import org.junit.Assert.*
import org.junit.Test

class EqSessionProbeTest {
    private val active = "10123 started USAGE_MEDIA CONTENT_TYPE_MOVIE 83 none"
    private fun parse(vararg rows: String) = parsePlaybackRows(
        rows.joinToString("\n", "BEGIN\n", "\nEND")
    ) { if (it == 10123) "video" else null }

    @Test fun requiresEveryGateAndNeverProbesGlobalOrAuto() {
        for (route in EqRoute.entries) for (mask in 0..15) {
            assertEquals(route == EqRoute.SESSION && mask == 15,
                canProbe(route, mask and 1 != 0, mask and 2 != 0, mask and 4 != 0, mask and 8 != 0))
        }
    }

    @Test fun acceptsMediaNotGamesMutedPlayersOtherUsersOrAmbiguousSessions() {
        assertEquals(mapOf(83 to "video"), parse(active, active))
        for (row in listOf(active.replace("MEDIA", "GAME"), active.replace("none", "streamMute"),
            active.replace("10123", "10555"), active.replace("MOVIE", "SONIFICATION"))) {
            assertEquals(emptyMap<Int, String>(), parse(row))
            assertEquals(emptyMap<Int, String>(), parse(active, row))
        }
        assertTrue(parse(active.replace("started", "paused"), active.replace("83", "0"))!!.isEmpty())
    }

    @Test fun discardsIncompleteOrUnsupportedSnapshots() {
        for (raw in listOf(active, "BEGIN\n$active", "Permission denied", "BEGIN\nwrong\nEND")) {
            assertNull(parsePlaybackRows(raw) { "x" })
        }
    }
}
