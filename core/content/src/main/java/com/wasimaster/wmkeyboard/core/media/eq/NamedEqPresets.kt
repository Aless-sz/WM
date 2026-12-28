package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

internal data class NamedEqPreset(val name: String, val bands: List<MediaEqBand>)
internal data class NamedEqPresetsSnapshot(
    val presets: List<NamedEqPreset> = emptyList(),
    val selectedName: String? = null,
) {
    val selected: NamedEqPreset? get() = presets.firstOrNull { it.name == selectedName }
}

/** The keyboard's original favorite is intentionally a separate, single quick slot. */
internal class NamedEqPresets(private val prefs: SharedPreferences) {
    private val _snapshot = MutableStateFlow(NamedEqPresetsSnapshot())
    val snapshot = _snapshot.asStateFlow()

    private var loaded = false

    enum class InvalidName { EMPTY, TOO_LONG, DUPLICATE, FULL }

    fun load(legacyName: String) {
        if (!prefs.contains(PRESETS)) {
            val migrated = prefs.getString("favorite", null)?.let {
                listOf(NamedEqPreset(legacyName, MediaEqProfile.decode(it)))
            }.orEmpty()
            // An empty array also marks migration complete. Keep the original quick slot.
            write(migrated, null)
        } else {
            val presets = decode(prefs.getString(PRESETS, null))
            val selected = prefs.getString(SELECTED, null)?.takeIf { name -> presets.any { it.name == name } }
            _snapshot.value = NamedEqPresetsSnapshot(presets, selected)
        }
        loaded = true
    }

    fun saveNew(name: String, bands: List<MediaEqBand>): Boolean {
        if (!loaded) return false
        val current = snapshot.value
        if (validateName(name, current.presets) != null) return false
        val preset = NamedEqPreset(name.trim(), MediaEqProfile.normalize(bands))
        write(current.presets + preset, preset.name)
        return true
    }

    /** The caller supplies the exact preset whose update the user just confirmed. */
    fun updateSelected(expected: NamedEqPreset, bands: List<MediaEqBand>): Boolean {
        if (!loaded) return false
        val current = snapshot.value
        if (current.selected != expected) return false
        val replacement = expected.copy(bands = MediaEqProfile.normalize(bands))
        write(current.presets.map { if (it.name == expected.name) replacement else it }, expected.name)
        return true
    }

    fun select(name: String?): NamedEqPreset? {
        if (!loaded) return null
        val current = snapshot.value
        val next = name?.let { target -> current.presets.firstOrNull { it.name == target } }
        if (name != null && next == null) return null
        if (current.selectedName != next?.name) {
            prefs.edit().putString(SELECTED, next?.name).apply()
            _snapshot.value = current.copy(selectedName = next?.name)
        }
        return next
    }

    private fun write(presets: List<NamedEqPreset>, selected: String?) {
        val json = JSONArray()
        presets.forEach { preset ->
            json.put(JSONObject().put("name", preset.name).put("bands", MediaEqProfile.encode(preset.bands)))
        }
        prefs.edit().putString(PRESETS, json.toString()).putString(SELECTED, selected).apply()
        _snapshot.value = NamedEqPresetsSnapshot(presets, selected)
    }

    companion object {
        private const val PRESETS = "named_presets_v1"
        private const val SELECTED = "named_preset_selected_v1"
        const val MAX_NAME = 40
        const val MAX_PRESETS = 24

        fun open(context: Context): NamedEqPresets = NamedEqPresets(
            context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE),
        )

        fun validateName(raw: String, presets: List<NamedEqPreset>): InvalidName? {
            val name = raw.trim()
            return when {
                name.isEmpty() -> InvalidName.EMPTY
                name.length > MAX_NAME -> InvalidName.TOO_LONG
                presets.any { it.name.lowercase(Locale.ROOT) == name.lowercase(Locale.ROOT) } -> InvalidName.DUPLICATE
                presets.size >= MAX_PRESETS -> InvalidName.FULL
                else -> null
            }
        }

        private fun decode(encoded: String?): List<NamedEqPreset> {
            val json = runCatching { JSONArray(encoded.orEmpty()) }.getOrNull() ?: return emptyList()
            val result = mutableListOf<NamedEqPreset>()
            for (index in 0 until minOf(MAX_PRESETS, json.length())) {
                val item = json.optJSONObject(index) ?: continue
                val name = item.optString("name").trim()
                val bands = item.optString("bands")
                if (bands.isNotBlank() && validateName(name, result) == null) {
                    result += NamedEqPreset(name, MediaEqProfile.decode(bands))
                }
            }
            return result
        }
    }
}
