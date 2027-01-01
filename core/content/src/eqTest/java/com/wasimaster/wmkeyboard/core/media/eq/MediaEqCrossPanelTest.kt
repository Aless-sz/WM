package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Context
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "es-rCL")
class MediaEqCrossPanelTest {
    @get:Rule val compose = createComposeRule()
    private enum class Panel { SETTINGS, KEYBOARD, MEDIA }

    @Test fun movedQuickBandSurvivesSettingsNamedPresetAndMediaChanges() {
        val context = RuntimeEnvironment.getApplication()
        val prefs = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)
        prefs.edit().clear().commit()
        val moved = MediaEqProfile.normalize(
            listOf(MediaEqBand(160, 4, quick = false), MediaEqBand(320, 2, quick = true),
                MediaEqBand(1800, 0), MediaEqBand(8000, 1)),
        )
        MediaEqState.update(context, moved)
        MediaEqState.savePreset(context)
        val library = NamedEqPresets.open(context).also { it.load("Mi sonido") }
        check(library.saveNew("Curva", moved))
        val advanced = mutableStateOf(false)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.verticalScroll(rememberScrollState())) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = advanced.value)
                }
            }
        }
        compose.onNodeWithText("320 Hz").assertExists()
        compose.onNodeWithText("160 Hz").assertDoesNotExist()
        compose.onNodeWithText("Suave").performScrollTo().performClick()
        compose.runOnIdle {
            val current = MediaEqState.bands.value
            assertEquals(1f, current.single { it.hz == 320 }.db, 0f)
            assertEquals(1f, current.single { it.hz == 160 }.db, 0f)
            assertEquals(moved, library.snapshot.value.presets.single { it.name == "Curva" }.bands)
            advanced.value = true
        }
        compose.onNodeWithText("Restaurar ajustes guardados").performScrollTo().performClick()
        compose.runOnIdle {
            assertEquals(moved, MediaEqState.bands.value)
            assertEquals(moved, MediaEqProfile.decode(prefs.getString("favorite", null)))
        }
        compose.onNodeWithText("160 Hz").performScrollTo().performClick()
        compose.onNodeWithText("Quitar banda").performClick()
        compose.runOnIdle { assertEquals(moved.filter { it.quick }, MediaEqState.bands.value) }
    }

    @Test fun namedPresetSurvivesPanelChangesAndOnlyUpdatesAfterConfirmation() {
        val context = RuntimeEnvironment.getApplication()
        val prefs = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)
        prefs.edit().clear().commit()
        val initial = MediaEqProfile.normalize(MediaEqProfile.flat + MediaEqBand(500, 2))
        val changed = MediaEqProfile.withPreset(initial, MediaEqPreset.BASS)
        MediaEqState.update(context, initial)
        MediaEqState.favorite.value = null
        val panel = mutableStateOf(Panel.SETTINGS)
        compose.setContent {
            MaterialTheme {
                when (panel.value) {
                    Panel.KEYBOARD -> Box(Modifier.size(300.dp, 260.dp)) {
                        MediaEqKeyboard(Color.Blue, Color.Black, Color.White, false, false)
                    }
                    Panel.SETTINGS, Panel.MEDIA -> Box(Modifier.verticalScroll(rememberScrollState())) {
                        MediaEqControls(Color.Blue, Color.Black, advanced = panel.value == Panel.SETTINGS)
                    }
                }
            }
        }
        fun tap(label: String) = compose.onNodeWithText(label).performScrollTo().performClick()
        fun show(next: Panel) {
            compose.runOnIdle { panel.value = next }
            compose.waitForIdle()
        }
        fun saved() = NamedEqPresets(prefs).also { it.load("Mi sonido") }.snapshot.value.presets.single().bands

        tap("Guardar como nuevo")
        compose.onNode(hasSetTextAction()).performTextInput("Viaje")
        compose.onNodeWithText("Guardar").performClick()
        compose.onNodeWithText("Seleccionado: Viaje").assertExists()
        tap("Guardar como nuevo")
        compose.onNode(hasSetTextAction()).performTextInput(" viaje ")
        compose.onNodeWithText("Ese nombre ya está en uso. Elige otro.").assertExists()
        compose.onNodeWithText("Guardar").assertIsNotEnabled()
        compose.onNodeWithText("Volver").performClick()

        show(Panel.KEYBOARD)
        compose.onNodeWithText("500 Hz").assertExists()
        tap("Presets ▾")
        tap("Graves")
        compose.runOnIdle { assertEquals(changed, MediaEqState.bands.value) }
        show(Panel.MEDIA)
        compose.onNodeWithText("3,0 dB").assertExists()
        show(Panel.SETTINGS)
        tap("Actualizar")
        tap("Cancelar")
        compose.runOnIdle { assertEquals(initial, saved()) }
        tap("Actualizar")
        tap("Reemplazar")
        compose.runOnIdle { assertEquals(changed, saved()) }

        show(Panel.MEDIA)
        tap("Suave")
        show(Panel.SETTINGS)
        tap("Restaurar ajustes guardados")
        show(Panel.KEYBOARD)
        compose.onNodeWithText("3,0 dB").assertExists()
        compose.runOnIdle { assertEquals(changed, MediaEqState.bands.value) }
    }

    @Test fun updateInCompactKeyboardAndAdaptInSettings() {
        val context = RuntimeEnvironment.getApplication()
        val prefs = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)
        prefs.edit().clear().putString("favorite", MediaEqProfile.encode(MediaEqProfile.flat))
            .putString("named_presets_v1", "[]").commit()
        MediaEqState.update(context, MediaEqProfile.flat)
        MediaEqState.favorite.value = MediaEqProfile.flat
        val store = NamedEqPresets.open(context).also { it.load("Mi sonido") }
        store.saveNew("Zvx", MediaEqProfile.flat)
        val keyboard = mutableStateOf(true)
        compose.setContent {
            MaterialTheme {
                if (keyboard.value) Box(Modifier.size(285.dp, 229.dp)) {
                    MediaEqKeyboard(Color.Blue, Color.Black, Color.White, false, false)
                } else Box(Modifier.verticalScroll(rememberScrollState())) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = true)
                }
            }
        }
        fun tap(label: String) = compose.onNodeWithText(label).performScrollTo().performClick()
        compose.onNodeWithText("Mi sonido").assertDoesNotExist()
        tap("Global ▾")
        tap("Sesión")
        tap("Solo apps elegidas")
        tap("Detección con Shizuku")
        compose.onNodeWithText("En Privacidad", substring = true).assertExists()
        compose.onNodeWithText("Volver").assertIsDisplayed().performClick()
        compose.onNodeWithText("Sesión ▾").assertExists()
        tap("Presets ▾")
        tap("Graves")
        tap("Actualizar")
        tap("Cancelar")
        assertEquals(MediaEqProfile.flat, store.snapshot.value.selected?.bands)
        tap("Actualizar")
        tap("Reemplazar")
        val saved = store.snapshot.value.presets.single()
        assertEquals(MediaEqProfile.preset(MediaEqPreset.BASS), saved.bands)
        tap("Presets ▾")
        tap("Adaptar bandas")
        tap("10")
        tap("Volver")
        assertEquals(saved.bands, MediaEqState.bands.value)
        compose.runOnIdle { keyboard.value = false }
        tap("Adaptar bandas")
        compose.onNode(hasText("10") and hasAnyAncestor(isDialog())).performClick()
        tap("Aplicar curva")
        compose.onNodeWithText("Cambios sin guardar").assertExists()
        assertEquals(10, MediaEqState.bands.value.size)
        assertEquals(saved, store.snapshot.value.selected)
        tap("Restaurar ajustes guardados")
        assertEquals(saved.bands, MediaEqState.bands.value)
    }

    @Test fun renameInKeyboardThenSettingsKeepsTheLiveCurveAndAllowsACopy() {
        val context = RuntimeEnvironment.getApplication()
        context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE).edit().clear().commit()
        val store = NamedEqPresets.open(context).also { it.load("Mi sonido") }
        check(store.saveNew("Sol", MediaEqProfile.flat))
        val live = MediaEqProfile.preset(MediaEqPreset.BASS)
        MediaEqState.update(context, live)
        val keyboard = mutableStateOf(true)
        compose.setContent {
            MaterialTheme {
                if (keyboard.value) Box(Modifier.size(285.dp, 229.dp)) {
                    MediaEqKeyboard(Color.Blue, Color.Black, Color.White, false, false)
                } else Box(Modifier.verticalScroll(rememberScrollState())) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = true)
                }
            }
        }
        fun tap(label: String) = compose.onNodeWithText(label).performScrollTo().performClick()
        tap("Presets ▾")
        compose.onNodeWithText("160 Hz").assertExists()
        compose.onNodeWithContentDescription("Renombrar Sol").performScrollTo().performClick()
        tap("A")
        tap("Renombrar")
        assertEquals("SolA", store.snapshot.value.selectedName)
        assertEquals(live, MediaEqState.bands.value)
        compose.runOnIdle { keyboard.value = false }
        tap("Presets guardados ▾")
        compose.onNodeWithContentDescription("Renombrar SolA").performScrollTo().performClick()
        compose.onNode(hasSetTextAction()).performTextReplacement("Luna")
        compose.onNodeWithText("Guardar").performClick()
        assertEquals("Luna", store.snapshot.value.selectedName)
        tap("Guardar como nuevo")
        compose.onNode(hasSetTextAction()).performTextInput("Copia")
        compose.onNodeWithText("Guardar").performClick()
        compose.runOnIdle {
            assertEquals(listOf(NamedEqPreset("Luna", MediaEqProfile.flat), NamedEqPreset("Copia", live)),
                store.snapshot.value.presets)
            assertEquals("Copia", store.snapshot.value.selectedName)
            assertEquals(live, MediaEqState.bands.value)
        }
    }

    @Test fun compareSwapsSelectionAndRejectsStaleUpdates() {
        val context = RuntimeEnvironment.getApplication()
        context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE).edit().clear().commit()
        MediaEqState.update(context, MediaEqProfile.flat)
        val store = NamedEqPresets.open(context).also { it.load("Mi sonido") }
        store.saveNew("A", MediaEqProfile.flat)
        val first = checkNotNull(store.snapshot.value.selected)
        val draft = EqDraft(first.bands, first, false)
        MediaEqOptions.compare(context, true)
        assertEquals(null, store.snapshot.value.selected)
        store.saveNew("B", MediaEqProfile.flat)
        assertEquals(false, draft.confirm(store, first))
        MediaEqOptions.compare(context, false)
        assertEquals(first, store.snapshot.value.selected)
        MediaEqState.update(context, MediaEqProfile.preset(MediaEqPreset.SOFT))
        assertEquals(false, draft.confirm(store, first))
        MediaEqOptions.compare(context, true)
        assertEquals("B", store.snapshot.value.selectedName)
    }

    @Test fun removePresetsFromBothPanelsKeepsCurrentCurveAndRejectsStaleConfirmation() {
        val context = RuntimeEnvironment.getApplication()
        val prefs = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)
        prefs.edit().clear().commit()
        val store = NamedEqPresets.open(context).also { it.load("Mi sonido") }
        check(store.saveNew("Casa", MediaEqProfile.flat))
        check(store.saveNew("Viaje", MediaEqProfile.preset(MediaEqPreset.BASS)))
        val live = MediaEqProfile.preset(MediaEqPreset.SOFT)
        MediaEqState.update(context, live)
        val keyboard = mutableStateOf(true)
        compose.setContent {
            MaterialTheme {
                if (keyboard.value) Box(Modifier.size(285.dp, 210.dp)) {
                    MediaEqKeyboard(Color.Blue, Color.Black, Color.White, false, false)
                } else Box(Modifier.verticalScroll(rememberScrollState())) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = true)
                }
            }
        }
        fun tap(label: String) = compose.onNodeWithText(label).performScrollTo().performClick()
        fun remove(name: String) = compose.onNodeWithContentDescription("Eliminar $name").performScrollTo().performClick()
        compose.onNodeWithText("Graves").assertDoesNotExist()
        compose.onNodeWithText("Guardar preset").assertDoesNotExist()
        tap("Presets ▾")
        remove("Casa")
        tap("Cancelar")
        assertEquals(2, store.snapshot.value.presets.size)
        remove("Casa")
        compose.runOnIdle { check(store.replaceConfirmed(store.snapshot.value.presets.first(), live)) }
        tap("Eliminar")
        compose.onNodeWithText("El preset cambió. Vuelve a intentarlo.").assertExists()
        assertEquals(2, store.snapshot.value.presets.size)
        remove("Viaje")
        tap("Eliminar")
        assertEquals("Casa", store.snapshot.value.selectedName)
        assertEquals(live, MediaEqState.bands.value)
        compose.runOnIdle { keyboard.value = false }
        tap("Presets guardados ▾")
        remove("Casa")
        compose.onNodeWithText("Cancelar").performClick()
        remove("Casa")
        compose.onNodeWithText("Eliminar").performClick()
        compose.runOnIdle {
            assertEquals(NamedEqPresetsSnapshot(), NamedEqPresets(prefs).also { it.load("Mi sonido") }.snapshot.value)
            assertEquals(live, MediaEqState.bands.value)
            keyboard.value = true
        }
        tap("Presets ▾")
        compose.onNodeWithText("♪ Casa").assertDoesNotExist()
    }
}
