package org.eu.mumulhl.ciyue.screenocr

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import kotlin.math.roundToInt

/**
 * The full-screen "select a word" layer shown after a capture.
 *
 * It owns the screenshot, the word view, and the small toolbar. The toolbar
 * sits below the status bar so its buttons stay reachable; the screenshot
 * underneath is drawn at full display size, which keeps the boxes aligned with
 * the text.
 */
class WordOverlayWindow(
    context: Context,
    val screenshot: Bitmap,
    private val callbacks: Callbacks,
) {
    interface Callbacks {
        fun onSelected(tokens: List<OcrToken>)
        fun onRescan()
        fun onClose()
    }

    private val appContext = context.applicationContext
    private val density = appContext.resources.displayMetrics.density
    private val root = FrameLayout(appContext)
    private val wordView = WordOverlayView(appContext)
    private val progressPanel = LinearLayout(appContext)
    private val progress = ProgressBar(appContext)
    private val message = TextView(appContext)
    private val toolbar = LinearLayout(appContext)
    private var windowManager: WindowManager? = null
    private var shown = false

    init {
        wordView.setScreenshot(screenshot)
        wordView.onSelection = { callbacks.onSelected(it) }
        wordView.onEmptyTap = { callbacks.onClose() }

        root.addView(
            wordView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        root.addView(progressPanel, centeredParams())
        root.addView(toolbar, toolbarParams())
        root.isFocusableInTouchMode = true
        root.setOnKeyListener { _, keyCode, event ->
            if (keyCode == KeyEvent.KEYCODE_BACK) {
                if (event.action == KeyEvent.ACTION_UP) callbacks.onClose()
                true
            } else {
                false
            }
        }

        buildProgressPanel()
        buildToolbar()
    }

    fun show(windowManager: WindowManager) {
        if (shown) return
        this.windowManager = windowManager
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            overlayType(),
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN
            windowAnimations = 0
        }
        windowManager.addView(root, params)
        shown = true
        runCatching { root.requestFocus() }
    }

    fun setResult(result: OcrResult) {
        progressPanel.visibility = View.GONE
        wordView.setTokens(result.tokens)
        if (result.tokens.isEmpty()) {
            showMessage(appContext.getString(org.eu.mumulhl.ciyue.R.string.screen_ocr_no_text))
        }
    }

    fun showError() {
        progress.visibility = View.GONE
        progressPanel.visibility = View.VISIBLE
        message.text = appContext.getString(org.eu.mumulhl.ciyue.R.string.screen_ocr_error)
    }

    fun dismiss() {
        if (!shown) return
        shown = false
        windowManager?.let { runCatching { it.removeView(root) } }
        windowManager = null
        // The bitmap is left to the garbage collector: OCR may still be
        // reading it when the user closes the overlay, and recycling it here
        // would race that task.
    }

    private fun buildProgressPanel() {
        progressPanel.orientation = LinearLayout.VERTICAL
        progressPanel.gravity = Gravity.CENTER
        progressPanel.setPadding(dp(28), dp(20), dp(28), dp(20))
        progressPanel.background = GradientDrawable().apply {
            cornerRadius = dp(18).toFloat()
            setColor(0xDD111827.toInt())
        }
        progress.isIndeterminate = true
        progressPanel.addView(progress)
        message.apply {
            setTextColor(Color.WHITE)
            textSize = 14f
            gravity = Gravity.CENTER
            setPadding(0, dp(10), 0, 0)
            text = appContext.getString(
                org.eu.mumulhl.ciyue.R.string.screen_ocr_recognizing,
            )
        }
        progressPanel.addView(message)
    }

    private fun buildToolbar() {
        toolbar.orientation = LinearLayout.HORIZONTAL
        toolbar.gravity = Gravity.CENTER_VERTICAL
        toolbar.setPadding(dp(16), dp(8), dp(8), dp(8))
        toolbar.background = GradientDrawable().apply {
            cornerRadius = dp(20).toFloat()
            setColor(0xE6111827.toInt())
        }

        val hint = TextView(appContext).apply {
            text = appContext.getString(org.eu.mumulhl.ciyue.R.string.screen_ocr_select_hint)
            setTextColor(Color.WHITE)
            textSize = 13f
            maxLines = 2
        }
        toolbar.addView(
            hint,
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f),
        )

        toolbar.addView(actionLabel(
            org.eu.mumulhl.ciyue.R.string.screen_ocr_rescan,
        ) { callbacks.onRescan() })
        toolbar.addView(actionLabel(
            org.eu.mumulhl.ciyue.R.string.screen_ocr_close,
        ) { callbacks.onClose() })
    }

    private fun actionLabel(stringRes: Int, onClick: () -> Unit): TextView =
        TextView(appContext).apply {
            text = appContext.getString(stringRes)
            setTextColor(Color.WHITE)
            textSize = 13f
            setPadding(dp(12), dp(8), dp(12), dp(8))
            isClickable = true
            isFocusable = true
            setOnClickListener { onClick() }
        }

    private fun showMessage(text: String) {
        progress.visibility = View.GONE
        progressPanel.visibility = View.VISIBLE
        message.text = text
    }

    private fun toolbarParams(): FrameLayout.LayoutParams =
        FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.TOP,
        ).apply {
            leftMargin = dp(12)
            rightMargin = dp(12)
            topMargin = statusBarHeight() + dp(8)
        }

    private fun centeredParams(): FrameLayout.LayoutParams =
        FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.WRAP_CONTENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.CENTER,
        )

    @SuppressLint("InternalInsetResource", "DiscouragedApi")
    private fun statusBarHeight(): Int {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val manager =
                appContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
            val insets = manager.maximumWindowMetrics.windowInsets
            return insets.getInsets(
                WindowInsets.Type.statusBars() or WindowInsets.Type.displayCutout(),
            ).top
        }
        val id = appContext.resources.getIdentifier(
            "status_bar_height",
            "dimen",
            "android",
        )
        return if (id > 0) appContext.resources.getDimensionPixelSize(id) else dp(24)
    }

    private fun overlayType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun dp(value: Int): Int = (value * density).roundToInt()
}
