package com.wasimaster.wmkeyboard.app.updates

import java.io.DataInputStream
import java.io.File
import java.util.zip.ZipFile

/** EQ releases use the full Android versionCode, unlike upstream's per-ABI numbering. */
internal object PulsoReleases {
    const val PACKAGE = "com.wasimaster.wmkeyboard.eqpulso"
    const val REPO = "Aless-sz/WM"
    const val LIST_URL = "https://api.github.com/repos/$REPO/releases?per_page=30"
    const val LIST_PAGE = "https://github.com/$REPO/releases"
    const val SUMS = "SHA256SUMS"
    const val CERTIFICATE = "14a4b92aebf7725b6a928367f446ab495b6fc99eafdaafd79080a8981508329a"
    private const val ABI = "arm64-v8a"
    private const val MAX_SIZE = 1024L * 1024 * 1024
    private val tagPattern = Regex("wm-eq-([1-9][0-9]{2,9})")
    private val apk = Regex("""WM-Keyboard-EQ-([1-9][0-9]{2,9})-arm64\.apk""")

    fun notes(code: Int): String =
        "https://raw.githubusercontent.com/$REPO/wm-eq-$code/release-notes/wm-eq-$code.md"

    fun fileCode(name: String): Int? = apk.matchEntire(name)?.groupValues?.get(1)?.toIntOrNull()

    /** Also guard persisted offers, including offers saved by version 550 for another repository. */
    fun accepts(candidate: UpdateCandidate, installed: Int, abis: List<String>): Boolean = with(candidate) {
        ABI in abis && versionCode >= 560 && versionCode > installed &&
            tag == "wm-eq-$versionCode" && versionName == "EQ $versionCode" &&
            fileCode(assetName) == versionCode && sizeBytes in 1..MAX_SIZE &&
            url == "$LIST_PAGE/download/$tag/$assetName" && releaseUrl == "$LIST_PAGE/tag/$tag" &&
            (sha256 == null || ReleaseAssets.sha256Of("sha256:$sha256") == sha256)
    }

    fun choose(
        releases: List<GithubRelease>,
        installed: Int,
        abis: List<String>,
        includePrereleases: Boolean,
    ): UpdateCandidate? = releases.asSequence()
        .filterNot { it.draft || (it.prerelease && !includePrereleases) }
        .mapNotNull { release ->
            val code = tagPattern.matchEntire(release.tagName)?.groupValues?.get(1)?.toIntOrNull()
                ?: return@mapNotNull null
            val asset = release.assets.singleOrNull { fileCode(it.name) == code }
                ?: return@mapNotNull null
            val digest = ReleaseAssets.sha256Of(asset.digest)
            if (digest == null && (asset.digest != null || release.assets.singleOrNull {
                    it.name == SUMS && it.browserDownloadUrl == "$LIST_PAGE/download/${release.tagName}/$SUMS"
                } == null)
            ) return@mapNotNull null
            UpdateCandidate(
                versionCode = code,
                versionName = "EQ $code",
                tag = release.tagName,
                assetName = asset.name,
                url = asset.browserDownloadUrl,
                sizeBytes = asset.size,
                sha256 = digest,
                publishedAtMillis = ReleaseAssets.publishedAtMillis(release.publishedAt),
                releaseUrl = "$LIST_PAGE/tag/${release.tagName}",
            ).takeIf { accepts(it, installed, abis) }
        }.maxByOrNull { it.versionCode }

    /** Verify actual native payload, including ELF class, byte order and e_machine (AArch64). */
    fun isArm64(file: File): Boolean = runCatching {
        ZipFile(file).use { zip ->
            val header = ByteArray(20)
            val libraries = zip.entries().asSequence().filter { it.name.startsWith("lib/") && it.name.endsWith(".so") }
            var count = 0
            libraries.all { entry ->
                count++
                if (!entry.name.startsWith("lib/$ABI/") || entry.name.count { it == '/' } != 2) return@all false
                DataInputStream(zip.getInputStream(entry)).use { it.readFully(header) }
                header[0].toInt() == 127 && header[1].toInt() == 'E'.code &&
                    header[2].toInt() == 'L'.code && header[3].toInt() == 'F'.code &&
                    header[4].toInt() == 2 && header[5].toInt() == 1 &&
                    header[18] == 183.toByte() && header[19].toInt() == 0
            } && count > 0
        }
    }.getOrDefault(false)
}
