package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Intent
import androidx.compose.foundation.layout.size
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.text.TextLayoutResult
import android.media.audiofx.AudioEffect
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "es-rCL")
class MediaEqAdvancedTest {
    @get:Rule val compose = createComposeRule()
    private val context get() = RuntimeEnvironment.getApplication()
    private val prefs get() = context.getSharedPreferences("wm_media_eq", 0)

    @Before fun reset() {
        prefs.edit().clear().commit()
        MediaEqState.update(context, MediaEqProfile.flat)
        MediaEqOptions.showGraph(context, false)
        MediaEqOptions.setLimits(context, MediaEqLimits())
    }

    @Test fun strictSelectionPersistsAndCanReturnToEmptyWithoutChangingGlobal() {
        val ledger = MediaEqReceiver.sessions
        val app = "example.player"
        MediaEqOptions.selectRoute(context, EqRoute.SESSION)
        assertEquals(EqAppFilter(), MediaEqOptions.savedApps(prefs))
        ledger.open(411, app, true)
        try {
            compose.setContent {
                MaterialTheme { Column(Modifier.verticalScroll(rememberScrollState())) { EqRouteSettings() } }
            }
            compose.onNodeWithText("Solo apps elegidas").performScrollTo().performClick()
            compose.onNodeWithText("Sin apps seleccionadas", substring = true).assertExists()
            compose.onNodeWithText(app).performScrollTo().performClick()
            assertEquals(EqAppFilter(true, setOf(app)), MediaEqOptions.savedApps(prefs))
            compose.runOnIdle { ledger.close(411, app) }
            compose.onNodeWithText("Guardada · sin sesión").assertExists()
            compose.onNodeWithText("Global").performScrollTo().performClick()
            compose.onNodeWithText("Solo apps elegidas").assertDoesNotExist()
            compose.onNodeWithText("La selección de apps", substring = true).assertExists()
            assertEquals(EqRoute.GLOBAL, MediaEqOptions.route.value)
            compose.onNodeWithText("Sesión").performScrollTo().performClick()
            compose.onNodeWithText(app).performScrollTo().performClick()
            assertEquals(EqAppFilter(true), MediaEqOptions.savedApps(prefs))
            compose.onNodeWithText("Solo apps elegidas").performScrollTo().performClick()
            assertEquals(EqAppFilter(), MediaEqOptions.savedApps(prefs))
        } finally {
            ledger.close(411, app)
        }
    }

    @Test fun globalByDefaultPreservesAPreviouslyChosenRoute() {
        assertEquals(EqRoute.GLOBAL, MediaEqOptions.route.value)
        for (route in EqRoute.entries) {
            prefs.edit().putString("audio_route", route.name).commit()
            assertEquals(route, MediaEqOptions.savedRoute(prefs))
        }
        prefs.edit().putString("audio_route", "invalid").commit()
        assertEquals(EqRoute.AUTO, MediaEqOptions.savedRoute(prefs))
    }

    @Test fun omittedContentMeansMusicButMalformedOrGameContentIsRejected() {
        val receiver = MediaEqReceiver()
        val player = "example.player"
        val id = 134
        val intent = Intent(AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION)
            .putExtra(AudioEffect.EXTRA_AUDIO_SESSION, id)
            .putExtra(AudioEffect.EXTRA_PACKAGE_NAME, player)
        fun known() = MediaEqReceiver.sessions.belongsTo(id, setOf(player))
        try {
            receiver.onReceive(context, intent)
            assertTrue(known())
            receiver.onReceive(context, intent.putExtra(AudioEffect.EXTRA_CONTENT_TYPE, AudioEffect.CONTENT_TYPE_GAME))
            assertEquals(false, known())
            receiver.onReceive(context, intent.putExtra(AudioEffect.EXTRA_CONTENT_TYPE, "invalid"))
            assertEquals(false, known())
            receiver.onReceive(context, intent.putExtra(AudioEffect.EXTRA_CONTENT_TYPE, AudioEffect.CONTENT_TYPE_MOVIE))
            assertTrue(known())
        } finally {
            receiver.onReceive(context, intent.setAction(AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION))
        }
        assertEquals(false, known())
    }

