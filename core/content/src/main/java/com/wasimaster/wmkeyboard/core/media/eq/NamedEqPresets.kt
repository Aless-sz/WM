package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.lang.ref.WeakReference
import java.text.Normalizer
import java.util.Locale
import java.util.WeakHashMap

internal data class NamedEqPreset(val name: String, val bands: List<MediaEqBand>)
internal data class NamedEqPresetsSnapshot(
    val presets: List<NamedEqPreset> = emptyList(),
    val selectedName: String? = null,
) {
    val selected: NamedEqPreset? get() = presets.firstOrNull { it.name == selectedName }
}

/** Capture exactly what the user saw before a second editor can change it. */
internal data class EqDraft(
    val curve: List<MediaEqBand>,
    val selected: NamedEqPreset?,
    val sideB: Boolean,
) {
    fun current(store: NamedEqPresets) = curve == MediaEqState.bands.value &&
        sideB == MediaEqOptions.inB.value && selected == store.snapshot.value.selected

    fun confirm(store: NamedEqPresets, target: NamedEqPreset): Boolean =
        current(store) && if (target == selected) store.updateSelected(target, curve)
        else store.replaceConfirmed(target, curve)
}

/** The keyboard's original favorite is intentionally a separate, single quick slot. */
internal class NamedEqPresets(private val prefs: SharedPreferences) {
    private val _snapshot = MutableStateFlow(NamedEqPresetsSnapshot())
    val snapshot = _snapshot.asStateFlow()

    private var loaded = false

    enum class InvalidName { EMPTY, TOO_LONG, DUPLICATE, FULL }

    fun load(legacyName: String) = synchronized(WRITE_LOCK) {
        migrateIfNeeded(legacyName)
        readCurrent()
        loaded = true
    }

    // Quick-save must copy any pre-upgrade favorite before replacing that slot.
    fun saveQuick(legacyName: String, bands: List<MediaEqBand>) = synchronized(WRITE_LOCK) {
        migrateIfNeeded(legacyName)
        prefs.edit().putString(FAVORITE, MediaEqProfile.encode(bands)).apply()
    }

    fun saveNew(name: String, bands: List<MediaEqBand>): Boolean = synchronized(WRITE_LOCK) {
        if (!loaded) return@synchronized false
        val current = readCurrent()
        if (validateName(name, current.presets) != null) return@synchronized false
        val preset = NamedEqPreset(normalizeName(name), MediaEqProfile.normalize(bands))
        write(current.presets + preset, preset.name)
        true
    }

    /** The caller supplies the exact preset whose update the user just confirmed. */
    fun updateSelected(expected: NamedEqPreset, bands: List<MediaEqBand>): Boolean = synchronized(WRITE_LOCK) {
        if (!loaded) return@synchronized false
        val current = readCurrent()
        if (current.selected != expected) return@synchronized false
        val replacement = expected.copy(bands = MediaEqProfile.normalize(bands))
        write(current.presets.map { if (it.name == expected.name) replacement else it }, expected.name)
        true
    }

    // Confirm against the exact entry shown by the pad. Do not change selection
    // merely for typing a duplicate name or cancelling the confirmation.
    fun replaceConfirmed(expected: NamedEqPreset, bands: List<MediaEqBand>): Boolean = synchronized(WRITE_LOCK) {
        if (!loaded) return@synchronized false
        val current = readCurrent()
        if (expected !in current.presets) return@synchronized false
        val replacement = expected.copy(bands = MediaEqProfile.normalize(bands))
        write(current.presets.map { if (it == expected) replacement else it }, expected.name)
        true
    }

    /** Rename in place. Both A/B selections refer to names, not positions in the list. */
    fun renameConfirmed(expected: NamedEqPreset, raw: String): Boolean = synchronized(WRITE_LOCK) {
        if (!loaded) return@synchronized false
        val current = readCurrent()
        if (expected !in current.presets || validateName(raw, current.presets - expected) != null) {
            return@synchronized false
        }
        val name = normalizeName(raw)
        val next = current.presets.map { if (it == expected) it.copy(name = name) else it }
        write(next, if (current.selected == expected) name else current.selectedName, expected.name, name)
        true
    }

    // Re-read under the same lock as imports and updates. Never apply a different curve on deletion.
    fun deleteConfirmed(expected: NamedEqPreset): Boolean = synchronized(WRITE_LOCK) {
        if (!loaded) return@synchronized false
        val current = readCurrent()
        if (expected !in current.presets) return@synchronized false
        write(current.presets - expected, current.selectedName?.takeUnless { it == expected.name }, expected.name)
        true
    }

