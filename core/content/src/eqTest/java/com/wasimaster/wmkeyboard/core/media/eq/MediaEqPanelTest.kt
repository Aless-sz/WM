package com.wasimaster.wmkeyboard.core.media.eq

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "es-rCL-w411dp-h850dp")
class MediaEqPanelTest {
    @get:Rule val compose = createComposeRule()

    @Before fun startWithFreshProfile() {
        // Robolectric can reuse the Kotlin singleton across different application instances.
        MediaEqState.update(RuntimeEnvironment.getApplication(), MediaEqProfile.flat)
        MediaEqState.favorite.value = null
    }

    @Test fun compactKeyboardKeepsMultiplePresetsAndConfirmsDuplicateNames() {
        val context = RuntimeEnvironment.getApplication()
        val store = NamedEqPresets.open(context)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(285.dp, 229.dp)) {
                    MediaEqKeyboard(Color.Blue, Color.Black, Color.White, false, false)
                }
            }
        }
        fun tap(label: String) = compose.onNodeWithText(label).performScrollTo().performClick()
        fun write(key: String) {
            tap("Presets ▾")
            tap("Guardar preset")
            tap(key)
            tap("o")
        }
        write("D")
        compose.onNodeWithText("Do").assertExists()
        compose.onNodeWithText("Guardar").assertIsEnabled()
        tap("Guardar")
        compose.runOnIdle { assertEquals("Do", store.snapshot.value.selectedName) }
        tap("Presets ▾")
        tap("Graves")
        write("S")
        tap("Guardar")
        val previous = store.snapshot.value
        assertEquals(listOf("Do", "So"), previous.presets.map { it.name })
        tap("Presets ▾")
        tap("Suave")
        write("D")
        tap("Reemplazar")
        tap("Volver")
        assertEquals(previous, store.snapshot.value)
        tap("Reemplazar")
        tap("Reemplazar")
        assertEquals("Do", store.snapshot.value.selectedName)
        assertEquals(previous.presets[1], store.snapshot.value.presets[1])
        assertEquals(MediaEqState.bands.value, store.snapshot.value.presets.first().bands)
        assertTrue(!store.replaceConfirmed(previous.presets.first(), MediaEqProfile.flat))
        tap("Presets ▾")
        tap("♪ So")
        assertEquals(previous.presets[1].bands, MediaEqState.bands.value)
    }

    @Test fun gainGesturePublishesLiveAndCommitsOnceEvenIfThePanelCloses() {
        var saves = 0
        val gesture = EqGainGesture(160, true) { saves++ }
        for (db in -6..6) {
            gesture.preview(db.toFloat())
            assertEquals(db.toFloat(), MediaEqState.bands.value.first().db, 0f)
        }
        assertEquals(0, saves)
        gesture.finish()
        gesture.finish()
        gesture.preview(6f)
        gesture.finish()
        assertEquals(1, saves)
    }

    @Test fun keyboardAddGraphEditDeleteAndPreset() {
        val graph = mutableStateOf(false)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(380.dp, 298.dp)) {
                    MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, false, graph.value)
                }
            }
        }
        fun tap(label: String) = compose.onNodeWithText(label).performScrollTo().performClick()
        tap("Presets ▾")
        tap("+ Agregar")
        compose.onNodeWithText("Agregar").assertIsNotEnabled()
        tap("5")
        tap("0")
        tap("0")
        compose.onNodeWithText("Agregar").assertIsEnabled()
        tap("Agregar")
        compose.runOnIdle {
            assertEquals(0f, MediaEqState.bands.value.single { it.hz == 500 }.db, 0f)
            graph.value = true
        }
        compose.waitForIdle()
        compose.mainClock.advanceTimeBy(500)
        compose.onNodeWithText("160 Hz   0.0 dB").assertExists()
        tap("500 Hz")
        compose.onNodeWithText("500 Hz   0.0 dB").assertExists()
        tap("+")
        compose.runOnIdle {
            assertEquals(0.1f, MediaEqState.bands.value.single { it.hz == 500 }.db, 0f)
            graph.value = false
        }
        tap("Presets ▾")
        tap("Guardar preset")
        compose.onNodeWithText("Guardar").assertIsNotEnabled()
        tap("L")
        tap("u")
        tap("z")
        tap("Guardar")
        tap("Presets ▾")
        tap("Suave")
        tap("Presets ▾")
        tap("♪ Luz")
        compose.runOnIdle { assertEquals(0.1f, MediaEqState.bands.value.single { it.hz == 500 }.db, 0f) }
        tap("500 Hz")
        tap("Quitar")
        compose.runOnIdle { assertEquals(3, MediaEqState.bands.value.size) }
    }

    @Test fun tapGainResetsOnlyThatBandThenFlatResetsTheWholeProfile() {
        val context = RuntimeEnvironment.getApplication()
        val initial = MediaEqProfile.normalize(MediaEqProfile.flat + MediaEqBand(31, 2) + MediaEqBand(500, -4))
        MediaEqState.update(context, initial)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(360.dp, 280.dp)) {
                    MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, false, false)
                }
            }
        }
        val label = context.getString(com.wasimaster.wmkeyboard.content.R.string.wm_eq_db, 2f)
        compose.onNodeWithText(label).performScrollTo().performClick()
        compose.runOnIdle {
            assertEquals(initial.map { if (it.hz == 31) it.copy(db = 0f) else it }, MediaEqState.bands.value)
        }
        compose.onNodeWithText("Presets ▾").performClick()
        compose.onNodeWithText("Plano").performScrollTo().performClick()
        compose.runOnIdle {
            assertEquals(initial.map { it.copy(db = 0f) }, MediaEqState.bands.value)
        }
    }

    @Test fun centerTicksOncePerEntryAndDoesNotChatter() {
        var ticks = 0
        var saves = 0
        val gesture = EqGainGesture(160, true, onZero = { ticks++ }) { saves++ }
        for (sign in listOf(1f, -1f)) {
            for (i in listOf(1, 2, 3, 4, 5, 4, 3, 2, 1)) {
                gesture.preview(sign * i / 10f)
                assertEquals(sign * i / 10f, MediaEqState.bands.value.first().db, 0f)
            }
            gesture.preview(.035f * sign)
            for (jitter in listOf(.06f, -.07f, .05f, -.04f, 0f)) gesture.preview(jitter)
            assertEquals(0f, MediaEqState.bands.value.first().db, 0f)
            assertEquals(if (sign > 0) 1 else 2, ticks)
        }
        gesture.finish()
        assertEquals(2, ticks)
        assertEquals(1, saves)
    }

    @Test fun dragGraphPointAndVerticalSlider() {
        val graph = mutableStateOf(true)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(380.dp, 298.dp)) {
                    MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, true, graph.value)
                }
            }
        }
        val startY = compose.onNodeWithText("+").fetchSemanticsNode().boundsInRoot.bottom
        val endY = compose.onNodeWithText("160 Hz").fetchSemanticsNode().boundsInRoot.top
        val panel = compose.onRoot().fetchSemanticsNode().boundsInRoot
        val margin = with(compose.density) { 25.dp.toPx() }
        val x = margin + (panel.width - 2 * margin) * MediaEqProfile.position(160)
        val y = (startY + endY) / 2
        compose.onRoot().performTouchInput { swipe(Offset(x, y), Offset(x, y - 25f), 240) }
        compose.runOnIdle {
            check(MediaEqState.bands.value.first().db > 0) { "Dragging up should raise the 160 Hz point" }
            assertEquals(0f, MediaEqState.bands.value[1].db, 0f)
            graph.value = false
        }
        val bounds = compose.onNodeWithContentDescription("160 Hz").fetchSemanticsNode().boundsInRoot
        compose.onRoot().performTouchInput {
            swipe(bounds.center, Offset(bounds.center.x, bounds.bottom - 3f), 240)
        }
        compose.runOnIdle {
            check(MediaEqState.bands.value.first().db < 0) { "Dragging down should lower the 160 Hz slider" }
            val prefs = RuntimeEnvironment.getApplication().getSharedPreferences("wm_media_eq", 0)
            assertEquals(MediaEqState.bands.value, MediaEqProfile.decode(prefs.getString("bands", null)))
        }
    }

    @Test fun diagonalDragPersistsFollowsSelectionAndCanBeUndone() {
        val context = RuntimeEnvironment.getApplication()
        val initial = MediaEqProfile.normalize(MediaEqProfile.flat + MediaEqBand(500, -2))
        MediaEqState.update(context, initial)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(380.dp, 298.dp)) {
                    MediaEqKeyboard(Color.Blue, Color.Black, Color.White, false, true)
                }
            }
        }
        val canvas = compose.onNodeWithContentDescription(
            "Arrastra un punto a los lados para cambiar la frecuencia y arriba o abajo para cambiar la ganancia."
        ).fetchSemanticsNode().boundsInRoot
        val m = with(compose.density) { 25.dp.toPx() }
        val w = with(compose.density) { 380.dp.toPx() } - 2 * m
        fun x(hz: Int) = m + w * MediaEqProfile.position(hz)
        val y = canvas.center.y
        compose.onRoot().performTouchInput { swipe(Offset(x(160), y), Offset(x(900), y - 25f), 320) }
        val moved = compose.runOnIdle {
            val current = MediaEqState.bands.value
            val firstQuick = current.first { it.quick }
            check(firstQuick.hz in 880..920 && firstQuick.db > 0) { "Expected a diagonal move, got $current" }
            assertEquals(4, current.size)
            assertEquals(MediaEqBand(500, -2), current.first())
            val raw = context.getSharedPreferences("wm_media_eq", android.content.Context.MODE_PRIVATE)
                .getString("bands", null)
            assertEquals(current, MediaEqProfile.decode(raw))
            firstQuick
        }
        compose.onNodeWithText("${moved.hz} Hz   ${moved.db} dB").assertExists()
        compose.onNodeWithContentDescription("Deshacer el último cambio").performClick()
        compose.runOnIdle { assertEquals(initial, MediaEqState.bands.value) }
    }

    @Test fun graphRecomputesHitTargetsWhenKeyboardNarrows() {
        val width = mutableStateOf(380.dp)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(width.value, 298.dp)) {
                    MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, false, true)
                }
            }
        }
        fun drag(hz: Int) {
            val top = compose.onNodeWithText("+").fetchSemanticsNode().boundsInRoot.bottom
            val bottom = compose.onNodeWithText("160 Hz").fetchSemanticsNode().boundsInRoot.top
            val x = with(compose.density) { 25.dp.toPx() + (width.value - 50.dp).toPx() * MediaEqProfile.position(hz) }
            val y = (top + bottom) / 2
            compose.onRoot().performTouchInput { swipe(Offset(x, y), Offset(x, y - 25f), 240) }
        }
        drag(160)
        compose.runOnIdle {
            check(MediaEqState.bands.value.first().db > 0)
            width.value = 260.dp
        }
        compose.waitForIdle()
        drag(8000)
        compose.runOnIdle {
            val bands = MediaEqState.bands.value
            assertEquals(0f, bands.single { it.hz == 1800 }.db, 0f)
            check(bands.single { it.hz == 8000 }.db > 0)
        }
    }

    @Test fun keyboardCannotOverwriteOrRemoveABandChangedInSettings() {
        val context = RuntimeEnvironment.getApplication()
        MediaEqState.update(context, MediaEqProfile.flat + MediaEqBand(500, 0))
        compose.setContent {
            MaterialTheme {
                Box(Modifier.size(260.dp, 244.dp)) {
                    MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, false, false)
                }
            }
        }
        compose.onNodeWithText("500 Hz").performScrollTo().performClick()
        compose.onNodeWithText("+").performClick()
        compose.runOnIdle { MediaEqState.update(context, MediaEqProfile.flat + MediaEqBand(500, -3)) }
        compose.onNodeWithText("Esta banda cambió. Cierra y vuelve a abrir el editor.").assertExists()
        compose.onNodeWithText("Guardar").assertIsNotEnabled()
        compose.onNodeWithText("Quitar").assertIsNotEnabled()
        compose.onNodeWithText("Volver").performScrollTo().performClick()
        compose.runOnIdle { assertEquals(-3f, MediaEqState.bands.value.single { it.hz == 500 }.db, 0f) }
    }

    // Robolectric #8460: explicit width/height qualifiers make text-field dialogs fail to idle.
    @Config(sdk = [34], qualifiers = "es-rCL")
    @Test fun settingsExplainEmptyAndAcceptNeutralFrequency() {
        compose.setContent {
            MaterialTheme {
                // In WM the settings group lives inside a scrolling screen. The
                // add button moves down a row as soon as 500 Hz is committed.
                Box(Modifier.verticalScroll(rememberScrollState())) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = true)
                }
            }
        }
        val addButton = hasText("Agregar banda") and hasClickAction()
        val dialogAdd = addButton and hasAnyAncestor(isDialog())
        compose.onNode(addButton).performScrollTo().assertIsEnabled().performClick()
        compose.onNode(dialogAdd).assertIsNotEnabled()
        compose.onNodeWithText("Falta la frecuencia.").assertExists()
        compose.onNodeWithText("Ejemplo: 500 Hz").assertExists()
        compose.onAllNodes(hasSetTextAction())[0].performTextInput("500")
        compose.onNode(dialogAdd).assertIsEnabled().performClick()
        compose.runOnIdle { assertEquals(0f, MediaEqState.bands.value.single { it.hz == 500 }.db, 0f) }

        compose.onNode(addButton).performScrollTo().performClick()
        compose.onNodeWithText("Ejemplo: 60 Hz").assertExists()
        compose.onAllNodes(hasSetTextAction())[0].performTextInput("500")
        compose.onNodeWithText("Esta frecuencia ya existe.").assertExists()
        compose.onNode(dialogAdd).assertIsNotEnabled()
        compose.onNodeWithText("Volver").performClick()

        compose.onNodeWithText("160 Hz").performScrollTo().performClick()
        compose.onAllNodes(hasSetTextAction()).assertCountEquals(1)
        compose.onAllNodes(hasSetTextAction())[0].performTextReplacement("-2")
        compose.onNodeWithText("Quitar banda").assertDoesNotExist()
        compose.onNodeWithText("Guardar banda").assertIsEnabled().performClick()
        compose.runOnIdle { assertEquals(-2f, MediaEqState.bands.value.single { it.hz == 160 }.db, 0f) }

        compose.onNodeWithText("160 Hz").performScrollTo().performClick()
        compose.onAllNodes(hasSetTextAction())[0].performTextReplacement("-3")
        compose.runOnIdle {
            val context = RuntimeEnvironment.getApplication()
            MediaEqState.update(context, MediaEqState.bands.value.map { if (it.hz == 160) it.copy(db = 3f) else it })
        }
        compose.onNodeWithText("Esta banda cambió. Cierra y vuelve a abrir el editor.").assertExists()
        compose.onNodeWithText("Guardar banda").assertIsNotEnabled()
        compose.onNodeWithText("Volver").performClick()
        compose.runOnIdle { assertEquals(3f, MediaEqState.bands.value.single { it.hz == 160 }.db, 0f) }

        compose.runOnIdle {
            val context = RuntimeEnvironment.getApplication()
            MediaEqState.update(context, MediaEqState.bands.value + listOf(60, 90, 250, 3500).map { MediaEqBand(it, 0) })
        }
        // Eight used to be the default ceiling. The count now follows manual additions.
        compose.onNode(addButton).performScrollTo().assertIsEnabled().performClick()
        compose.onAllNodes(hasSetTextAction())[0].performTextInput("777")
        compose.onNode(dialogAdd).assertIsEnabled().performClick()
        compose.runOnIdle {
            val current = MediaEqState.bands.value
            assertEquals(9, current.size)
            assertEquals(current.gainAt(778), current.single { it.hz == 777 }.db, 0f)
            MediaEqState.resize(RuntimeEnvironment.getApplication(), 20)
        }
        compose.onNode(addButton).performScrollTo().assertIsNotEnabled()
        compose.onNodeWithText("Ya se usan las 20 bandas.").assertExists()
    }

    @Test fun leavingThePanelAndRemovingTheTaskKeepTheServiceUntilExplicitStop() {
        MediaEqOptions.selectRoute(RuntimeEnvironment.getApplication(), EqRoute.AUTO)
        val controller = Robolectric.buildService(MediaEqService::class.java).create()
        val service = controller.get()
        val intent = android.content.Intent(service, MediaEqService::class.java)
        service.onStartCommand(intent, 0, 1)
        // The async initial query may already have completed. Robolectric does
        // not promise a working native global effect.
        val running = setOf(MediaEqStatus.WAITING, MediaEqStatus.GLOBAL_REQUESTED, MediaEqStatus.EFFECT_UNAVAILABLE)
        val visible = mutableStateOf(true)
        compose.setContent {
            if (visible.value) {
                MaterialTheme { MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, false, false) }
            }
        }
        compose.runOnIdle {
            assertTrue(MediaEqState.status.value in running)
            visible.value = false
        }
        compose.runOnIdle {
            service.onTaskRemoved(intent)
            assertTrue(MediaEqState.status.value in running)
            MediaEqState.stop(service)
            controller.destroy()
            assertEquals(MediaEqStatus.OFF, MediaEqState.status.value)
            assertEquals(0, MediaEqState.attachedCount.value)
        }
    }

    @Test fun requestedGlobalOutputDoesNotClaimToBeAnIdentifiedSession() {
        try {
            MediaEqState.report(MediaEqStatus.GLOBAL_REQUESTED)
            compose.setContent {
                MaterialTheme { MediaEqKeyboard(Color.Cyan, Color.White, Color.DarkGray, false, false) }
            }
            compose.onNodeWithText("EQ global solicitado · efecto sin confirmar").assertExists()
            compose.runOnIdle { MediaEqState.report(MediaEqStatus.EFFECT_UNAVAILABLE) }
            compose.onNodeWithText("EQ global no disponible · esperando una sesión compatible").assertExists()
            compose.runOnIdle {
                MediaEqState.playing.value = true
                MediaEqState.report(MediaEqStatus.ATTACHED)
            }
            compose.onNodeWithText("Sesión multimedia conectada").assertExists()
        } finally {
            MediaEqState.playing.value = false
            MediaEqState.report(MediaEqStatus.OFF)
        }
    }
}
