package com.focusguard.focusguard

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast

/**
 * Battery notes:
 *  - The system only sends us events from apps that have a block (or, while
 *    locked, from Settings / launcher / installer). Everything else is free.
 *  - Event floods (videos fire dozens per second) are collapsed to at most
 *    one check per [CONTENT_GAP_MS] (new screens are checked at once).
 *  - No timers or polling: work happens only in response to events.
 */
class BlockerService : AccessibilityService(), SharedPreferences.OnSharedPreferenceChangeListener {
    private lateinit var store: Store
    private val handler = Handler(Looper.getMainLooper())
    private var lastEvalAt = 0L
    private var pendingPkg: String? = null
    private var lastActionAt = 0L
    private var lastEscape: Pair<String, Long>? = null // block id, time
    private var lastToastAt = 0L
    private var launcherPkg: String? = null
    private var backSeen: Pair<String, Long>? = null // block id, first sighting

    private val settingsPkgs = setOf(
        "com.android.settings",
        "com.google.android.packageinstaller",
        "com.android.packageinstaller",
        "com.android.vending",
        "com.iqoo.secure",
        "com.vivo.permissionmanager",
    )

    override fun onServiceConnected() {
        store = Store(this)
        store.prefs.registerOnSharedPreferenceChangeListener(this)
        launcherPkg = packageManager.resolveActivity(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), PackageManager.MATCH_DEFAULT_ONLY
        )?.activityInfo?.packageName
        refreshFilter()
        DebugDump.register(this)
        Log.w(TAG, "service connected, launcher=$launcherPkg")
    }

    override fun onDestroy() {
        if (::store.isInitialized) store.prefs.unregisterOnSharedPreferenceChangeListener(this)
        DebugDump.unregister(this)
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    override fun onSharedPreferenceChanged(p: SharedPreferences?, key: String?) {
        if (key == "blocks" || key?.startsWith("lock_") == true) refreshFilter()
    }

    /** Only listen to apps that can need us. */
    private fun refreshFilter() {
        val info = serviceInfo ?: return
        val pkgs = store.blocks().filter { it.enabled }.map { it.pkg }.toMutableSet()
        if (store.lock.isActive()) {
            pkgs += settingsPkgs
            launcherPkg?.let { pkgs += it }
        }
        // An empty list would mean "every app", so keep at least our own package.
        if (pkgs.isEmpty()) pkgs += packageName
        info.packageNames = pkgs.toTypedArray()
        serviceInfo = info
        Log.w(TAG, "listening to ${pkgs.size} apps")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val pkg = event?.packageName?.toString() ?: return
        if (pkg == packageName || DebugDump.paused || !::store.isInitialized) return
        val now = System.currentTimeMillis()
        // A new window/screen: check right away. Content updates (scrolling,
        // video frames) are frequent and rarely change the screen: throttle them.
        val stateChange = event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
        val gap = if (stateChange) 0L else CONTENT_GAP_MS
        val since = now - lastEvalAt
        if (since >= gap) {
            handler.removeCallbacks(trailing)
            pendingPkg = null
            evaluate(pkg)
        } else if (pendingPkg == null) {
            // Check once more when things settle, so the final screen is seen.
            pendingPkg = pkg
            handler.postDelayed(trailing, gap - since)
        } else {
            pendingPkg = pkg
        }
    }

    private val trailing = Runnable {
        val p = pendingPkg
        pendingPkg = null
        if (p != null) evaluate(p)
    }

    private fun evaluate(pkg: String) {
        lastEvalAt = System.currentTimeMillis()
        val now = lastEvalAt

        if (store.lock.isActive() && (pkg in settingsPkgs || pkg == launcherPkg)) {
            guardFocusGuard(pkg)
            return
        }

        val focusOn = store.focus.isActive()
        val active = store.blocks().filter { it.pkg == pkg && it.isActive(now, focusOn) }
        if (active.isEmpty()) return

        active.firstOrNull { it.feature == "app" }?.let { b ->
            if (now - lastActionAt < 1200) return
            lastActionAt = now
            store.countBlocked("${b.pkg}:app")
            Log.w(TAG, "app: leave ${b.pkg}")
            leave("${b.label.ifEmpty { "This app" }} is blocked", untilText(b, focusOn))
            return
        }

        val root = rootFor(pkg) ?: return
        val screenH = resources.displayMetrics.heightPixels
        for (b in active) {
            val esc = Detectors.detect(pkg, b.feature, root, screenH) ?: continue
            // A screen that is still opening ignores Back. Wait until it has settled
            // (seen for SETTLE_MS), then act.
            if (esc is Escape.Back) {
                val seen = backSeen
                if (seen == null || seen.first != b.id || now - seen.second > 3000) {
                    backSeen = b.id to now
                    handler.postDelayed({ evaluate(pkg) }, SETTLE_MS + 50)
                    return
                }
                if (now - seen.second < SETTLE_MS) return
            }
            backSeen = null
            act(b, esc, focusOn)
            return
        }
        backSeen = null
    }

    private fun act(b: Block, esc: Escape, focusOn: Boolean) {
        val now = System.currentTimeMillis()
        if (now - lastActionAt < 600) return
        lastActionAt = now
        // If an in-app exit for this block happened moments ago and we are still
        // here, it did not work: leave the app instead.
        val repeated = lastEscape?.let { it.first == b.id && now - it.second < 1100 } == true
        val name = featureName(b.feature)
        store.countBlocked("${b.pkg}:${b.feature}")
        when {
            esc is Escape.Leave || repeated -> {
                Log.w(TAG, "${b.feature}: leave app (repeated=$repeated)")
                lastEscape = null
                leave("$name blocked", untilText(b, focusOn))
                return
            }
            esc is Escape.Tap -> {
                val ok = Detectors.tap(esc.node)
                Log.w(TAG, "${b.feature}: tap -> $ok")
                if (!ok) performGlobalAction(GLOBAL_ACTION_BACK)
            }
            else -> {
                Log.w(TAG, "${b.feature}: back")
                performGlobalAction(GLOBAL_ACTION_BACK)
            }
        }
        lastEscape = b.id to now
        toast("$name blocked by FocusGuard")
        // Verify a moment later; act() escalates if the section is still there.
        handler.postDelayed({ evaluate(b.pkg) }, 900)
    }

    /**
     * While locked, keep the user off pages that could disable or remove
     * FocusGuard: its App info, its Accessibility toggle, uninstall dialogs,
     * and the launcher's "Uninstall / App info" pop-up.
     */
    private fun guardFocusGuard(pkg: String) {
        val root = rootFor(pkg) ?: return
        if (root.findAccessibilityNodeInfosByText("FocusGuard").none { Detectors.visible(it) }) return
        // Our own Accessibility page shows our description text, in any language.
        val ourServicePage = root.findAccessibilityNodeInfosByText(getString(R.string.accessibility_description).take(40))
            .any { Detectors.visible(it) }
        val danger = if (pkg == launcherPkg) listOf("Uninstall", "App info", "Remove")
        else listOf("Uninstall", "Force stop", "Disable", "Clear data", "Clear storage", "Turn off")
        if (!ourServicePage && danger.none { w -> root.findAccessibilityNodeInfosByText(w).any { Detectors.visible(it) } }) return
        val now = System.currentTimeMillis()
        if (now - lastActionAt < 800) return
        lastActionAt = now
        Log.w(TAG, "guard: blocked FocusGuard settings in $pkg")
        if (pkg == launcherPkg) {
            performGlobalAction(GLOBAL_ACTION_BACK)
            toast("FocusGuard is locked")
        } else {
            leave("FocusGuard is locked", "Its settings unlock when the lock ends.")
        }
    }

    /** The window that belongs to [pkg] (it may not be the active one, e.g. split screen). */
    private fun rootFor(pkg: String): AccessibilityNodeInfo? {
        rootInActiveWindow?.let { if (it.packageName == pkg) return it }
        return windows.firstNotNullOfOrNull { w -> w.root?.takeIf { it.packageName == pkg } }
    }

    /**
     * Send the blocked app to the background (Home), then show the block screen
     * on top a moment later. Started in the other order, the Home action would
     * cover the block screen.
     */
    private fun leave(title: String, subtitle: String) {
        performGlobalAction(GLOBAL_ACTION_HOME)
        handler.postDelayed({
            try {
                startActivity(
                    Intent(this, BlockActivity::class.java)
                        .putExtra("title", title)
                        .putExtra("subtitle", subtitle)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)
                )
            } catch (e: Exception) {
                Log.w(TAG, "block screen failed: $e")
            }
        }, 300)
    }

    private fun toast(msg: String) {
        val now = System.currentTimeMillis()
        if (now - lastToastAt < 3000) return
        lastToastAt = now
        Toast.makeText(applicationContext, msg, Toast.LENGTH_SHORT).show()
    }

    private fun untilText(b: Block, focusOn: Boolean): String = when {
        b.mode == "focus" && focusOn -> "Until your focus session ends (${minutes(store.focus.remainingMs())})."
        b.mode == "schedule" -> "Until %02d:%02d.".format(b.endMin / 60, b.endMin % 60)
        else -> "You chose to block this. Stay focused."
    }

    private fun minutes(ms: Long): String {
        val m = (ms / 60000) + 1
        return if (m >= 60) "${m / 60}h ${m % 60}m left" else "$m min left"
    }

    override fun onInterrupt() {}

    companion object {
        private const val TAG = "FG"
        private const val CONTENT_GAP_MS = 500L
        private const val SETTLE_MS = 350L

        fun featureName(f: String) = when (f) {
            "reels" -> "Reels"
            "shorts" -> "Shorts"
            "explore" -> "Explore"
            "dms" -> "Messages"
            "feed" -> "Feed"
            else -> "App"
        }
    }
}
