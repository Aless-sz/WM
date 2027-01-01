package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Context
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class NamedEqPresetsTest {
    private val preferences get() = RuntimeEnvironment.getApplication()
        .getSharedPreferences("named_eq_test", Context.MODE_PRIVATE)
    private val original = MediaEqProfile.flat + MediaEqBand(60, 2)
    private val revised = MediaEqProfile.flat + MediaEqBand(60, -3)

    @Test fun renameRejectsStaleAndDuplicatePresetsAndTracksBothSidesEvenAtCapacity() {
        val prefs = preferences
        prefs.edit().clear().commit()
        val store = NamedEqPresets(prefs).also { it.load("My sound") }
        repeat(NamedEqPresets.MAX_PRESETS) { assertTrue(store.saveNew("Mix $it", original)) }
        val before = store.snapshot.value.presets
        val target = before.last()
        prefs.edit().putString("other_named_preset", target.name).commit()
        assertFalse(store.renameConfirmed(target, " "))
        assertFalse(store.renameConfirmed(target, " mix 0 "))
        assertFalse(store.renameConfirmed(target, "x".repeat(NamedEqPresets.MAX_NAME + 1)))
        assertTrue(store.renameConfirmed(target, " Estudio "))
        assertFalse(store.renameConfirmed(target, "Old name"))
        assertEquals("Estudio", prefs.getString("other_named_preset", null))
        val reopened = NamedEqPresets(prefs).also { it.load("My sound") }
        val renamed = target.copy(name = "Estudio")
        assertEquals(before.dropLast(1) + renamed, reopened.snapshot.value.presets)
        assertEquals(renamed, reopened.snapshot.value.selected)
        assertTrue(reopened.renameConfirmed(before.first(), "Casa"))
        assertEquals(renamed, reopened.snapshot.value.selected)
        assertTrue(reopened.deleteConfirmed(renamed))
        assertNull(prefs.getString("other_named_preset", null))
    }

    @Test fun legacyQuickSlotMigratesOnlyOnceAndRemainsIndependent() {
        val prefs = preferences
        prefs.edit().clear().putString("favorite", MediaEqProfile.encode(original)).commit()
        val first = NamedEqPresets(prefs)
        first.load("Mi sonido")
        assertEquals(MediaEqProfile.normalize(original), first.snapshot.value.presets.single().bands)

        prefs.edit().putString("favorite", MediaEqProfile.encode(revised)).commit()
        val reopened = NamedEqPresets(prefs)
        reopened.load("My sound")
        val preset = reopened.snapshot.value.presets.single()
        assertEquals("Mi sonido", preset.name)
        assertEquals(MediaEqProfile.normalize(original), preset.bands)
        assertEquals(MediaEqProfile.encode(revised), prefs.getString("favorite", null))
    }

    @Test fun newAndExplicitUpdateDoNotOverwriteOtherPresets() {
        val prefs = preferences
        prefs.edit().clear().commit()
        val store = NamedEqPresets(prefs).also { it.load("My sound") }
        assertTrue(store.saveNew(" Viaje ", original))
        assertFalse(store.saveNew("vIAJE", revised))
        val initial = store.snapshot.value.presets.single()
        assertTrue(store.saveNew("Casa", revised))
        assertFalse(store.updateSelected(initial, revised))
        assertEquals(initial, store.select("Viaje"))
        assertTrue(store.updateSelected(initial, MediaEqProfile.flat))
        assertFalse(store.updateSelected(initial, original))

        val newStore = NamedEqPresets(prefs).also { it.load("My sound") }
        assertEquals("Viaje", newStore.snapshot.value.selectedName)
        assertEquals(MediaEqProfile.flat, newStore.snapshot.value.selected?.bands)
        assertEquals(MediaEqProfile.normalize(revised), newStore.select("Casa")?.bands)
        assertNull(prefs.getString("favorite", null))
    }

    @Test fun firstKeyboardQuickSavePreservesPreUpgradeFavorite() {
        val context = RuntimeEnvironment.getApplication()
        val prefs = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)
        prefs.edit().clear().putString("favorite", MediaEqProfile.encode(original)).commit()

        MediaEqState.update(context, revised)
        // Settings has not been opened when the quick slot is first replaced.
        MediaEqState.savePreset(context)

        val opened = NamedEqPresets.open(context)
        opened.load("Later locale")
        assertEquals(MediaEqProfile.normalize(original), opened.snapshot.value.presets.single().bands)
        assertEquals(MediaEqProfile.encode(revised), prefs.getString("favorite", null))
    }

    @Test fun staleStoresReadLatestStateBeforeSaveAndConfirmation() {
        val prefs = preferences
        prefs.edit().clear().commit()
        val first = NamedEqPresets(prefs).also { it.load("My sound") }
        val second = NamedEqPresets(prefs).also { it.load("My sound") }
        assertTrue(first.saveNew("Viaje", original))
        val staleSelection = first.snapshot.value.selected!!
        assertTrue(second.saveNew("Casa", revised))
        assertFalse(first.updateSelected(staleSelection, revised))
        assertFalse(first.saveNew("CASA", original))

        val fresh = NamedEqPresets(prefs).also { it.load("My sound") }
        assertEquals(listOf("Viaje", "Casa"), fresh.snapshot.value.presets.map { it.name })
        assertEquals(MediaEqProfile.normalize(original), fresh.select("Viaje")?.bands)
        assertEquals(MediaEqProfile.normalize(revised), fresh.select("Casa")?.bands)
    }

    @Test fun decomposedAndPrecomposedUnicodeNamesAreDuplicates() {
        val prefs = preferences
        prefs.edit().clear().commit()
        val store = NamedEqPresets(prefs).also { it.load("My sound") }
        assertTrue(store.saveNew(" Cafe\u0301 ", original))
        assertFalse(store.saveNew("CAFÉ", revised))
        assertEquals("Café", store.snapshot.value.presets.single().name)
        assertEquals(MediaEqProfile.normalize(original), store.snapshot.value.presets.single().bands)
    }

    @Test fun emptyMigrationDoesNotImportAFutureKeyboardQuickSave() {
        val prefs = preferences
        prefs.edit().clear().commit()
        NamedEqPresets(prefs).load("Mi sonido")
        prefs.edit().putString("favorite", MediaEqProfile.encode(original)).commit()
        val reopened = NamedEqPresets(prefs).also { it.load("Mi sonido") }
        assertTrue(reopened.snapshot.value.presets.isEmpty())
    }
}
