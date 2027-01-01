package com.wasimaster.wmkeyboard.ime.ui

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.wasimaster.wmkeyboard.core.icons.symbols.outlined.Settings
import com.wasimaster.wmkeyboard.core.perf.IndicatorControls
import com.wasimaster.wmkeyboard.ime.KeyboardUiState
import com.wasimaster.wmkeyboard.ime.R

@Composable
internal fun IndicatorPanel(state: KeyboardUiState, onResources: () -> Unit, onClose: () -> Unit) {
    val kb = LocalKbTheme.current
    FullBleedTool(
        state,
        title = "",
        onClose = { if (IndicatorControls.current?.closeEditor() != true) onClose() },
        headerActions = {
            Text(
                stringResource(R.string.ime_tool_indicators),
                modifier = Modifier.weight(1f).padding(horizontal = 8.dp),
                color = kb.suggestionText, fontSize = 14.sp, fontWeight = FontWeight.Medium,
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            IconButton(onClick = onResources) {
                Icon(Icons.Outlined.Settings, stringResource(R.string.ime_tool_resources), tint = kb.secondaryText)
            }
        },
    ) {
        IndicatorControls.current?.Panel(kb.accent, kb.suggestionText, kb.secondaryText, kb.toolCircle)
    }
}
