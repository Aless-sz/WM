package com.wasimaster.wmkeyboard.core.shell

import org.junit.Assert.assertEquals
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.File

class RamSummaryTest {
    private fun filter(input: String): String {
        assumeTrue(File("/bin/sh").canExecute())
        val process = ProcessBuilder("/bin/sh", "-c", ShellAccess.ramSummary).start()
        process.outputStream.bufferedWriter().use { it.write(input) }
        val fields = process.inputStream.bufferedReader().use { it.readText() }
        assertEquals(0, process.waitFor())
        return fields.trim()
    }

    @Test fun processRowsNeverLeaveTheFilter() {
        val raw = """
            555K: example.process (pid 1234)
            Total RAM:  16,000,000K (status normal)
            Free RAM:  10,100,000K ( 5,000,000K cached pss +  2,100,000K cached kernel + 3,000,000K free)
            Used RAM: 5,900,000K
        """.trimIndent()
        assertEquals("16,000,000\n10,100,000 5,000,000 2,100,000 3,000,000", filter(raw))
        assertEquals("", filter("Free RAM: 42K example.process (pid 1234)"))
    }

    @Test fun spacingAndUnitSpellingsAreRecognized() {
        val raw = "Total RAM : 16.000 KiB\n Free RAM:\t10.000 KB (5.000K cached PSS+2.000K cached kernel+3.000K free )"
        assertEquals("16.000\n10.000 5.000 2.000 3.000", filter(raw))
    }
}
