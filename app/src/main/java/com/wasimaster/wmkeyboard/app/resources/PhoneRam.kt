package com.wasimaster.wmkeyboard.app.resources

/** Android's public API reports bytes. Keep the advertised capacity out of the denominator. */
internal data class PhoneRam(
    val total: Long,
    val available: Long,
    val low: Boolean,
    val advertised: Long?,
) {
    val valid get() = total > 0 && available in 0L..total
    val usedPercent get() = if (valid) 100.0 * (total - available) / total else null
    val availableGiB get() = if (valid) available / 1073741824.0 else null
}

/** Android 16 dumpsys meminfo reports KiB. The user service sends only five numbers. */
internal data class RamBreakdown(
    val totalKiB: Long,
    val reclaimableAndFreeKiB: Long,
    val cachedProcessesKiB: Long,
    val cachedKernelKiB: Long,
    val freeKiB: Long,
) {
    val activePercent get() = 100.0 * (totalKiB - reclaimableAndFreeKiB) / totalKiB

    companion object {
        // Accept a single grouping convention per snapshot. Reject truncated and mixed reports.
        private val number = Regex("""[0-9]{1,12}|[0-9]{1,3}(?:[,.][0-9]{3}){1,3}""")
        fun parse(summary: String?): RamBreakdown? {
            if (summary == null || summary.length > 128) return null
            if (',' in summary && '.' in summary) return null
            val lines = summary.trim().lines()
            if (lines.size != 2 || ' ' in lines[0]) return null
            val fields = (listOf(lines[0]) + lines[1].trim().split(Regex("""[ \t]+"""))).map {
                if (!number.matches(it)) return null
                it.replace(",", "").replace(".", "").toLong()
            }
            if (fields.size != 5) return null
            val (total, available, apps, kernel, free) = fields
            if (total == 0L || available > total || apps + kernel + free != available) return null
            return RamBreakdown(total, available, apps, kernel, free)
        }
    }
}

/** An independent unprivileged sample. MemAvailable already accounts for reclaimable pages. */
internal class LinuxRam private constructor(
    val totalKiB: Long,
    val availableKiB: Long,
    val freeKiB: Long?,
    val fileCacheKiB: Long?,
    val counters: Map<String, Long>,
) {
    val usedPercent get() = 100.0 * (totalKiB - availableKiB) / totalKiB

    companion object {
        fun read(detailed: Boolean = false): LinuxRam? = try {
            java.io.File("/proc/meminfo").inputStream().reader(Charsets.US_ASCII)
                .buffered(1024).use { parse(it.lineSequence(), detailed) }
        } catch (_: java.io.IOException) {
            null
        } catch (_: SecurityException) {
            null
        }

        private fun kib(line: String): Long? {
            val field = line.substringAfter(':').trim()
            if (!field.endsWith(" kB")) return null
            val digits = field.dropLast(3).trimEnd()
            if (digits.length !in 1..12 || digits.any { it !in '0'..'9' }) return null
            return digits.toLong()
        }

        fun parse(lines: Sequence<String>, detailed: Boolean = false): LinuxRam? {
            var total: Long? = null
            var available: Long? = null
            var free: Long? = null
            var cached: Long? = null
            val counters = mutableMapOf<String, Long>()
            for (line in lines.take(if (detailed) 64 else 16)) {
                when {
                    line.startsWith("MemTotal:") -> total = kib(line) ?: return null
                    line.startsWith("MemAvailable:") -> available = kib(line) ?: return null
                    line.startsWith("MemFree:") -> free = kib(line)
                    line.startsWith("Cached:") -> cached = kib(line)
                    detailed -> {
                        val field = line.substringBefore(':')
                        when (field) {
                            "Active", "Inactive(anon)", "AnonPages", "Shmem", "SReclaimable", "Buffers" ->
                                kib(line)?.let { counters[field] = it }
                        }
                    }
                }
                if (!detailed && total != null && available != null && free != null && cached != null) break
            }
            val capacity = total?.takeIf { it > 0 } ?: return null
            val usable = available?.takeIf { it <= capacity } ?: return null
            return LinuxRam(capacity, usable, free?.takeIf { it <= capacity }, cached?.takeIf { it <= capacity },
                counters.filterValues { it <= capacity })
        }
    }
}

internal data class RamSnapshot(val time: Long, val android: PhoneRam?, val linux: LinuxRam?)

// One cancellable sample scoped to the dialog. Stamp the read on the worker,
// even when Android delays delivery to the activity after switching apps.
internal suspend fun captureRam(
    timed: Boolean,
    android: () -> PhoneRam,
    linux: (Boolean) -> LinuxRam? = { LinuxRam.read(it) },
    waitFor: suspend (Long) -> Unit = { kotlinx.coroutines.delay(it) },
): RamSnapshot {
    if (timed) waitFor(10_000L)
    val time = System.currentTimeMillis()
    val sample = runCatching { android() }.getOrNull()?.takeIf { it.valid }
    return RamSnapshot(time, sample, linux(timed))
}
