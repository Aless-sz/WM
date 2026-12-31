package com.wasimaster.wmkeyboard.core.settings

/** Whether the history may show its entity chips before search/fold gating (#1848). */
fun ClipboardSettings.showsEntityChips(): Boolean =
    detectEntities && (!entityIcons || entityIconsKeepChips)
