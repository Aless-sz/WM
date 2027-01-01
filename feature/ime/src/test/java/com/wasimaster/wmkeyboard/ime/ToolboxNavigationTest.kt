package com.wasimaster.wmkeyboard.ime

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class ToolboxNavigationTest {
    private val apps = PanelMode.TOOLBOX
    private val eq = PanelMode.MEDIA_EQ
    private val search = PanelMode.WEB_SEARCH

    @Test fun backFromDirectShortcutReturnsToKeys() {
        val tool = ToolboxUi().panelDestination(PanelMode.NONE, eq, back = false).second
        assertEquals(PanelMode.NONE, tool.panelDestination(eq, eq, back = true).first)
    }

    @Test fun backFromAppsRestoresFolderAndScrollExactlyOnce() {
        val menu = ToolboxUi(folderOpen = "f1")
        val tool = menu.panelDestination(apps, eq, back = false).second
        assertNull(tool.folderOpen)
        // Compose disposes the outgoing grid after the service changes panel.
        menu.scrollPx = 432
        menu.page = 2
        val (panel, restored) = tool.panelDestination(eq, eq, back = true)
        assertEquals(apps, panel)
        assertSame(menu, restored)
        assertEquals(432, restored.scrollPx)
        assertEquals(2, restored.page)
        assertNull(restored.origin)
        assertEquals(PanelMode.NONE, ToolboxUi().panelDestination(apps, apps, back = true).first)
    }

    @Test fun appsSearchIsSuspendedUntilBackEvenAfterCamera() {
        val menu = ToolboxUi(searchActive = true, query = "find")
        val tool = menu.panelDestination(apps, search, back = false).second
        assertFalse(tool.searchActive)
        assertEquals("", tool.query)
        val photo = tool.panelDestination(search, PanelMode.CAMERA, back = false).second
        val again = photo.panelDestination(PanelMode.CAMERA, search, back = false).second
        assertSame(menu, again.panelDestination(search, search, back = true).second)
    }

    @Test fun switchingToolsOrExplicitlyTogglingNeverReopensApps() {
        val tool = ToolboxUi().panelDestination(apps, eq, back = false).second
        assertEquals(PanelMode.NONE, tool.panelDestination(eq, eq, back = false).first)
        val other = tool.panelDestination(eq, PanelMode.INDICATORS, back = false).second
        assertNull(other.origin)
        assertEquals(PanelMode.NONE, other.panelDestination(PanelMode.INDICATORS, PanelMode.INDICATORS, true).first)
    }

    @Test fun folderRenameDraftIsNotKeptAndNewFieldsDropReturnPoint() {
        val menu = ToolboxUi(folderOpen = "f1", nameDraft = "private")
        val tool = menu.panelDestination(apps, eq, back = false).second
        assertNull(tool.panelDestination(eq, eq, back = true).second.nameDraft)
        val fresh = tool.copy(origin = null)
        assertEquals(PanelMode.NONE, fresh.panelDestination(eq, eq, back = true).first)
    }
}
