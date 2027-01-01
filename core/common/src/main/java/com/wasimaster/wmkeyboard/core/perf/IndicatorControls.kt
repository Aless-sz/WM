package com.wasimaster.wmkeyboard.core.perf

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/** Installed by the edition that provides the overlay service. No sensor or window is opened here. */
interface IndicatorControls {
    /** False asks the IME to show the panel for a first selection or missing permission. */
    fun toggleVisibility(context: Context): Boolean

    /** Return true when Back consumed an in-panel preview. */
    fun closeEditor(): Boolean = false

    @Composable
    fun Panel(accent: Color, ink: Color, muted: Color, surface: Color)

    companion object {
        @Volatile
        var current: IndicatorControls? = null
            private set

        fun install(controls: IndicatorControls) {
            current = controls
        }
    }
}
