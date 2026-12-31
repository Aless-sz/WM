package com.wasimaster.wmkeyboard.core.media.eq

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow

/** Only applied to direct sessions. An empty selection must never mean "all". */
internal data class EqAppFilter(val enabled: Boolean = false, val packages: Set<String> = emptySet()) {
    fun allows(player: String) = !enabled || player in packages

    fun select(sessions: Map<Int, Long>, ledger: MediaEqSessions): Map<Int, Long> =
        if (enabled) sessions.filterKeys { ledger.belongsTo(it, packages) } else sessions
}

/**
 * Main-thread ledger of the player's OPEN/CLOSE events. Lives in RAM for the
 * process lifetime. An effect belongs to the service, never to the keyboard.
 * Do not save IDs across process death: Android can reuse them.
 */
internal class MediaEqSessions {
    interface Output {
        fun open(id: Int)
        fun close(id: Int)
    }

    private val music = mutableMapOf<Int, String>()
    // Surface only currently announced packages. No installed-app scan or playback history.
    private val _announced = MutableStateFlow(emptySet<String>())
    val announced = _announced.asStateFlow()
    private val hints = mutableSetOf<Int>()
    private var output: Output? = null

    fun open(id: Int, player: String, isMusic: Boolean) {
        if (id <= 0 || player.isBlank() || player.length > 255) return
        if (!isMusic) {
            close(id, player)
            return
        }
        // A real OPEN supersedes a controller hint for the same player.
        if (music[id] == player) hints.remove(id)
        if (id in music || music.size >= 4) return
        music[id] = player
        _announced.value = music.values.toSet()
        output?.open(id)
    }

    fun hint(id: Int, player: String) {
        if (id in music) return
        open(id, player, true)
        if (music[id] == player) hints.add(id)
    }

    fun removeHint(id: Int, player: String) {
        if (id in hints) close(id, player)
    }

    fun close(id: Int, player: String) {
        if (music[id] != player) return
        hints.remove(id)
        music.remove(id)
        _announced.value = music.values.toSet()
        output?.close(id)
    }

    fun hasSession(id: Int): Boolean = id in music

    fun belongsTo(id: Int, players: Set<String>): Boolean = music[id] in players

    fun start(next: Output) {
        if (output === next) return
        output?.let { stop(it) }
        output = next
        music.keys.forEach(next::open)
    }

    fun stop(previous: Output) {
        if (output !== previous) return
        output = null
        music.keys.forEach(previous::close)
    }
}

/**
 * Announcements can outlive playback (e.g. a paused music app while a video plays).
 * Retain those IDs for resume, but route only to the currently playing packages
 * when known. Without controller access, trust explicit music announcements.
 */
internal class EqSessionTargets(
    private val ledger: MediaEqSessions,
    private val changed: (Map<Int, Long>) -> Unit,
) : MediaEqSessions.Output {
    private val sessions = mutableMapOf<Int, Long>()
    private var generation = 0L
    private var players: Set<String>? = null
    private var hint: Pair<Int, String>? = null
    private var last: Map<Int, Long>? = null

    override fun open(id: Int) {
        sessions[id] = ++generation
        publish()
    }

    override fun close(id: Int) {
        sessions.remove(id)
        publish()
    }

    fun update(active: Set<String>, next: Pair<Int, String>?) {
        if (players == active && hint == next) return
        // One observation may remove a hint and supply its replacement.
        // Suppress intermediate output so the global mix never fills that gap.
        players = null
        if (next != hint) {
            hint?.let { ledger.removeHint(it.first, it.second) }
            hint = next
            next?.let { ledger.hint(it.first, it.second) }
        }
        players = active
        publish()
    }

    // Allow time for the initial controller read before attempting the mix.
    fun ready() {
        if (players == null) update(emptySet(), null)
    }

    private fun publish() {
        val active = players ?: return
        val visible = sessions.filterKeys { active.isEmpty() || ledger.belongsTo(it, active) }
        if (last == visible) return
        last = visible
        changed(visible)
    }

    fun stop() {
        players = null
        ledger.stop(this)
        hint?.let { ledger.removeHint(it.first, it.second) }
        hint = null
        last = null
    }
}
