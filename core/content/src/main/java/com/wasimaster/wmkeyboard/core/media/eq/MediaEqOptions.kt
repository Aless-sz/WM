package com.wasimaster.wmkeyboard.core.media.eq

import android.content.Context
import android.content.SharedPreferences
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlin.math.roundToInt

/** Shared by Settings, the IME and its floating hosts. Mutations run on the UI thread. */
object MediaEqOptions {
    private var loaded: SharedPreferences? = null
    private val _route = MutableStateFlow(EqRoute.GLOBAL)
    internal val route = _route.asStateFlow()
    private val _apps = MutableStateFlow(EqAppFilter())
    internal val apps = _apps.asStateFlow()
    private val _limits = MutableStateFlow(MediaEqLimits())
    private val _advanced = MutableStateFlow(false)
    internal val advanced = _advanced.asStateFlow()

    internal fun setAdvanced(context: Context, on: Boolean) {
        load(context)
        prefs(context).edit().putBoolean("session_probe", on).apply()
        _advanced.value = on
    }

    private val _graph = MutableStateFlow(false)
    private val _preamp = MutableStateFlow(0f)
    private val _inB = MutableStateFlow(false)

    val limits = _limits.asStateFlow()
    val graph = _graph.asStateFlow()
    val preamp = _preamp.asStateFlow()
    internal val inB = _inB.asStateFlow()

    private fun prefs(context: Context) = context.getSharedPreferences("wm_media_eq", Context.MODE_PRIVATE)

    internal fun savedRoute(prefs: SharedPreferences): EqRoute {
        val stored = prefs.getString("audio_route", EqRoute.GLOBAL.name)
        return EqRoute.entries.firstOrNull { it.name == stored } ?: EqRoute.AUTO
    }

    internal fun savedApps(prefs: SharedPreferences) = EqAppFilter(
        prefs.getBoolean("restrict_session_apps", false),
        prefs.getStringSet("session_apps", emptySet()).orEmpty().toSet(),
    )

    internal fun selectApps(context: Context, filter: EqAppFilter) {
        load(context)
        if (filter == _apps.value) return
        prefs(context).edit()
            .putBoolean("restrict_session_apps", filter.enabled)
            .putStringSet("session_apps", filter.packages.toSet()).apply()
        _apps.value = filter
        MediaEqState.refresh?.invoke()
    }

    fun load(context: Context) {
        val prefs = prefs(context)
        if (prefs === loaded) return
        val count = prefs.getInt("max_bands", 8).takeIf { it in MediaEqLimits.bandChoices } ?: 8
        val gain = prefs.getInt("max_db", 6).takeIf { it in MediaEqLimits.gainChoices } ?: 6
        _limits.value = MediaEqLimits(count, gain).including(MediaEqProfile.decode(prefs.getString("bands", null)))
        _apps.value = savedApps(prefs)
        _advanced.value = prefs.getBoolean("session_probe", false)
        _route.value = savedRoute(prefs)
        _graph.value = prefs.getBoolean("graph", false)
        _preamp.value = prefs.getInt("preamp", 0).coerceIn(-20, 0).toFloat()
        _inB.value = prefs.getBoolean("comparison_b", false)
        loaded = prefs
    }

    internal fun selectRoute(context: Context, route: EqRoute) {
        load(context)
        if (_route.value == route && prefs(context).getString("audio_route", null) == route.name) return
        _route.value = route
        prefs(context).edit().putString("audio_route", route.name).apply()
        MediaEqState.refresh?.invoke()
    }

    fun showGraph(context: Context, graph: Boolean) {
        load(context)
        _graph.value = graph
        prefs(context).edit().putBoolean("graph", graph).apply()
    }

    fun include(context: Context, bands: List<MediaEqBand>) {
        load(context)
        val next = _limits.value.including(bands)
        if (next != _limits.value) setLimits(context, next)
    }

    internal fun setLimits(context: Context, limits: MediaEqLimits) {
        if (limits.including(MediaEqState.bands.value) != limits) return
        _limits.value = limits
        prefs(context).edit()
            .putInt("max_bands", limits.maxBands)
            .putInt("max_db", limits.maxDb).apply()
    }

    internal fun previewPreamp(db: Float) {
        _preamp.value = db.roundToInt().coerceIn(-20, 0).toFloat()
    }

    internal fun savePreamp(context: Context) {
        prefs(context).edit().putInt("preamp", _preamp.value.toInt()).apply()
    }

    // A and B compare curves at the same manual input gain. On the first
    // switch clone the current curve. Named presets are never overwritten.
    internal fun compare(context: Context, useB: Boolean) {
        load(context)
        if (_inB.value == useB) return
        val prefs = prefs(context)
        val current = MediaEqState.bands.value
        val other = prefs.getString("other_curve", null)?.let(MediaEqProfile::decode) ?: current
        val edit = prefs.edit().putString("other_curve", MediaEqProfile.encode(current))
            .putBoolean("comparison_b", useB)
            .putString("bands", MediaEqProfile.encode(other))
        NamedEqPresets.open(context).swapComparison(edit)
        _inB.value = useB
        MediaEqState.update(context, other)
    }
}
