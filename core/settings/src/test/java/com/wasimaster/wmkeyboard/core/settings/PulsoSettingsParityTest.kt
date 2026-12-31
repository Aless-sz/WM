package com.wasimaster.wmkeyboard.core.settings

import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.mutablePreferencesOf
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PulsoSettingsParityTest {
    @Test fun hiddenRowsAreDiscoverableByDefaultButTheExplicitChoiceRemainsFalse() {
        assertTrue(SettingsDefaults.appUi.hiddenSettingsRows)
        assertEquals(SettingsDepth.AUTO, SettingsDefaults.appUi.settingsDepth)
        assertFalse(AppUiSettings(hiddenSettingsRows = false).hiddenSettingsRows)
    }

    @Test fun theExistingBackupCodecPreservesBothChoices() {
        val hidden = booleanPreferencesKey("settings_hidden_rows")
        val chips = booleanPreferencesKey("clipboard_entity_icons_keep_chips")
        for (show in listOf(false, true)) {
            val prefs = mutablePreferencesOf(hidden to show, chips to !show)
            val encoded = SettingsBackup.encodeSettings(prefs, includeSecrets = false)
            val (entries, skipped) = SettingsBackup.decodeSettings(encoded)
            assertEquals(0, skipped)
            val restored = mutablePreferencesOf()
            entries.forEach { restored.put(it) }
            assertEquals(show, restored[hidden])
            assertEquals(!show, restored[chips])
        }
    }

    @Test fun clipboardFeatureRespectsExistingDefaultsAndDetectionGate() {
        assertFalse(SettingsDefaults.clipboard.entityIconsKeepChips)
        for (detect in listOf(false, true)) for (icons in listOf(false, true)) for (chips in listOf(false, true)) {
            val s = ClipboardSettings(detectEntities = detect, entityIcons = icons, entityIconsKeepChips = chips)
            assertEquals(detect && (!icons || chips), s.showsEntityChips())
        }
    }
}
