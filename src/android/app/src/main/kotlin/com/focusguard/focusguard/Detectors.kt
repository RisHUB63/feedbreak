package com.focusguard.focusguard

import android.graphics.Rect
import android.view.accessibility.AccessibilityNodeInfo

/** How to get the user out of a blocked section. */
sealed class Escape {
    /** Tap a view (e.g. the app's own Home tab) and stay in the app. */
    data class Tap(val node: AccessibilityNodeInfo) : Escape()
    object Back : Escape()
    /** Leave the app: phone home screen + FocusGuard block screen. */
    object Leave : Escape()
}

const val IG = "com.instagram.android"
const val YT = "com.google.android.youtube"
const val FB = "com.facebook.katana"

/**
 * Section detectors. Mapped on a real phone (Instagram 459, YouTube 21.49,
 * Dec 2026) with the debug dump tool. Only *visible* views count: Instagram
 * keeps other tabs (including the Reels viewer) alive but hidden.
 *
 * Lookups use findAccessibilityNodeInfosByViewId, which is done by the system
 * and is much cheaper than walking the whole tree ourselves.
 */
object Detectors {

    fun detect(pkg: String, feature: String, root: AccessibilityNodeInfo, screenH: Int): Escape? = when (pkg to feature) {
        IG to "reels" -> igReels(root)
        IG to "explore" -> igExplore(root)
        IG to "dms" -> igDms(root)
        YT to "shorts" -> ytShorts(root, screenH)
        FB to "reels" -> fbReels(root, screenH)
        FB to "feed" -> fbFeed(root)
        else -> null
    }

    // ---------------- Instagram ----------------

    private fun igReels(root: AccessibilityNodeInfo): Escape? {
        val tabSelected = selected(byId(root, IG, "clips_tab"))
        val viewer = byId(root, IG, "clips_viewer_view_pager").firstOrNull { visible(it) }
        return when {
            // Reels tab: switch to the Home tab, stay in Instagram.
            tabSelected -> igHomeTab(root) ?: Escape.Leave
            // Reel opened from feed / Explore / profile / DM: go back to where it came from.
            viewer != null -> Escape.Back
            else -> null
        }
    }

    private fun igExplore(root: AccessibilityNodeInfo): Escape? {
        val onExplore = selected(byId(root, IG, "search_tab")) ||
            byId(root, IG, "explore_action_bar").any { visible(it) }
        return if (onExplore) igHomeTab(root) ?: Escape.Back else null
    }

    private fun igDms(root: AccessibilityNodeInfo): Escape? {
        val inbox = selected(byId(root, IG, "direct_tab")) ||
            byId(root, IG, "direct_inbox_action_bar").any { visible(it) }
        if (inbox) return igHomeTab(root) ?: Escape.Back
        // An open conversation (reached from the inbox, a notification or a share).
        val thread = listOf("row_thread_composer_edittext", "thread_composer_container", "direct_thread_header")
            .any { id -> byId(root, IG, id).any { visible(it) } }
        return if (thread) Escape.Back else null
    }

    private fun igHomeTab(root: AccessibilityNodeInfo): Escape? =
        byId(root, IG, "feed_tab").firstOrNull { visible(it) && !it.isSelected }?.let { Escape.Tap(it) }

    // ---------------- YouTube ----------------

    private fun ytShorts(root: AccessibilityNodeInfo, screenH: Int): Escape? {
        val shortsTab = pivotTab(root, "Shorts")
        if (shortsTab?.isSelected == true) {
            return pivotTab(root, "Home")?.let { Escape.Tap(it) } ?: Escape.Leave
        }
        val player = listOf("reel_watch_player", "reel_recycler", "reel_player_page_container")
            .asSequence()
            .flatMap { byId(root, YT, it).asSequence() }
            .firstOrNull { visible(it) } ?: return null
        val b = Rect().also { player.getBoundsInScreen(it) }
        // Full-screen Short opened from the Home shelf, search, a channel or a link:
        // Back returns to where it came from (verified: no mini player).
        // A small Shorts player (mini player) has no safe in-app exit: leave the app.
        return if (b.height() > screenH * 0.5) Escape.Back else Escape.Leave
    }

    /** YouTube's bottom tabs are Buttons labelled "Home", "Shorts", ... */
    private fun pivotTab(root: AccessibilityNodeInfo, label: String): AccessibilityNodeInfo? =
        root.findAccessibilityNodeInfosByText(label).firstOrNull {
            it.contentDescription?.toString() == label && it.isClickable && visible(it) &&
                it.className?.toString()?.endsWith("Button") == true
        }

    // ---------------- Facebook ----------------
    // Mapped on Facebook 591 (Dec 2026). Ids are obfuscated, so tabs are found by
    // their labels ("Reels, tab 1 of 6"). The tab bar hides while scrolling, so
    // a selected tab counts even when it is off screen.

    private fun fbReels(root: AccessibilityNodeInfo, screenH: Int): Escape? {
        if (fbSelectedTab(root, "Reels")) {
            return fbTabNode(root, "Home")?.let { Escape.Tap(it) } ?: Escape.Leave
        }
        // Full-screen reel/video viewer opened from the feed. Reels inside the feed
        // are at most ~60% of the screen and are left alone.
        val viewer = root.findAccessibilityNodeInfosByText("Video").any { n ->
            n.contentDescription?.toString() == "Video" && visible(n) &&
                Rect().also { n.getBoundsInScreen(it) }.height() > screenH * 0.75
        }
        return if (viewer) Escape.Back else null
    }

    private fun fbFeed(root: AccessibilityNodeInfo): Escape? {
        if (!fbSelectedTab(root, "Home")) return null
        // Move to a harmless tab; if none can be found, leave the app.
        val target = listOf("Notifications", "Menu").firstNotNullOfOrNull { fbTabNode(root, it) }
        return target?.let { Escape.Tap(it) } ?: Escape.Leave
    }

    private fun fbTabs(root: AccessibilityNodeInfo, label: String) =
        root.findAccessibilityNodeInfosByText("$label, tab").filter {
            it.contentDescription?.toString()?.startsWith("$label, tab") == true
        }

    private fun fbSelectedTab(root: AccessibilityNodeInfo, label: String) = fbTabs(root, label).any { it.isSelected }

    private fun fbTabNode(root: AccessibilityNodeInfo, label: String) = fbTabs(root, label).firstOrNull { !it.isSelected }

    // ---------------- helpers ----------------

    private fun byId(root: AccessibilityNodeInfo, pkg: String, id: String): List<AccessibilityNodeInfo> =
        root.findAccessibilityNodeInfosByViewId("$pkg:id/$id")

    private fun selected(nodes: List<AccessibilityNodeInfo>) = nodes.any { it.isSelected && visible(it) }

    fun visible(n: AccessibilityNodeInfo): Boolean {
        if (!n.isVisibleToUser) return false
        val r = Rect().also { n.getBoundsInScreen(it) }
        return r.width() > 0 && r.height() > 0
    }

    /** Tap a node, or the nearest clickable parent. */
    fun tap(n: AccessibilityNodeInfo): Boolean {
        var c: AccessibilityNodeInfo? = n
        var depth = 0
        while (c != null && depth < 4) {
            if (c.isClickable && c.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true
            c = c.parent
            depth++
        }
        return false
    }
}
