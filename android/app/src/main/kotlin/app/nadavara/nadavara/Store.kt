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
    fun addSnapshot(c: Context, tMs: Long, counter: Long) {
        val prefs = p(c)
        val old = prefs.getString("snaps", "") ?: ""
        val n = if (old.isEmpty()) 0 else prefs.getInt("snaps_n", old.count { it == ';' } + 1)
        val entry = "$tMs,$counter"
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
            if (a.size != 2) null else {
                val t = a[0].toLongOrNull()
                val v = a[1].toLongOrNull()
                if (t == null || v == null) null else longArrayOf(t, v)
            }
        }
    }

    /** Removes snapshots with time <= tMs (already processed by the app). */
    @Synchronized
    fun clearUpTo(c: Context, tMs: Long) {
        val keep = readSnapshots(c).filter { it[0] > tMs }
        p(c).edit()
            .putString("snaps", keep.joinToString(";") { "${it[0]},${it[1]}" })
            .putInt("snaps_n", keep.size)
            .apply()
    }
}
