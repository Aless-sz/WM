package com.wasimaster.wmkeyboard.ime

/** A single return point, not a history of editors or captured text. */
internal fun ToolboxUi.panelDestination(
    current: PanelMode,
    requested: PanelMode,
    back: Boolean,
): Pair<PanelMode, ToolboxUi> {
    if (current == requested) {
        if (back && origin != null && origin.tool == current) return PanelMode.TOOLBOX to origin.view
        return PanelMode.NONE to ToolboxUi()
    }
    if (requested == PanelMode.NONE || requested == PanelMode.TOOLBOX) return requested to ToolboxUi()
    if (current == PanelMode.TOOLBOX) {
        val view = if (nameDraft == null && origin == null) this else copy(nameDraft = null, origin = null)
        return requested to ToolboxUi(origin = ToolboxOrigin(requested, view))
    }
    // Explicit round trips already handled by these tools. An unrelated
    // shortcut replaces the tool instead, so it must forget the breadcrumb.
    val nested = origin != null && when {
        current == PanelMode.FILES -> requested == origin.tool ||
            (requested == PanelMode.CAMERA && origin.tool == PanelMode.WEB_SEARCH)
        requested == PanelMode.FILES -> true
        origin.tool == PanelMode.WEB_SEARCH ->
            (current == PanelMode.WEB_SEARCH && requested == PanelMode.CAMERA) ||
                (current == PanelMode.CAMERA && requested == PanelMode.WEB_SEARCH)
        origin.tool == PanelMode.NOTES ->
            (current == PanelMode.NOTES && requested == PanelMode.NOTES_VAULT) ||
                (current == PanelMode.NOTES_VAULT && requested == PanelMode.NOTES)
        else -> false
    }
    return requested to if (nested) this else ToolboxUi()
}
