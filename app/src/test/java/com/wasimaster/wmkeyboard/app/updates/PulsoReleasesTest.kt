package com.wasimaster.wmkeyboard.app.updates

import java.io.File
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PulsoReleasesTest {
    private val arm = listOf("arm64-v8a", "armeabi-v7a")
    private val digest = "ab".repeat(32)

    private fun release(code: Int): GithubRelease {
        val tag = "wm-eq-$code"
        val name = "WM-Keyboard-EQ-$code-arm64.apk"
        val url = "https://github.com/Aless-sz/WM/releases/download/$tag/$name"
        return GithubRelease(tagName = tag, assets = listOf(GithubAsset(name, 250000000, "sha256:$digest", url)))
    }

    private fun choose(vararg releases: GithubRelease) = PulsoReleases.choose(releases.toList(), 550, arm, false)

    @Test fun pulso574Updates570Through573Directly() {
        for (installed in 570..573) {
            val next = checkNotNull(PulsoReleases.choose(listOf(release(573), release(574)), installed, arm, false))
            assertEquals("WM-Keyboard-EQ-574-arm64.apk", next.assetName)
            assertTrue(PulsoReleases.accepts(next, installed, arm))
            assertFalse(PulsoReleases.accepts(next, 574, arm))
            assertNull(PulsoReleases.choose(listOf(release(574)), installed, listOf("x86_64"), false))
        }
    }

    @Test fun pulso573Updates570Through572Directly() {
        for (installed in 570..572) {
            val next = checkNotNull(PulsoReleases.choose(listOf(release(572), release(573)), installed, arm, false))
            assertEquals("WM-Keyboard-EQ-573-arm64.apk", next.assetName)
            assertTrue(PulsoReleases.accepts(next, installed, arm))
            assertFalse(PulsoReleases.accepts(next, 573, arm))
            assertNull(PulsoReleases.choose(listOf(release(573)), installed, listOf("x86_64"), false))
        }
    }

    @Test fun pulso572Updates570Or571Directly() {
        for (installed in listOf(570, 571)) {
            val next = checkNotNull(PulsoReleases.choose(listOf(release(571), release(572)), installed, arm, false))
            assertEquals("WM-Keyboard-EQ-572-arm64.apk", next.assetName)
            assertTrue(PulsoReleases.accepts(next, installed, arm))
            assertFalse(PulsoReleases.accepts(next, 572, arm))
            assertNull(PulsoReleases.choose(listOf(release(572)), installed, listOf("x86_64"), false))
        }
    }

    @Test fun pulso571Updates570OnlyOnArm64() {
        val releases = listOf(release(570), release(571))
        val next = checkNotNull(PulsoReleases.choose(releases, 570, arm, false))
        assertEquals("WM-Keyboard-EQ-571-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 570, arm))
        assertFalse(PulsoReleases.accepts(next, 571, arm))
        assertNull(PulsoReleases.choose(releases, 570, listOf("x86_64"), false))
    }

    @Test fun pulso570Updates569OnlyOnArm64() {
        val releases = listOf(release(569), release(570))
        val next = checkNotNull(PulsoReleases.choose(releases, 569, arm, false))
        assertEquals("WM-Keyboard-EQ-570-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 569, arm))
        assertFalse(PulsoReleases.accepts(next, 570, arm))
        assertNull(PulsoReleases.choose(releases, 569, listOf("x86_64"), false))
    }

    @Test fun pulso569Updates568OnlyOnArm64() {
        val releases = listOf(release(568), release(569))
        val next = checkNotNull(PulsoReleases.choose(releases, 568, arm, false))
        assertEquals("WM-Keyboard-EQ-569-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 568, arm))
        assertFalse(PulsoReleases.accepts(next, 569, arm))
        assertNull(PulsoReleases.choose(releases, 568, listOf("x86_64"), false))
    }

    @Test fun pulso568Updates567OnlyOnArm64() {
        val releases = listOf(release(567), release(568))
        val next = checkNotNull(PulsoReleases.choose(releases, 567, arm, false))
        assertEquals("WM-Keyboard-EQ-568-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 567, arm))
        assertFalse(PulsoReleases.accepts(next, 568, arm))
        assertNull(PulsoReleases.choose(releases, 567, listOf("x86_64"), false))
    }

    @Test fun pulso567Updates566OnlyOnArm64() {
        val releases = listOf(release(566), release(567))
        val next = checkNotNull(PulsoReleases.choose(releases, 566, arm, false))
        assertEquals("WM-Keyboard-EQ-567-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 566, arm))
        assertFalse(PulsoReleases.accepts(next, 567, arm))
        assertNull(PulsoReleases.choose(releases, 566, listOf("x86_64"), false))
    }

    @Test fun pulso566Updates565OnlyOnArm64() {
        val releases = listOf(release(565), release(566))
        val next = checkNotNull(PulsoReleases.choose(releases, 565, arm, false))
        assertEquals("WM-Keyboard-EQ-566-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 565, arm))
        assertFalse(PulsoReleases.accepts(next, 566, arm))
        assertNull(PulsoReleases.choose(releases, 565, listOf("x86_64"), false))
    }

    @Test fun pulso565Updates564OnlyOnArm64() {
        val releases = listOf(release(564), release(565))
        val next = checkNotNull(PulsoReleases.choose(releases, 564, arm, false))
        assertEquals("WM-Keyboard-EQ-565-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 564, arm))
        assertFalse(PulsoReleases.accepts(next, 565, arm))
        assertNull(PulsoReleases.choose(releases, 564, listOf("x86_64"), false))
    }

    @Test fun pulso564Updates563OnlyOnArm64() {
        val releases = listOf(release(563), release(564))
        val next = checkNotNull(PulsoReleases.choose(releases, 563, arm, false))
        assertEquals("WM-Keyboard-EQ-564-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 563, arm))
        assertFalse(PulsoReleases.accepts(next, 564, arm))
        assertNull(PulsoReleases.choose(releases, 563, listOf("x86_64"), false))
    }

    @Test fun pulso563Updates562OnlyOnArm64() {
        val releases = listOf(release(562), release(563))
        val next = checkNotNull(PulsoReleases.choose(releases, 562, arm, false))
        assertEquals("WM-Keyboard-EQ-563-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 562, arm))
        assertFalse(PulsoReleases.accepts(next, 563, arm))
        assertNull(PulsoReleases.choose(releases, 562, listOf("x86_64"), false))
    }

    @Test fun pulso562Updates561OnlyOnArm64() {
        val releases = listOf(release(561), release(562))
        val next = checkNotNull(PulsoReleases.choose(releases, 561, arm, false))
        assertEquals("WM-Keyboard-EQ-562-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 561, arm))
        assertFalse(PulsoReleases.accepts(next, 562, arm))
        assertNull(PulsoReleases.choose(releases, 561, listOf("x86_64"), false))
    }

    @Test fun consecutiveArm64ReleaseIsOfferedOnlyOnce() {
        val releases = listOf(release(560), release(561))
        val next = checkNotNull(PulsoReleases.choose(releases, 560, arm, false))
        assertEquals("WM-Keyboard-EQ-561-arm64.apk", next.assetName)
        assertTrue(PulsoReleases.accepts(next, 560, arm))
        assertFalse(PulsoReleases.accepts(next, 561, arm))
        assertNull(PulsoReleases.choose(releases, 561, arm, false))
        assertNull(PulsoReleases.choose(releases, 560, listOf("armeabi-v7a"), false))
    }

    @Test fun exactEditionAndFullManifestVersion() {
        val good = release(560)
        val offer = checkNotNull(choose(good))
        assertEquals(560, offer.versionCode)
        assertEquals(digest, offer.sha256)
        assertEquals("EQ 560", offer.versionName)
        assertNull(PulsoReleases.choose(listOf(good), 560, arm, false))
        assertNull(PulsoReleases.choose(listOf(good), 570, arm, false))
        assertNull(PulsoReleases.choose(listOf(good), 550, listOf("x86_64"), false))
        assertEquals(590, choose(release(590), good, release(580))?.versionCode)
    }

    @Test fun ignoresOtherEditionsDraftsAndForgedUrls() {
        val good = release(560)
        val asset = good.assets.single()
        assertNull(choose(
            good.copy(tagName = "wm-es-560"),
            good.copy(tagName = "wm-eq-570"),
            good.copy(tagName = "v0.6.9rc1"),
            good.copy(assets = listOf(asset.copy(name = "wmkeyboard-1-vc999-full-intl-arm64-v8a.apk"))),
            good.copy(assets = listOf(asset.copy(browserDownloadUrl = asset.browserDownloadUrl.replace("WM/", "other/")))),
            good.copy(assets = listOf(asset, asset)),
            good.copy(draft = true),
            good.copy(prerelease = true),
        ))
        assertEquals(560, PulsoReleases.choose(listOf(good.copy(prerelease = true)), 550, arm, true)?.versionCode)
    }

    @Test fun fallbackOnlyForExplicitChecksumAsset() {
        val good = release(560)
        val asset = good.assets.single().copy(digest = null)
        assertNull(choose(good.copy(assets = listOf(asset))))
        val sums = GithubAsset("SHA256SUMS", browserDownloadUrl = asset.browserDownloadUrl.substringBeforeLast('/') + "/SHA256SUMS")
        assertNull(choose(good.copy(assets = listOf(asset.copy(digest = "sha256:short"), sums))))
        assertEquals(560, choose(good.copy(assets = listOf(asset, sums)))?.versionCode)
        assertEquals(digest, ReleaseAssets.sha256From("$digest  ${asset.name}", asset.name))
    }

    @Test fun rejectsRestoredForeignOrStaleOffers() {
        val offer = checkNotNull(choose(release(560)))
        val restored = checkNotNull(GithubUpdateChecker.decodeCandidate(GithubUpdateChecker.encode(offer)))
        assertTrue(PulsoReleases.accepts(restored, 550, arm))
        assertFalse(PulsoReleases.accepts(restored, 560, arm))
        assertFalse(PulsoReleases.accepts(restored.copy(assetName = "../x"), 550, arm))
        assertFalse(PulsoReleases.accepts(restored.copy(url = restored.url + "?x"), 550, arm))
        assertFalse(PulsoReleases.accepts(restored.copy(versionCode = 999), 550, arm))
        assertFalse(PulsoReleases.accepts(restored.copy(sizeBytes = Long.MAX_VALUE), 550, arm))
        assertFalse(PulsoReleases.accepts(restored.copy(sha256 = ""), 550, arm))
    }

    @Test fun checkerFiltersBothNetworkAndCache() {
        val name = "WM-Keyboard-EQ-560-arm64.apk"
        val json = """[{"tag_name":"wm-eq-560","assets":[{"name":"$name","size":256,
            "digest":"sha256:$digest","browser_download_url":"${PulsoReleases.LIST_PAGE}/download/wm-eq-560/$name"}]}]"""
        val checker = GithubUpdateChecker(
            fetcher = object : ReleaseFetcher { override fun fetch(etag: String?) = FetchResult.Fresh(json, null) },
            cache = object : ReleaseCache {
                var stored = ""
                override fun read() = stored
                override fun write(body: String) { stored = body }
                override fun exists() = stored.isNotBlank()
                override fun clear() { stored = "" }
            },
            pulso = true,
        )
        assertTrue(checker.check(550, "full", arm, false, null, {}) is CheckOutcome.Available)
        assertTrue(checker.fromCache(550, "full", arm, false) is CheckOutcome.Available)
        assertEquals(CheckOutcome.UpToDate, checker.fromCache(560, "full", arm, false))
    }

    @Test fun checksElfArchitectureAndRejectsMixedOrEmptyPayloads() {
        val apk = File.createTempFile("pulso", ".apk")
        try {
            fun arm64(vararg entries: Pair<String, Int>): Boolean {
                ZipOutputStream(apk.outputStream()).use { out ->
                    for ((abi, machine) in entries) {
                        out.putNextEntry(ZipEntry("lib/$abi/libwm.so"))
                        out.write(byteArrayOf(127, 69, 76, 70, 2, 1) + ByteArray(12) + byteArrayOf(machine.toByte(), 0))
                        out.closeEntry()
                    }
                }
                return PulsoReleases.isArm64(apk)
            }
            assertFalse(arm64())
            assertFalse(arm64("x86_64" to 62))
            assertFalse(arm64("arm64-v8a" to 62))
            assertFalse(arm64("arm64-v8a" to 183, "armeabi-v7a" to 40))
            assertTrue(arm64("arm64-v8a" to 183))
        } finally {
            apk.delete()
        }
    }
}
