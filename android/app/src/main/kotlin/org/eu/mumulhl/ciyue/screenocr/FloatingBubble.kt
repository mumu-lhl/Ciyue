package org.eu.mumulhl.ciyue.screenocr

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import androidx.core.content.ContextCompat
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * The always-available trigger over other apps.
 *
 * It is a plain overlay window rather than a Flutter view so it can exist
 * before (and without) the floating dictionary engine. Dragging moves it;
 * a tap without movement starts a capture. The position snaps to the nearest
 * horizontal edge so it does not sit on top of the text the user wants to
 * read.
 */
class FloatingBubble(
    context: Context,
    private val windowManager: WindowManager,
    private val onTap: () -> Unit,
) {
    private val appContext = context.applicationContext
    private val density = appContext.resources.displayMetrics.density
    private var view: View? = null
    private var params: WindowManager.LayoutParams? = null
    private var snapAnimator: ValueAnimator? = null

    // The touch listener is the click handler: it calls performClick for taps
    // and only moves the window for drags, which lint cannot see through.
    @SuppressLint("ClickableViewAccessibility")
    fun show() {
        if (view != null) return
        if (!ScreenOcrPermissions.canDrawOverlays(appContext)) return

        val size = dp(56)
        val icon = ImageView(appContext).apply {
            setImageResource(org.eu.mumulhl.ciyue.R.drawable.ic_search)
            imageTintList = ColorStateList.valueOf(Color.WHITE)
            setPadding(dp(14), dp(14), dp(14), dp(14))
            contentDescription = appContext.getString(
                org.eu.mumulhl.ciyue.R.string.screen_ocr_bubble_description,
            )
        }
        val container = FrameLayout(appContext).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(
                    ContextCompat.getColor(
                        appContext,
                        org.eu.mumulhl.ciyue.R.color.screen_ocr_bubble,
                    ),
                )
                setStroke(dp(1), 0x33FFFFFF)
            }
            elevation = dp(6).toFloat()
            addView(icon, FrameLayout.LayoutParams(size, size))
        }

        val layoutParams = WindowManager.LayoutParams(
            size,
            size,
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = screenWidth() - size - dp(12)
            y = (screenHeight() - size) / 2
        }
        params = layoutParams

        var startX = 0
        var startY = 0
        var downX = 0f
        var downY = 0f
        var moved = false

        container.setOnClickListener { onTap() }
        container.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    snapAnimator?.cancel()
                    startX = layoutParams.x
                    startY = layoutParams.y
                    downX = event.rawX
                    downY = event.rawY
                    moved = false
                    true
                }

                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - downX).roundToInt()
                    val dy = (event.rawY - downY).roundToInt()
                    if (abs(dx) > dp(4) || abs(dy) > dp(4)) moved = true
                    layoutParams.x = startX + dx
                    layoutParams.y = startY + dy
                    runCatching { windowManager.updateViewLayout(container, layoutParams) }
                    true
                }

                MotionEvent.ACTION_UP -> {
                    if (moved) {
                        snapToEdge(container, layoutParams)
                    } else {
                        container.performClick()
                    }
                    true
                }

                MotionEvent.ACTION_CANCEL -> {
                    if (moved) snapToEdge(container, layoutParams)
                    true
                }

                else -> false
            }
        }

        windowManager.addView(container, layoutParams)
        view = container
    }

    fun setVisible(visible: Boolean) {
        view?.visibility = if (visible) View.VISIBLE else View.GONE
    }

    /** True while the overlay window is attached to the window manager. */
    fun isAttached(): Boolean = view != null

    /** Keeps the bubble on screen after a rotation or a display-size change. */
    fun clampToScreen() {
        val container = view ?: return
        val layoutParams = params ?: return
        layoutParams.x = layoutParams.x.coerceIn(0, maxX(layoutParams.width))
        layoutParams.y = layoutParams.y.coerceIn(0, maxY(layoutParams.height))
        runCatching { windowManager.updateViewLayout(container, layoutParams) }
    }

    fun remove() {
        snapAnimator?.cancel()
        snapAnimator = null
        view?.let { runCatching { windowManager.removeView(it) } }
        view = null
        params = null
    }

    private fun snapToEdge(container: View, layoutParams: WindowManager.LayoutParams) {
        layoutParams.y = layoutParams.y.coerceIn(0, maxY(layoutParams.height))
        val target = if (layoutParams.x + layoutParams.width / 2 < screenWidth() / 2) {
            0
        } else {
            maxX(layoutParams.width)
        }
        if (layoutParams.x == target) {
            runCatching { windowManager.updateViewLayout(container, layoutParams) }
            return
        }

        snapAnimator?.cancel()
        snapAnimator = ValueAnimator.ofInt(layoutParams.x, target).apply {
            duration = 160
            addUpdateListener { animator ->
                layoutParams.x = animator.animatedValue as Int
                runCatching { windowManager.updateViewLayout(container, layoutParams) }
            }
            start()
        }
    }

    private fun overlayType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun screenSize(): Pair<Int, Int> {
        val windowManager =
            appContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = windowManager.maximumWindowMetrics.bounds
            bounds.width() to bounds.height()
        } else {
            @Suppress("DEPRECATION")
            val metrics = android.util.DisplayMetrics().also {
                windowManager.defaultDisplay.getRealMetrics(it)
            }
            metrics.widthPixels to metrics.heightPixels
        }
    }

    private fun screenWidth(): Int = screenSize().first

    private fun screenHeight(): Int = screenSize().second

    private fun maxX(width: Int): Int = (screenWidth() - width).coerceAtLeast(0)

    private fun maxY(height: Int): Int = (screenHeight() - height).coerceAtLeast(0)

    private fun dp(value: Int): Int = (value * density).roundToInt()
}
