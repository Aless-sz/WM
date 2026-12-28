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
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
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
            assertEquals(1, current.single { it.hz == 320 }.db)
            assertEquals(4, current.single { it.hz == 160 }.db)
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
        tap("Graves")
        compose.runOnIdle { assertEquals(changed, MediaEqState.bands.value) }
        show(Panel.MEDIA)
        compose.onNodeWithText("3 dB").assertExists()
        show(Panel.SETTINGS)
        tap("Actualizar preset seleccionado")
        compose.onNodeWithText("Volver").performClick()
        compose.runOnIdle { assertEquals(initial, saved()) }
        tap("Actualizar preset seleccionado")
        compose.onNodeWithText("Guardar").performClick()
        compose.runOnIdle { assertEquals(changed, saved()) }

        show(Panel.MEDIA)
        tap("Suave")
        show(Panel.SETTINGS)
        tap("Restaurar ajustes guardados")
        show(Panel.KEYBOARD)
        compose.onNodeWithText("3 dB").assertExists()
        compose.runOnIdle { assertEquals(changed, MediaEqState.bands.value) }
    }
}
