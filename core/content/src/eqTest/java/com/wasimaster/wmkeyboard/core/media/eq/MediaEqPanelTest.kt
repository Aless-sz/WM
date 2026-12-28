package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "es-rCL-w411dp-h850dp")
class MediaEqPanelTest {
    @get:Rule val compose = createComposeRule()

    @Test fun keyboardAddGraphEditDeleteAndPreset() {
        val graph = mutableStateOf(false)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(380.dp, 298.dp)) {
                    MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, false, graph.value)
                }
            }
        }
        fun tap(label: String) = compose.onNodeWithText(label).performClick()
        tap("+ Agregar")
        compose.onNodeWithText("Agregar").assertIsNotEnabled()
        tap("5")
        tap("0")
        tap("0")
        tap("Agregar")
        compose.runOnIdle {
            assertEquals(0, MediaEqState.bands.value.single { it.hz == 500 }.db)
            graph.value = true
        }
        tap("500 Hz")
        tap("+")
        compose.runOnIdle {
            assertEquals(1, MediaEqState.bands.value.single { it.hz == 500 }.db)
            graph.value = false
        }
        tap("Guardar preset")
        tap("Suave")
        tap("Mi sonido")
        compose.runOnIdle { assertEquals(MediaEqState.favorite.value, MediaEqState.bands.value) }
        tap("500 Hz")
        tap("Quitar")
        compose.runOnIdle { assertEquals(3, MediaEqState.bands.value.size) }
    }

    @Test fun settingsExplainEmptyAndAcceptNeutralFrequency() {
        compose.setContent {
            MaterialTheme { MediaEqControls(Color.Blue, Color.Black, advanced = true) }
        }
        compose.onNodeWithText("Agregar banda").assertIsNotEnabled()
        compose.onNodeWithText("Falta la frecuencia. Prueba con 500 Hz.").assertExists()
        compose.onAllNodes(hasSetTextAction())[0].performTextInput("500")
        compose.onNodeWithText("Agregar banda").assertIsEnabled().performClick()
        compose.runOnIdle { assertEquals(0, MediaEqState.bands.value.single { it.hz == 500 }.db) }
    }
}
