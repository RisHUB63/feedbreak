package com.focusguard.focusguard

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * One thing to block: a whole app (feature = "app") or a section of it
 * ("reels", "explore", "dms", "shorts", "feed").
 *
 * mode: "always" | "schedule" | "focus" (only during a focus session).
 * Day numbers follow Dart: Monday = 1 ... Sunday = 7.
 */
data class Block(
    val id: String,
    val pkg: String,
    val feature: String,
    val label: String,
    val enabled: Boolean,
    val mode: String,
    val days: List<Int>,
    val startMin: Int,
    val endMin: Int,
) {
    fun isActive(nowMs: Long, focusOn: Boolean): Boolean {
        if (!enabled) return false
        return when (mode) {
            "always" -> true
            "focus" -> focusOn
            "schedule" -> inSchedule(nowMs)
            else -> false
        }
    }

    private fun inSchedule(nowMs: Long): Boolean {
        val cal = Calendar.getInstance().apply { timeInMillis = nowMs }
        val today = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        val yesterday = if (today == 1) 7 else today - 1
        val m = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        return if (startMin < endMin) {
            today in days && m in startMin until endMin
        } else if (startMin > endMin) {
            (today in days && m >= startMin) || (yesterday in days && m < endMin)
        } else {
            today in days // start == end: the whole day
        }
    }

    companion object {
        fun from(o: JSONObject) = Block(
            id = o.getString("id"),
            pkg = o.getString("pkg"),
            feature = o.optString("feature", "app"),
            label = o.optString("label", ""),
            enabled = o.optBoolean("enabled", true),
            mode = o.optString("mode", "always"),
            days = o.optJSONArray("days")?.let { a -> (0 until a.length()).map { a.getInt(it) } }
                ?: listOf(1, 2, 3, 4, 5, 6, 7),
            startMin = o.optInt("startMin", 9 * 60),
            endMin = o.optInt("endMin", 17 * 60),
        )

        fun parseList(json: String): List<Block> = try {
            val a = JSONArray(json)
            (0 until a.length()).map { from(a.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }
}

/**
 * A countdown that survives app restarts and resists clock changes: within
 * the same boot it trusts the monotonic clock; after a reboot it falls back
 * to wall-clock time. Used for both the focus session and the lock.
 */
class TimedState(private val ctx: Context, private val prefs: SharedPreferences, private val key: String) {
    private fun bootCount() = Settings.Global.getInt(ctx.contentResolver, Settings.Global.BOOT_COUNT, -1)

    fun remainingMs(): Long {
        val sameBoot = prefs.getInt("${key}_boot", -2) == bootCount()
        val left = if (sameBoot) {
            prefs.getLong("${key}_until_elapsed", 0) - SystemClock.elapsedRealtime()
        } else {
            prefs.getLong("${key}_until_wall", 0) - System.currentTimeMillis()
        }
        return left.coerceAtLeast(0)
    }

    fun isActive() = remainingMs() > 0

    /** Extends only: a running countdown is never shortened. */
    fun start(durationMs: Long) {
        if (remainingMs() >= durationMs) return
        prefs.edit()
            .putLong("${key}_until_wall", System.currentTimeMillis() + durationMs)
            .putLong("${key}_until_elapsed", SystemClock.elapsedRealtime() + durationMs)
            .putInt("${key}_boot", bootCount())
            .apply()
    }

    fun stop() {
        prefs.edit().remove("${key}_until_wall").remove("${key}_until_elapsed").remove("${key}_boot").apply()
    }
}

class Store(ctx: Context) {
    private val app = ctx.applicationContext
    val prefs: SharedPreferences = app.getSharedPreferences("focusguard", Context.MODE_PRIVATE)
    val focus = TimedState(app, prefs, "focus")
    val lock = TimedState(app, prefs, "lock")

    fun blocksJson(): String = prefs.getString("blocks", "[]") ?: "[]"

    fun blocks(): List<Block> {
        val json = blocksJson()
        synchronized(Store) {
            if (cacheJson == json) return cache
            cache = Block.parseList(json)
            cacheJson = json
            return cache
        }
    }

    fun saveBlocks(json: String) {
        prefs.edit().putString("blocks", json).apply()
    }

    /**
     * While locked, nothing may get weaker: every block that is enabled now
     * must still be there, enabled and unchanged. Adding or enabling is fine.
     */
    fun isStricterOrEqual(newJson: String): Boolean {
        val next = Block.parseList(newJson).associateBy { it.id }
        return blocks().filter { it.enabled }.all { next[it.id] == it }
    }

    // ---- stats: blocked attempts per day ----
    private fun today() = SimpleDateFormat("yyyyMMdd", Locale.US).format(Date())

    fun countBlocked(key: String) {
        val day = today()
        val obj = if (prefs.getString("stats_day", "") == day) {
            JSONObject(prefs.getString("stats", "{}") ?: "{}")
        } else JSONObject()
        obj.put(key, obj.optInt(key, 0) + 1)
        prefs.edit().putString("stats_day", day).putString("stats", obj.toString()).apply()
    }

    fun statsJson(): JSONObject =
        if (prefs.getString("stats_day", "") == today()) JSONObject(prefs.getString("stats", "{}") ?: "{}")
        else JSONObject()

    companion object {
        private var cacheJson: String? = null
        private var cache: List<Block> = emptyList()
    }
}
