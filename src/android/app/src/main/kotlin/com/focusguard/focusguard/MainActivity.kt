package com.focusguard.focusguard

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "focusguard/native")
            .setMethodCallHandler { call, result ->
                val store = Store(this)
                when (call.method) {
                    "getState" -> result.success(state(store).toString())
                    "saveBlocks" -> {
                        val json = call.arguments as String
                        if (store.lock.isActive() && !store.isStricterOrEqual(json)) {
                            result.error("LOCKED", "Locked: you can add blocks, but not remove or weaken them.", null)
                        } else {
                            store.saveBlocks(json)
                            result.success(null)
                        }
                    }
                    "startFocus" -> {
                        store.focus.start((call.arguments as Number).toLong())
                        result.success(null)
                    }
                    "endFocus" -> {
                        if (store.lock.isActive()) {
                            result.error("LOCKED", "Locked: the focus session can't be ended early.", null)
                        } else {
                            store.focus.stop()
                            result.success(null)
                        }
                    }
                    "startLock" -> {
                        store.lock.start((call.arguments as Number).toLong())
                        result.success(null)
                    }
                    "setOnboarded" -> {
                        store.prefs.edit().putBoolean("onboarded", true).apply()
                        result.success(null)
                    }
                    "getInstalledApps" -> result.success(installedApps())
                    "openAccessibilitySettings" -> {
                        openServicePage()
                        result.success(null)
                    }
                    "openAppInfo" -> {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun state(store: Store) = JSONObject().apply {
        put("platform", "android")
        put("serviceOn", isAccessibilityOn())
        put("blocks", JSONArray(store.blocksJson()))
        put("focusMs", store.focus.remainingMs())
        put("lockMs", store.lock.remainingMs())
        put("stats", store.statsJson())
        put("onboarded", store.prefs.getBoolean("onboarded", false))
        put("installed", JSONObject().apply {
            for (p in listOf(IG, YT, FB)) put(p, isInstalled(p))
        })
    }

    private fun isInstalled(pkg: String) = try {
        packageManager.getPackageInfo(pkg, 0); true
    } catch (e: Exception) {
        false
    }

    /**
     * Third-party apps cannot open a service's own toggle page (system-only
     * permission). Open the Accessibility list and ask Settings to highlight us.
     */
    private fun openServicePage() {
        val key = ComponentName(this, BlockerService::class.java).flattenToString()
        val args = Bundle().apply { putString(":settings:fragment_args_key", key) }
        startActivity(
            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                .putExtra(":settings:fragment_args_key", key)
                .putExtra(":settings:show_fragment_args", args)
        )
    }

    private fun installedApps(): List<Map<String, String>> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packageManager.queryIntentActivities(intent, 0)
            .map { mapOf("label" to it.loadLabel(packageManager).toString(), "package" to it.activityInfo.packageName) }
            .filter { it["package"] != packageName }
            .distinctBy { it["package"] }
    }

    private fun isAccessibilityOn(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            ?: return false
        val cn = ComponentName(this, BlockerService::class.java)
        val forms = setOf(cn.flattenToString().lowercase(), cn.flattenToShortString().lowercase())
        return enabled.split(':').any { it.trim().lowercase() in forms }
    }
}