    @Test fun routeChoiceAndPracticeGesturesDoNotStartAudioOrEditTheProfile() {
        val status = MediaEqState.status.value
        compose.setContent {
            MaterialTheme {
                Box(Modifier.verticalScroll(rememberScrollState())) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = true, reduceMotion = true)
                }
            }
        }
        for ((label, mode) in listOf("Global" to EqRoute.GLOBAL, "Sesión" to EqRoute.SESSION, "Auto" to EqRoute.AUTO)) {
            compose.onNodeWithText(label).performScrollTo().performClick()
            assertEquals(mode.name, prefs.getString("audio_route", null))
            assertEquals(mode, MediaEqOptions.route.value)
        }
        compose.onNodeWithContentDescription("Cómo usar Bandas").performScrollTo().performClick()
        compose.onNodeWithText("Probar gráfico").performScrollTo().performClick()
        compose.onNodeWithContentDescription("Zona de práctica").performScrollTo().performTouchInput {
            swipe(center, Offset(width * .8f, height * .8f), 300)
        }
        compose.onNodeWithText("Probar bandas").performScrollTo().performClick()
        compose.onNodeWithText("Aceptar").performClick()
        compose.runOnIdle {
            assertEquals(status, MediaEqState.status.value)
            assertEquals(MediaEqProfile.flat, MediaEqState.bands.value)
            assertEquals(false, MediaEqOptions.graph.value)
        }
    }

    @Test fun settingsHelpNeverMutatesTheRealProfileOrStartsAudio() {
        val before = MediaEqState.status.value
        val profile = MediaEqProfile.flat + MediaEqBand(500, -2)
        MediaEqState.update(context, profile)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.verticalScroll(rememberScrollState())) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = true, reduceMotion = true)
                }
            }
        }
        for (mode in listOf("Bandas", "Gráfico")) {
            compose.onNodeWithText(mode).performScrollTo().performClick()
            compose.onNodeWithContentDescription("Cómo usar $mode").performScrollTo().performClick()
            compose.onNodeWithText("Repetir").assertDoesNotExist()
            compose.onNodeWithText("Ejemplo sin audio", substring = true).assertExists()
            compose.onNodeWithText("Aceptar").performClick()
        }
        compose.runOnIdle {
            assertEquals(before, MediaEqState.status.value)
            assertEquals(MediaEqProfile.normalize(profile), MediaEqState.bands.value)
            assertTrue(prefs.getBoolean("graph", false))
            assertTrue(NamedEqPresets.open(context).snapshot.value.presets.isEmpty())
        }
    }

    @Test fun settingsGraphConsumesVerticalDragInsideScrollablePage() {
        val page = androidx.compose.foundation.ScrollState(0)
        compose.setContent {
            MaterialTheme {
                Box(Modifier.verticalScroll(page)) {
                    MediaEqControls(Color.Blue, Color.Black, advanced = true)
                }
            }
        }
        compose.onNodeWithText("Gráfico").performScrollTo().performClick()
        val canvas = compose.onNodeWithContentDescription(
            "Arrastra un punto a los lados para cambiar la frecuencia y arriba o abajo para cambiar la ganancia."
        ).performScrollTo().fetchSemanticsNode().boundsInRoot
        val left = with(compose.density) { 13.dp.toPx() }
        val x = canvas.left + left + (canvas.width - 2 * left) * MediaEqProfile.position(160)
        val y = canvas.center.y
        val initialOffset = page.value
        compose.onRoot().performTouchInput { swipe(Offset(x, y), Offset(x, y - 30f), 320) }
        compose.runOnIdle {
            assertTrue(MediaEqState.bands.value.first().db > 0)
            assertEquals(initialOffset, page.value)
        }
        compose.onNodeWithContentDescription("Deshacer el último cambio").performScrollTo().performClick()
        compose.runOnIdle { assertEquals(MediaEqProfile.flat, MediaEqState.bands.value) }
    }

    @Test fun eightToFiveToTenUsesOriginalDbByFrequencyAndRestoresTheProfile() {
        val hz = listOf(31, 63, 125, 250, 1000, 2000, 4000, 16000)
        val db = listOf(3.2f, 2.4f, 1.1f, -1.2f, -.5f, .7f, 1.3f, 2f)
        val source = hz.mapIndexed { i, f -> MediaEqBand(f, db[i], i in listOf(2, 4, 7)) }
        MediaEqState.update(context, source)
        fun resize(count: Int): List<MediaEqBand> {
            val preview = MediaEqState.adapted(MediaEqState.bands.value, count)
            MediaEqState.resize(context, count)
            assertEquals(preview, MediaEqState.bands.value)
            assertEquals(preview, MediaEqProfile.decode(prefs.getString("bands", null)))
            return preview
        }
        // Reference computed over all 20 anchored partitions in 0.1 dB steps.
        val five = resize(5)
        assertEquals(listOf(31, 125, 1000, 4000, 16000), five.map { it.hz })
        assertEquals(listOf(3.2f, 1.8f, -.7f, 1f, 2f), five.map { it.db })
        val ten = resize(10)
        assertEquals(listOf(31, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000), ten.map { it.hz })
        assertEquals(listOf(3.2f, 2.4f, 1.1f, -1.2f, -.5f, -.5f, .7f, 1.3f, 2f, 2f), ten.map { it.db })
        for (f in 20..16000) assertEquals(source.gainAt(f), ten.gainAt(f))
        assertEquals(source, resize(8))
    }

    @Test fun resizingIsReversibleUntilTheNextRealEdit() {
        val source = adaptBands(MediaEqProfile.flat, 8).mapIndexed { i, b -> b.copy(db = i * .5f) }
        MediaEqState.update(context, source)
        for (count in listOf(5, 3, 19, 7, 8)) {
            MediaEqState.resize(context, count)
            assertEquals(adaptBands(source, count), MediaEqState.bands.value)
        }
        assertEquals(source, MediaEqState.bands.value)
        MediaEqState.resize(context, 5)
        val edited = MediaEqState.bands.value.map { it.copy(db = -1.7f) }
        MediaEqState.update(context, edited)
        MediaEqState.resize(context, 8)
        assertEquals(adaptBands(edited, 8), MediaEqState.bands.value)
    }

    @Test fun sliderInProgressCannotOverwriteACurveLoadedFromAnotherPanel() {
        val gesture = EqGainGesture(160, true) { MediaEqState.persist(context) }
        gesture.preview(2f)
        val replacement = MediaEqProfile.preset(MediaEqPreset.BASS)
        MediaEqState.update(context, replacement)
        gesture.preview(4f)
        gesture.finish()
        assertEquals(replacement, MediaEqState.bands.value)
        assertEquals(replacement, MediaEqProfile.decode(prefs.getString("bands", null)))
        gesture.preview(4f)
        gesture.finish()
        assertEquals(4f, MediaEqState.bands.value.first().db, 0f)
    }

    @Test fun curveComparisonPreservesBothSidesAndRaisesNecessaryLimits() {
        val original = MediaEqProfile.flat
        val wide = List(20) { MediaEqBand(10000 + it, if (it == 0) -20f else -19.7f, quick = it < 3) }
        MediaEqOptions.compare(context, true)
        assertEquals(original, MediaEqState.bands.value)
        MediaEqState.update(context, wide)
        MediaEqOptions.compare(context, false)
        assertEquals(original, MediaEqState.bands.value)
        MediaEqOptions.setLimits(context, MediaEqLimits(3, 6))
        MediaEqOptions.compare(context, true)
        assertEquals(wide, MediaEqState.bands.value)
        assertEquals(MediaEqLimits(20, 20), MediaEqOptions.limits.value)
        MediaEqOptions.setLimits(context, MediaEqLimits(15, 15))
        assertEquals(MediaEqLimits(20, 20), MediaEqOptions.limits.value)
        assertEquals(wide, MediaEqProfile.decode(prefs.getString("bands", null)))
    }

    @Test fun exportAndImportRejectMalformedAndConflictingFilesAtomically() {
        val store = NamedEqPresets.open(context).also { it.load("Mi sonido") }
        val twenty = List(20) { MediaEqBand(10000 + it, if (it == 0) -20f else -19.7f, quick = it < 3) }
        assertTrue(store.saveNew("Día", twenty))
        assertTrue(store.saveNew("Noche", MediaEqProfile.flat))
        val bytes = MediaEqArchive.export(context)
        prefs.edit().clear().commit()
        assertEquals(2, MediaEqArchive.importFile(context, bytes))
        assertEquals(twenty, store.snapshot.value.presets.first().bands)
        assertEquals(0, MediaEqArchive.importFile(context, bytes))
        val invalid = bytes.decodeToString().replace("10000:-20", "10000:-99").encodeToByteArray()
        assertTrue(runCatching { MediaEqArchive.importFile(context, invalid) }.isFailure)
        assertTrue(runCatching { MediaEqArchive.importFile(context, ByteArray(MediaEqArchive.MAX_BYTES + 1)) }.isFailure)
        prefs.edit().clear().commit()
        store.load("Mi sonido")
        assertTrue(store.saveNew("NOCHE", twenty))
        val before = store.snapshot.value
        assertEquals(-1, MediaEqArchive.importFile(context, bytes))
        assertEquals(before, store.snapshot.value)
        assertEquals(MediaEqProfile.flat, MediaEqState.bands.value)
    }

    @Test fun shortDarkKeyboardKeepsLabelsReadableAndModesReachable() {
        val colors = darkColorScheme()
        MediaEqOptions.selectRoute(context, EqRoute.SESSION)
        MediaEqOptions.selectApps(context, EqAppFilter(true, setOf("example.player")))
        compose.setContent {
            MaterialTheme(colorScheme = colors) {
                CompositionLocalProvider(LocalContentColor provides Color.Black) {
                    Box(Modifier.size(320.dp, 178.dp)) {
                        MediaEqKeyboard(colors.primary, colors.onSurface, colors.surface, false, false)
                    }
                }
            }
        }
        compose.onNodeWithText("Sesión ▾", substring = true).performClick()
        for (label in listOf("Solo apps elegidas", "Detección con Shizuku", "example.player")) {
            val text = compose.onNodeWithText(label, useUnmergedTree = true)
            text.performScrollTo().assertIsDisplayed()
            val layouts = mutableListOf<TextLayoutResult>()
            text.performSemanticsAction(SemanticsActions.GetTextLayoutResult) { it(layouts) }
            assertEquals(colors.onSurface, layouts.single().layoutInput.style.color)
            compose.onNodeWithText("Volver").assertIsDisplayed()
            compose.onNodeWithText("Sesión").assertIsDisplayed()
        }
        compose.onNodeWithText("Global").performScrollTo().performClick()
        compose.onNodeWithText("Solo apps elegidas").assertDoesNotExist()
        compose.onNodeWithText("Volver").performClick()
        compose.onNodeWithText("Global ▾", substring = true).assertIsDisplayed()
        assertEquals(setOf("example.player"), MediaEqOptions.savedApps(prefs).packages)
    }
}