    fun select(name: String?): NamedEqPreset? = synchronized(WRITE_LOCK) {
        if (!loaded) return@synchronized null
        val current = readCurrent()
        val next = name?.let { target -> current.presets.firstOrNull { it.name == target } }
        if (name != null && next == null) return@synchronized null
        if (current.selectedName != next?.name) {
            prefs.edit().putString(SELECTED, next?.name).apply()
            _snapshot.value = current.copy(selectedName = next?.name)
        }
        next
    }

    // Change the curve and its named selection together, including on process restart.
    fun swapComparison(edit: SharedPreferences.Editor) = synchronized(WRITE_LOCK) {
        val current = readCurrent()
        val other = prefs.getString("other_named_preset", null)
            ?.takeIf { name -> current.presets.any { it.name == name } }
        edit.putString("other_named_preset", current.selectedName).putString(SELECTED, other).apply()
        _snapshot.value = current.copy(selectedName = other)
    }

    /** One transaction. A conflicting name or insufficient room leaves every preset untouched. */
    internal fun merge(imported: List<NamedEqPreset>): Int = synchronized(WRITE_LOCK) {
        check(loaded)
        val current = readCurrent()
        val combined = current.presets.toMutableList()
        for (entry in imported) {
            if (entry in combined) continue
            if (validateName(entry.name, combined) != null) return@synchronized -1
            combined.add(entry.copy(name = normalizeName(entry.name)))
        }
        val added = combined.size - current.presets.size
        if (added > 0) write(combined, current.selectedName)
        added
    }

    private fun migrateIfNeeded(legacyName: String) {
        if (prefs.contains(PRESETS)) return
        val migrated = prefs.getString(FAVORITE, null)?.let {
            listOf(NamedEqPreset(legacyName, MediaEqProfile.decode(it)))
        }.orEmpty()
        // An empty array also marks migration complete. Keep the original quick slot.
        write(migrated, null)
    }

    private fun readCurrent(): NamedEqPresetsSnapshot {
        val presets = decode(prefs.getString(PRESETS, null))
        val selected = prefs.getString(SELECTED, null)?.takeIf { name -> presets.any { it.name == name } }
        return NamedEqPresetsSnapshot(presets, selected).also { _snapshot.value = it }
    }

    private fun write(
        presets: List<NamedEqPreset>, selected: String?, previousName: String? = null, newName: String? = null,
    ) {
        val json = JSONArray()
        presets.forEach { preset ->
            json.put(JSONObject().put("name", preset.name).put("bands", MediaEqProfile.encode(preset.bands)))
        }
        val edit = prefs.edit().putString(PRESETS, json.toString()).putString(SELECTED, selected)
        if (previousName != null && prefs.getString("other_named_preset", null) == previousName) {
            edit.putString("other_named_preset", newName)
        }
        edit.apply()
        _snapshot.value = NamedEqPresetsSnapshot(presets, selected)
    }

    companion object {
        private const val FAVORITE = "favorite"
        private val WRITE_LOCK = Any()
        private val STORES = WeakHashMap<SharedPreferences, WeakReference<NamedEqPresets>>()
        private const val PRESETS = "named_presets_v1"
        private const val SELECTED = "named_preset_selected_v1"
        const val MAX_NAME = 40
        const val MAX_PRESETS = 24

        fun open(context: Context): NamedEqPresets = synchronized(WRITE_LOCK) {
            val prefs = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)
            STORES[prefs]?.get() ?: NamedEqPresets(prefs).also {
                STORES[prefs] = WeakReference(it)
            }
        }

        private fun normalizeName(raw: String): String = Normalizer.normalize(raw.trim(), Normalizer.Form.NFC)

        private fun nameKey(raw: String): String = normalizeName(normalizeName(raw).lowercase(Locale.ROOT))

        fun matching(raw: String, presets: List<NamedEqPreset>): NamedEqPreset? =
            presets.firstOrNull { nameKey(it.name) == nameKey(raw) }

        fun validateName(raw: String, presets: List<NamedEqPreset>): InvalidName? {
            val name = normalizeName(raw)
            return when {
                name.isEmpty() -> InvalidName.EMPTY
                name.length > MAX_NAME -> InvalidName.TOO_LONG
                matching(name, presets) != null -> InvalidName.DUPLICATE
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
                // Preserve names already on disk, including canonically equivalent spellings
                // accepted by older builds. NFC uniqueness applies to new saves, not to loading.
                if (bands.isNotBlank() && name.isNotEmpty() && name.length <= MAX_NAME &&
                    result.none { it.name.lowercase(Locale.ROOT) == name.lowercase(Locale.ROOT) }
                ) {
                    result += NamedEqPreset(name, MediaEqProfile.decode(bands))
                }
            }
            return result
        }
    }
}
