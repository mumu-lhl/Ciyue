package org.eu.mumulhl.ciyue.screenocr

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import androidx.core.content.ContextCompat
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
    private val pinButton = ImageButton(appContext)
    private var windowManager: WindowManager? = null
    private var windowParams: WindowManager.LayoutParams? = null
    private var shown = false
    private var suspended = false
    private var dragStartRawX = 0f
    private var dragStartRawY = 0f
    private var dragStartTranslationX = 0f
    private var dragStartTranslationY = 0f

    /** Whether picking a word keeps this overlay (and its tokens) on screen. */
    var isPinned: Boolean = false
        private set

    init {
        isPinned = ScreenOcrSettings.isPinned(appContext)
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
        windowParams = params
        shown = true
        runCatching { root.requestFocus() }
    }

    /**
     * Takes the overlay out of the window manager while a lookup window is on
     * top, without losing the frozen screenshot, the tokens or the pin state.
     *
     * An overlay window is drawn above activities, so leaving it attached
     * would hide the dictionary card. Removing the window (rather than just
     * hiding the view) also guarantees no stale pixels stay above the card.
     */
    fun setSuspended(value: Boolean) {
        if (!shown || suspended == value) return
        val manager = windowManager ?: return
        suspended = value
        if (value) {
            runCatching { manager.removeView(root) }
        } else {
            val params = windowParams ?: return
            runCatching {
                manager.addView(root, params)
                root.requestFocus()
            }
        }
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
        // Harmless (and caught) when the view was already detached for a
        // lookup window; still removes it if the earlier detach failed.
        windowManager?.let { runCatching { it.removeView(root) } }
        suspended = false
        windowManager = null
        windowParams = null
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
        toolbar.setPadding(dp(8), dp(8), dp(8), dp(8))
        toolbar.background = GradientDrawable().apply {
            cornerRadius = dp(20).toFloat()
            setColor(0xE6111827.toInt())
        }
        toolbar.elevation = dp(4).toFloat()
        toolbar.setOnTouchListener { _, event -> onToolbarTouch(event) }

        val dragHandle = ImageView(appContext).apply {
            setImageResource(org.eu.mumulhl.ciyue.R.drawable.ic_drag_indicator)
            imageTintList = ColorStateList.valueOf(0xB3FFFFFF.toInt())
            scaleType = ImageView.ScaleType.FIT_CENTER
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        toolbar.addView(
            dragHandle,
            LinearLayout.LayoutParams(dp(18), dp(18)).apply { rightMargin = dp(4) },
        )

        val hint = TextView(appContext).apply {
            text = appContext.getString(org.eu.mumulhl.ciyue.R.string.screen_ocr_select_hint)
            setTextColor(0xCCFFFFFF.toInt())
            textSize = 13f
            maxLines = 2
        }
        toolbar.addView(
            hint,
            LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.WRAP_CONTENT,
                1f,
            ).apply { rightMargin = dp(8) },
        )

        toolbar.addView(
            iconButton(
                org.eu.mumulhl.ciyue.R.drawable.ic_refresh,
                org.eu.mumulhl.ciyue.R.string.screen_ocr_rescan,
            ) { callbacks.onRescan() },
            iconButtonParams(),
        )
        toolbar.addView(pinButton, iconButtonParams())
        toolbar.addView(
            iconButton(
                org.eu.mumulhl.ciyue.R.drawable.ic_close,
                org.eu.mumulhl.ciyue.R.string.screen_ocr_close,
            ) { callbacks.onClose() },
            iconButtonParams(),
        )

        buildPinButton()
    }

    private fun iconButton(
        drawableRes: Int,
        descriptionRes: Int,
        onClick: () -> Unit,
    ): ImageButton = ImageButton(appContext).apply {
        setImageResource(drawableRes)
        imageTintList = ColorStateList.valueOf(Color.WHITE)
        scaleType = ImageView.ScaleType.FIT_CENTER
        setPadding(dp(9), dp(9), dp(9), dp(9))
        contentDescription = appContext.getString(descriptionRes)
        background = circleBackground(active = false)
        isClickable = true
        isFocusable = true
        setOnClickListener { onClick() }
    }

    private fun iconButtonParams(): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(dp(40), dp(40)).apply { leftMargin = dp(4) }

    /**
     * A round button surface: a subtle translucent disc for idle actions and
     * the accent colour when the pin is on. The ripple uses the disc outline.
     */
    private fun circleBackground(active: Boolean): Drawable {
        val content = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(
                if (active) {
                    ContextCompat.getColor(
                        appContext,
                        org.eu.mumulhl.ciyue.R.color.screen_ocr_bubble,
                    )
                } else {
                    0x1FFFFFFF.toInt()
                },
            )
        }
        return RippleDrawable(ColorStateList.valueOf(0x40FFFFFF.toInt()), content, null)
    }

    private fun buildPinButton() {
        pinButton.scaleType = ImageView.ScaleType.FIT_CENTER
        pinButton.setPadding(dp(9), dp(9), dp(9), dp(9))
        pinButton.isClickable = true
        pinButton.isFocusable = true
        pinButton.setOnClickListener { setPinned(!isPinned) }
        updatePinButton()
    }

    private fun setPinned(value: Boolean) {
        if (isPinned == value) return
        isPinned = value
        ScreenOcrSettings.setPinned(appContext, value)
        updatePinButton()
    }

    private fun updatePinButton() {
        pinButton.setImageResource(
            if (isPinned) {
                org.eu.mumulhl.ciyue.R.drawable.ic_pin_filled
            } else {
                org.eu.mumulhl.ciyue.R.drawable.ic_pin
            },
        )
        pinButton.imageTintList = ColorStateList.valueOf(Color.WHITE)
        pinButton.background = circleBackground(active = isPinned)
        pinButton.contentDescription = appContext.getString(
            if (isPinned) {
                org.eu.mumulhl.ciyue.R.string.screen_ocr_unpin
            } else {
                org.eu.mumulhl.ciyue.R.string.screen_ocr_pin
            },
        )
    }

    private fun showMessage(text: String) {
        progress.visibility = View.GONE
        progressPanel.visibility = View.VISIBLE
        message.text = text
    }

    private fun onToolbarTouch(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                dragStartRawX = event.rawX
                dragStartRawY = event.rawY
                dragStartTranslationX = toolbar.translationX
                dragStartTranslationY = toolbar.translationY
                return true
            }

            MotionEvent.ACTION_MOVE -> {
                val maxWidth = root.width
                val maxHeight = root.height
                if (maxWidth <= 0 || maxHeight <= 0 || toolbar.width <= 0) return true
                val proposedX =
                    dragStartTranslationX + (event.rawX - dragStartRawX)
                val proposedY =
                    dragStartTranslationY + (event.rawY - dragStartRawY)
                toolbar.translationX = OverlayPanelPlacement.clampX(
                    translation = proposedX,
                    baseLeft = toolbar.left,
                    width = toolbar.width,
                    minLeft = 0,
                    maxRight = maxWidth,
                )
                toolbar.translationY = OverlayPanelPlacement.clampY(
                    translation = proposedY,
                    baseTop = toolbar.top,
                    height = toolbar.height,
                    minTop = statusBarHeight(),
                    maxBottom = maxHeight - navigationBarHeight(),
                )
                return true
            }

            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> return true
        }
        return false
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

    @SuppressLint("InternalInsetResource", "DiscouragedApi")
    private fun navigationBarHeight(): Int {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val manager =
                appContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
            val insets = manager.maximumWindowMetrics.windowInsets
            return insets.getInsets(
                WindowInsets.Type.navigationBars() or WindowInsets.Type.displayCutout(),
            ).bottom
        }
        val id = appContext.resources.getIdentifier(
            "navigation_bar_height",
            "dimen",
            "android",
        )
        return if (id > 0) appContext.resources.getDimensionPixelSize(id) else 0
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
