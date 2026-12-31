package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Context
import android.content.pm.ApplicationInfo
import android.os.Process
import android.os.UserHandle
import com.wasimaster.wmkeyboard.core.shell.ShellAccess
import com.wasimaster.wmkeyboard.core.shell.ShellFeatures
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

internal fun canProbe(route: EqRoute, restricted: Boolean, optedIn: Boolean, master: Boolean, grant: Boolean) =
    route == EqRoute.SESSION && restricted && optedIn && master && grant

/** The shell returns only six fields for live players. Reject incomplete snapshots,
 * non-media uses, shared IDs and unresolved packages. Never guess from a notification. */
internal fun parsePlaybackRows(raw: String, owner: (Int) -> String?): Map<Int, String>? {
    if (raw.length > 12288) return null
    val rows = raw.trim().lines()
    if (rows.size !in 2..66 || rows.first() != "BEGIN" || rows.last() != "END") return null
    val results = mutableMapOf<Int, String>()
    val blocked = mutableSetOf<Int>()
    for (line in rows.drop(1).dropLast(1)) {
        val fields = line.split(' ')
        if (fields.size != 6) return null
        val uid = fields[0].toIntOrNull() ?: return null
        val id = fields[4].toIntOrNull() ?: return null
        if (id <= 0 || fields[1] != "started") continue
        if (fields[2] != "USAGE_MEDIA" || fields[3] !in mediaContent || fields[5] != "none") {
            blocked += id
            continue
        }
        val pkg = owner(uid)
        if (pkg.isNullOrBlank() || (id in results && results[id] != pkg)) blocked += id
        else results[id] = pkg
    }
    return results - blocked
}

private val mediaContent = setOf("CONTENT_TYPE_MUSIC", "CONTENT_TYPE_MOVIE", "CONTENT_TYPE_UNKNOWN", "CONTENT_TYPE_SPEECH")

internal data class ProbeSnapshot(val players: Map<Int, String> = emptyMap(), val failed: Boolean = false)

internal class EqSessionProbe(private val context: Context, private val changed: () -> Unit) {
    private val events = Channel<Unit>(Channel.CONFLATED)
    private var epoch = 0L
    private var active = false
    private var serial = 0L
    private var generations = emptyMap<Int, Long>()

    fun signal() {
        if (active) events.trySend(Unit)
    }

    fun start(scope: CoroutineScope) {
        scope.launch {
            combine(MediaEqOptions.route, MediaEqOptions.apps, MediaEqOptions.advanced,
                ShellFeatures.observeEnabled(context), ShellAccess.shizukuGranted) { route, filter, opted, master, granted ->
                if (route == EqRoute.SESSION && filter.enabled && opted && master) ShellAccess.init()
                canProbe(route, filter.enabled, opted, master, granted)
            }.distinctUntilChanged().collect {
                active = it
                epoch++
                if (it) signal() else publish(ProbeSnapshot())
            }
        }
        scope.launch {
            // One queued refresh for a burst. No polling, no queries on slider motion.
            for (event in events) {
                if (!active) continue
                if (!allowed()) continue
                val ticket = epoch
                val snapshot = withContext(Dispatchers.IO) {
                    val rows = ShellAccess.activePlaybackRows(context)
                    val packages = rows?.let { parsePlaybackRows(it, ::packageFor) }
                    ProbeSnapshot(packages.orEmpty(), packages == null)
                }
                if (active && epoch == ticket && allowed()) publish(snapshot)
                delay(1200)
            }
        }
    }

    private fun allowed() = canProbe(MediaEqOptions.route.value, MediaEqOptions.apps.value.enabled,
        MediaEqOptions.advanced.value, ShellFeatures.isEnabled(context), ShellAccess.shizukuGranted.value)

    private fun packageFor(uid: Int): String? = runCatching {
        if (uid <= 0 || UserHandle.getUserHandleForUid(uid) != Process.myUserHandle()) return null
        val pm = context.packageManager
        val pkg = pm.getPackagesForUid(uid)?.singleOrNull() ?: return null
        val info = pm.getApplicationInfo(pkg, 0)
        pkg.takeIf { it != context.packageName && info.uid == uid && info.category != ApplicationInfo.CATEGORY_GAME }
    }.getOrNull()

    private fun publish(next: ProbeSnapshot) {
        val prev = state.value
        if (next == prev) return
        generations = next.players.mapValues { (id, pkg) ->
            if (prev.players[id] == pkg) generations.getValue(id) else --serial
        }
        state.value = next
        changed()
    }

    fun supplement(direct: Map<Int, Long>, ledger: MediaEqSessions, filter: EqAppFilter): Map<Int, Long> {
        if (!active || !filter.enabled || generations.isEmpty() || direct.size >= 4 || !allowed()) return direct
        val result = direct.toMutableMap()
        for ((id, pkg) in state.value.players) {
            if (result.size == 4) break
            if (filter.allows(pkg) && !ledger.hasSession(id)) result[id] = generations.getValue(id)
        }
        return result
    }

    fun stop() {
        active = false
        epoch++
        events.close()
        state.value = ProbeSnapshot()
    }

    companion object {
        val state = MutableStateFlow(ProbeSnapshot())
    }
}
