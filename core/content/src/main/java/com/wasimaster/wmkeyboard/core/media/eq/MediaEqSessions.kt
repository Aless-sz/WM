package com.wasimaster.wmkeyboard.core.media.eq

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
        output?.close(id)
    }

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
