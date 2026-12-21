package com.feedbreak.app

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.graphics.Rect
import android.os.Build
import android.view.accessibility.AccessibilityNodeInfo
import java.io.File

/**
 * Debug builds only. `adb shell am broadcast -a com.feedbreak.DUMP` writes the
 * structure of the screen in front (ids, labels, flags, bounds; never on-screen
 * text) to files/dump.txt. Used to tune the section detectors.
 */
object DebugDump {
    private var receiver: BroadcastReceiver? = null

    /** Debug only: `--ez pause true|false` suspends blocking while mapping screens. */
    @Volatile var paused = false

    fun register(service: AccessibilityService) {
        if (service.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) {
                if (i.hasExtra("pause")) { paused = i.getBooleanExtra("pause", false); return }
                // Test hooks (debug builds only): set blocks / short focus or lock.
                val store = Store(service)
                if (i.hasExtra("reset_onboarding")) { store.prefs.edit().putBoolean("onboarded", false).apply(); return }
                i.getStringExtra("blocks")?.let { store.saveBlocks(it); return }
                if (i.hasExtra("focus_ms")) { store.focus.stop(); store.focus.start(i.getLongExtra("focus_ms", 0)); return }
                if (i.hasExtra("lock_ms")) { store.lock.stop(); store.lock.start(i.getLongExtra("lock_ms", 0)); return }
                val sb = StringBuilder()
                val windows = service.windows
                for (w in windows) {
                    val root = w.root ?: continue
                    sb.append("=== window type=${w.type} layer=${w.layer} active=${w.isActive} pkg=${root.packageName}\n")
                    walk(root, 0, sb)
                }
                File(service.filesDir, "dump.txt").writeText(sb.toString())
            }
        }
        receiver = r
        val f = IntentFilter("com.feedbreak.DUMP")
        if (Build.VERSION.SDK_INT >= 33) service.registerReceiver(r, f, Context.RECEIVER_EXPORTED)
        else service.registerReceiver(r, f)
    }

    fun unregister(service: AccessibilityService) {
        receiver?.let { runCatching { service.unregisterReceiver(it) } }
        receiver = null
    }

    private fun walk(n: AccessibilityNodeInfo, d: Int, sb: StringBuilder) {
        if (d > 60) return
        val b = Rect().also { n.getBoundsInScreen(it) }
        val id = n.viewIdResourceName?.substringAfter(":id/").orEmpty()
        val cls = n.className?.toString()?.substringAfterLast('.').orEmpty()
        val desc = n.contentDescription?.toString().orEmpty().replace('\n', ' ').take(40)
        val flags = buildString {
            if (n.isSelected) append(" SEL")
            if (n.isClickable) append(" CLK")
            if (n.isScrollable) append(" SCR")
            if (!n.isVisibleToUser) append(" HID")
        }
        sb.append("  ".repeat(d)).append(cls)
        if (id.isNotEmpty()) sb.append(" #").append(id)
        if (desc.isNotEmpty()) sb.append(" \"").append(desc).append('"')
        sb.append(flags).append(" [").append(b.left).append(',').append(b.top).append(',')
            .append(b.right).append(',').append(b.bottom).append("]\n")
        for (i in 0 until n.childCount) n.getChild(i)?.let { walk(it, d + 1, sb) }
    }
}
