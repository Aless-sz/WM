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
