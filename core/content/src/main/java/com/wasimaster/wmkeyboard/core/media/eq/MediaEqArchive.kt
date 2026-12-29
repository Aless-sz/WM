package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Context
import com.wasimaster.wmkeyboard.content.R
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/** A portable file contains only named curves, never sessions, credentials or device IDs. */
object MediaEqArchive {
    const val MAX_BYTES = 32 * 1024
    private const val FORMAT = "wm-keyboard-eq/1"

    @Serializable private data class Archive(val format: String, val presets: List<Entry>)
    @Serializable private data class Entry(val name: String, val bands: String)

    private fun open(context: Context): NamedEqPresets = NamedEqPresets.open(context).also {
        it.load(context.getString(R.string.wm_eq_mine))
    }

    fun export(context: Context): ByteArray {
        val presets = open(context).snapshot.value.presets
        require(presets.isNotEmpty())
        val entries = presets.map { Entry(it.name, MediaEqProfile.encode(it.bands)) }
        return Json.encodeToString(Archive(FORMAT, entries)).encodeToByteArray().also { require(it.size <= MAX_BYTES) }
    }

    /** Validate first, then append without changing the selected or currently playing curve. */
    fun importFile(context: Context, bytes: ByteArray): Int {
        require(bytes.size in 1..MAX_BYTES)
        val archive = Json.decodeFromString<Archive>(bytes.decodeToString(throwOnInvalidSequence = true))
        require(archive.format == FORMAT && archive.presets.size in 1..NamedEqPresets.MAX_PRESETS)
        val entries = archive.presets.map { entry ->
            require(entry.name.isNotBlank() && entry.name.length <= NamedEqPresets.MAX_NAME)
            require(entry.name.none { it.isISOControl() })
            val decoded = MediaEqProfile.decode(entry.bands)
            // A tolerant decoder restores old preferences. Never let it silently
            // repair a truncated, invalid or out-of-range external file.
            require(MediaEqProfile.encode(decoded) == entry.bands)
            NamedEqPreset(entry.name, decoded)
        }
        return open(context).merge(entries)
    }
}
