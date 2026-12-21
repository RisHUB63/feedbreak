package com.focusguard.focusguard

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.LinearLayout
import android.widget.TextView

/** Calm full-screen "blocked" page. Built in code: no layout files, tiny APK cost. */
class BlockActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = BG
        window.navigationBarColor = BG
        val dp = resources.displayMetrics.density

        fun text(t: String, size: Float, color: Int, bold: Boolean = false) = TextView(this).apply {
            text = t
            textSize = size
            setTextColor(color)
            gravity = Gravity.CENTER
            if (bold) typeface = Typeface.DEFAULT_BOLD
            setPadding((24 * dp).toInt(), (8 * dp).toInt(), (24 * dp).toInt(), (8 * dp).toInt())
        }

        val icon = text("\u275A\u275A", 40f, ACCENT).apply { letterSpacing = 0.1f }
        val title = text(intent.getStringExtra("title") ?: "Blocked", 26f, Color.WHITE, bold = true)
        val sub = text(intent.getStringExtra("subtitle") ?: "Stay focused.", 16f, 0xB3FFFFFF.toInt())
        val button = text("Back to focus", 16f, BG, bold = true).apply {
            background = GradientDrawable().apply {
                cornerRadius = 28 * dp
                setColor(ACCENT)
            }
            setPadding((32 * dp).toInt(), (14 * dp).toInt(), (32 * dp).toInt(), (14 * dp).toInt())
            setOnClickListener { goHome() }
        }

        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(BG)
            addView(icon)
            addView(title)
            addView(sub)
            addView(button, LinearLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT).apply {
                topMargin = (32 * dp).toInt()
            })
        }, LinearLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT))
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() = goHome()

    private fun goHome() {
        startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        finish()
    }

    companion object {
        private const val BG = 0xFF0F1419.toInt()
        private const val ACCENT = 0xFF5EEAD4.toInt()
    }
}
