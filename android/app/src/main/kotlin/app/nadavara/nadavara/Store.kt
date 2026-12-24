package app.nadavara.nadavara

import android.content.Context

/** Small on-phone store shared by the service and the app. Nothing leaves the phone. */
object Store {
    private const val PREFS = "nadavara_native"
    private const val MAX_SNAPSHOTS = 20000

    private fun p(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isTrackingOn(c: Context) = p(c).getBoolean("tracking_on", false)
    fun setTrackingOn(c: Context, on: Boolean) = p(c).edit().putBoolean("tracking_on", on).apply()

    fun markAsked(c: Context, perm: String) = p(c).edit().putBoolean("asked_$perm", true).apply()
    fun wasAsked(c: Context, perm: String) = p(c).getBoolean("asked_$perm", false)

    /**
     * Snapshots are stored as "timeMs,counter;timeMs,counter;..."
     * Adding one is a plain append (no re-reading the whole list). Only when the list
     * is full is it trimmed, and then by a tenth at once, so that is rare.
     */
    @Synchronized
    fun addSnapshot(c: Context, tMs: Long, counter: Long, boot: Int = -1, upMs: Long = -1) {
        val prefs = p(c)
        val old = prefs.getString("snaps", "") ?: ""
        val n = if (old.isEmpty()) 0 else prefs.getInt("snaps_n", old.count { it == ';' } + 1)
        val entry = if (upMs >= 0) "$tMs,$counter,$boot,$upMs" else "$tMs,$counter"
        val text: String
        val count: Int
        if (n + 1 > MAX_SNAPSHOTS) {
            val keep = old.split(";").takeLast(MAX_SNAPSHOTS * 9 / 10)
            text = (keep + entry).joinToString(";")
            count = keep.size + 1
        } else {
            text = if (old.isEmpty()) entry else "$old;$entry"
            count = n + 1
        }
        prefs.edit().putString("snaps", text).putInt("snaps_n", count).apply()
    }

    @Synchronized
    fun readSnapshots(c: Context): List<LongArray> {
        val s = p(c).getString("snaps", "") ?: ""
        if (s.isEmpty()) return emptyList()
        return s.split(";").mapNotNull {
            val a = it.split(",")
            if (a.size != 2 && a.size != 4) null else { // 2 in readings from before 1.1.4
                val n = a.map { x -> x.toLongOrNull() }
                if (n.any { x -> x == null }) null else LongArray(n.size) { i -> n[i]!! }
            }
        }
    }

    /** Removes snapshots with time <= tMs (already processed by the app). */
    @Synchronized
    fun clearUpTo(c: Context, tMs: Long) {
        val keep = readSnapshots(c).filter { it[0] > tMs }
        p(c).edit()
            .putString("snaps", keep.joinToString(";") { it.joinToString(",") })
            .putInt("snaps_n", keep.size)
            .apply()
    }

    // ---- sensor switches (sleep detection) ------------------------------------

    /** sleep = master switch; screen / motion / light = the individual sensors. */
    private val senseDefaults = mapOf("sleep" to true, "screen" to true, "motion" to false, "light" to false, "gps" to true)

    fun getSense(c: Context, name: String): Boolean =
        p(c).getBoolean("sense_$name", senseDefaults[name] ?: false)

    fun setSense(c: Context, name: String, on: Boolean) {
        if (name in senseDefaults) p(c).edit().putBoolean("sense_$name", on).apply()
    }

    // ---- signal log for sleep detection ---------------------------------------
    // Lines "timeMs,kind[,value...]" joined with ";". Append-only like the snapshots.

    private const val MAX_SIGNALS = 6000

    @Synchronized
    fun addSignal(c: Context, line: String) {
        val prefs = p(c)
        val old = prefs.getString("signals", "") ?: ""
        val n = if (old.isEmpty()) 0 else prefs.getInt("signals_n", old.count { it == ';' } + 1)
        val text: String
        val count: Int
        if (n + 1 > MAX_SIGNALS) {
            val keep = old.split(";").takeLast(MAX_SIGNALS * 9 / 10)
            text = (keep + line).joinToString(";")
            count = keep.size + 1
        } else {
            text = if (old.isEmpty()) line else "$old;$line"
            count = n + 1
        }
        prefs.edit().putString("signals", text).putInt("signals_n", count).apply()
    }

    @Synchronized
    fun readSignals(c: Context): List<String> {
        val s = p(c).getString("signals", "") ?: ""
        return if (s.isEmpty()) emptyList() else s.split(";")
    }

    /** Time and kind of the newest line, or null. */
    @Synchronized
    fun lastSignal(c: Context): Pair<Long, String>? {
        val s = p(c).getString("signals", "") ?: ""
        if (s.isEmpty()) return null
        val a = s.substringAfterLast(';').split(",")
        val t = a.getOrNull(0)?.toLongOrNull() ?: return null
        return Pair(t, a.getOrNull(1) ?: "")
    }

    @Synchronized
    fun clearSignalsUpTo(c: Context, tMs: Long) {
        val keep = readSignals(c).filter { (it.substringBefore(",").toLongOrNull() ?: 0L) > tMs }
        p(c).edit().putString("signals", keep.joinToString(";")).putInt("signals_n", keep.size).apply()
    }

    // ---- how long each sensor was switched on (for the battery view) -----------

    private const val USAGE_KEEP_DAYS = 14

    private fun dayKey(cal: java.util.Calendar) = String.format(
        java.util.Locale.US, "%04d%02d%02d",
        cal.get(java.util.Calendar.YEAR), cal.get(java.util.Calendar.MONTH) + 1,
        cal.get(java.util.Calendar.DAY_OF_MONTH))

    /** Adds the time from..to to the sensor's per-day counters (split at midnight). */
    @Synchronized
    fun addUsageSpan(c: Context, name: String, fromMs: Long, toMs: Long) {
        if (toMs <= fromMs || toMs - fromMs > 48L * 3600_000L) return
        val prefs = p(c)
        val ed = prefs.edit()
        val cal = java.util.Calendar.getInstance()
        var t = fromMs
        while (t < toMs) {
            cal.timeInMillis = t
            val key = "use_${name}_${dayKey(cal)}"
            cal.add(java.util.Calendar.DAY_OF_MONTH, 1)
            cal.set(java.util.Calendar.HOUR_OF_DAY, 0)
            cal.set(java.util.Calendar.MINUTE, 0)
            cal.set(java.util.Calendar.SECOND, 0)
            cal.set(java.util.Calendar.MILLISECOND, 0)
            val end = minOf(toMs, cal.timeInMillis)
            ed.putLong(key, prefs.getLong(key, 0L) + (end - t))
            t = end
        }
        ed.apply()
    }

    /** sensor -> (yyyymmdd -> ms). Also forgets days older than two weeks. */
    @Synchronized
    fun readUsage(c: Context): Map<String, Map<String, Long>> {
        val prefs = p(c)
        val cal = java.util.Calendar.getInstance()
        cal.add(java.util.Calendar.DAY_OF_MONTH, -USAGE_KEEP_DAYS)
        val oldest = dayKey(cal)
        val out = HashMap<String, HashMap<String, Long>>()
        val ed = prefs.edit()
        var changed = false
        for ((k, v) in prefs.all) {
            if (!k.startsWith("use_") || v !is Long) continue
            val parts = k.split("_")
            if (parts.size != 3) continue
            if (parts[2] < oldest) { ed.remove(k); changed = true; continue }
            out.getOrPut(parts[1]) { HashMap() }[parts[2]] = v
        }
        if (changed) ed.apply()
        return out
    }

    /**
     * Used by "delete all my data": step readings, signals, usage and switches all go.
     * Only "was this permission asked before" stays, because Android needs it to explain
     * a blocked permission correctly.
     */
    @Synchronized
    fun eraseAll(c: Context) {
        val prefs = p(c)
        val ed = prefs.edit()
        for (k in prefs.all.keys) if (!k.startsWith("asked_")) ed.remove(k)
        ed.apply()
    }
}
