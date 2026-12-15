package com.wasimaster.wmkeyboard.app.updates

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.core.os.ConfigurationCompat
import com.wasimaster.wmkeyboard.BuildConfig
import com.wasimaster.wmkeyboard.core.netlog.NetLog
import com.wasimaster.wmkeyboard.core.netlog.NetSource
import com.wasimaster.wmkeyboard.core.tools.ToolHttp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * The release notes of the version that is installed, as opposed to the one on
 * offer, which is [AppUpdater.releaseNotes]'s job.
 *
 * The "Updated to" notification says "Tap to see what changed" on every
 * channel, Play and F-Droid included, where no updater has notes to hand. So
 * these come from the APK itself first: the build copies
 * `release-notes/<versionName>.md` into the assets (`bundleReleaseNotes` in
 * `app/build.gradle.kts`). A build cut before its notes were written has no
 * asset, and then the same file is read from the version's tag in the repo.
 */
internal object InstalledReleaseNotes {

    /** Where `bundleReleaseNotes` puts this version's notes in the assets. */
    const val ASSET = "release-notes.md"

    /** This version's notes, or an empty string when there are none anywhere. */
    suspend fun load(context: Context, language: String? = null): String = withContext(Dispatchers.IO) {
        val spanish = if (language == "es") {
            // The bundled translation is trusted build content and can be longer
            // than the cap on remote notes. Keep the entire installed changelog.
            bundled(context, "release-notes-es/${BuildConfig.VERSION_NAME}.md", MAX_BUNDLED_TRANSLATION_CHARS)
        } else {
            null
        }
        spanish ?: bundled(context, ASSET) ?: fetched() ?: ""
    }

    private const val MAX_BUNDLED_TRANSLATION_CHARS = 48_000

    private fun bundled(
        context: Context,
        asset: String,
        maxChars: Int = GithubReleases.MAX_NOTES_CHARS,
    ): String? = runCatching {
        context.assets.open(asset).bufferedReader().use { it.readText() }
    }.getOrNull()?.trim()?.take(maxChars)?.takeIf { it.isNotBlank() }

    private fun fetched(): String? = runCatching {
        val url = GithubReleases.releaseNotesUrl("v" + BuildConfig.VERSION_NAME, BuildConfig.VERSION_NAME)
        ToolHttp.get(url, source = NetSource.UPDATES, route = NetLog.pathOf(url), background = false)
    }.getOrNull()?.trim()?.take(GithubReleases.MAX_NOTES_CHARS)?.takeIf { it.isNotBlank() }
}

/** [ReleaseNotesDialog] for the installed version: a bar while they load, then the notes. */
@Composable
internal fun InstalledReleaseNotesDialog(onDismiss: () -> Unit) {
    val context = LocalContext.current
    val language = ConfigurationCompat.getLocales(LocalConfiguration.current)[0]?.language
    val notes by produceState<String?>(null, language) {
        value = InstalledReleaseNotes.load(context.applicationContext, language)
    }
    ReleaseNotesDialog(version = BuildConfig.VERSION_NAME, notes = notes, onDismiss = onDismiss)
}
