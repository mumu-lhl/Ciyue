package org.eu.mumulhl.ciyue.screenocr

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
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
 * before (and without) the floating dictionary engine. Dragging moves it, and
 * a tap without movement starts a capture. Dropping it away from the edges
 * leaves it fully visible where the user placed it. Dropping it at the left or
 * right edge snaps it there and, when idle, slides it half past that edge and
 * dims it, leaving a small handle that does not cover the text being read.
 * Touching the handle brings the whole button back, and the tap still fires in
 * one gesture.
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
    private var hidden = false
    private var edgeDocked = true
    private var touching = false
    private var edgeLeft = false
    private val handler = Handler(Looper.getMainLooper())
    private val idleRunnable = Runnable { hideToEdge() }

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
            // Half of the idle bubble has to sit past the display edge; without
            // NO_LIMITS the window manager clamps it fully on-screen.
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            // Absolute left/top origin: x must not mirror in right-to-left locales.
            gravity = Gravity.TOP or Gravity.LEFT
            x = maxX(size)
            y = ((screenHeight() - size) / 2).coerceIn(0, maxY(size))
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
                    cancelAnimation()
                    cancelIdle()
                    restore()
                    touching = true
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
                    touching = false
                    if (moved) {
                        settleAfterDrag()
                    } else {
                        container.performClick()
                    }
                    scheduleIdle()
                    true
                }

                MotionEvent.ACTION_CANCEL -> {
                    touching = false
                    if (moved) settleAfterDrag()
                    scheduleIdle()
                    true
                }

                else -> false
            }
        }

        windowManager.addView(container, layoutParams)
        view = container
        scheduleIdle()
    }

    fun setVisible(visible: Boolean) {
        val container = view ?: return
        container.visibility = if (visible) View.VISIBLE else View.GONE
        if (visible) scheduleIdle() else cancelIdle()
    }

    /** True while the overlay window is attached to the window manager. */
    fun isAttached(): Boolean = view != null

    /** Keeps the bubble on screen after a rotation or a display-size change. */
    fun clampToScreen() {
        val container = view ?: return
        val layoutParams = params ?: return
        cancelAnimation()
        layoutParams.y = layoutParams.y.coerceIn(0, maxY(layoutParams.height))
        layoutParams.x = if (hidden) {
            BubblePlacement.hideX(edgeLeft, screenWidth(), layoutParams.width)
        } else {
            layoutParams.x.coerceIn(0, maxX(layoutParams.width))
        }
        container.alpha = if (hidden) HIDDEN_ALPHA else 1f
        runCatching { windowManager.updateViewLayout(container, layoutParams) }
        scheduleIdle()
    }

    fun remove() {
        cancelIdle()
        cancelAnimation()
        view?.let { runCatching { windowManager.removeView(it) } }
        view = null
        params = null
        hidden = false
        edgeDocked = true
        touching = false
    }

    private fun scheduleIdle() {
        cancelIdle()
        handler.postDelayed(idleRunnable, IDLE_DELAY_MS)
    }

    private fun cancelIdle() = handler.removeCallbacks(idleRunnable)

    private fun settleAfterDrag() {
        val container = view ?: return
        val layoutParams = params ?: return
        layoutParams.y = layoutParams.y.coerceIn(0, maxY(layoutParams.height))
        val onEdge = BubblePlacement.isOnEdge(
            layoutParams.x,
            screenWidth(),
            layoutParams.width,
            edgeMargin(),
            edgeTolerance(),
        )
        edgeDocked = onEdge
        if (onEdge) {
            snapToEdge()
        } else {
            cancelAnimation()
            hidden = false
            container.alpha = 1f
            layoutParams.x = layoutParams.x.coerceIn(0, maxX(layoutParams.width))
            runCatching { windowManager.updateViewLayout(container, layoutParams) }
        }
    }

    private fun snapToEdge() {
        val container = view ?: return
        val layoutParams = params ?: return
        layoutParams.y = layoutParams.y.coerceIn(0, maxY(layoutParams.height))
        edgeLeft = BubblePlacement.nearestEdgeIsLeft(
            layoutParams.x,
            layoutParams.width,
            screenWidth(),
        )
        animateX(container, layoutParams, snapX(edgeLeft, layoutParams.width))
    }

    private fun hideToEdge() {
        val container = view ?: return
        val layoutParams = params ?: return
        if (!BubblePlacement.canHide(edgeDocked, touching)) return
        hidden = true
        edgeLeft = !isOnRight(layoutParams)
        container.alpha = HIDDEN_ALPHA
        animateX(
            container,
            layoutParams,
            BubblePlacement.hideX(edgeLeft, screenWidth(), layoutParams.width),
        )
    }

    private fun restore() {
        val container = view ?: return
        val layoutParams = params ?: return
        if (!hidden) return
        hidden = false
        container.alpha = 1f
        layoutParams.x = layoutParams.x.coerceIn(0, maxX(layoutParams.width))
        runCatching { windowManager.updateViewLayout(container, layoutParams) }
    }

    private fun animateX(
        container: View,
        layoutParams: WindowManager.LayoutParams,
        target: Int,
    ) {
        cancelAnimation()
        val start = layoutParams.x
        if (start == target) return
        snapAnimator = ValueAnimator.ofInt(start, target).apply {
            duration = SNAP_DURATION_MS
            addUpdateListener { animation ->
                layoutParams.x = animation.animatedValue as Int
                runCatching { windowManager.updateViewLayout(container, layoutParams) }
            }
            addListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: Animator) {
                    if (snapAnimator === animation) snapAnimator = null
                }
            })
            start()
        }
    }

    private fun cancelAnimation() {
        val animator = snapAnimator ?: return
        snapAnimator = null
        animator.cancel()
    }

    private fun isOnRight(layoutParams: WindowManager.LayoutParams): Boolean =
        layoutParams.x + layoutParams.width / 2 >= screenWidth() / 2

    private fun snapX(left: Boolean, width: Int): Int =
        BubblePlacement.snapX(left, screenWidth(), width, edgeMargin())

    private fun maxX(width: Int): Int =
        BubblePlacement.maxX(screenWidth(), width, edgeMargin())

    private fun maxY(height: Int): Int =
        BubblePlacement.maxY(screenHeight(), height, edgeMargin())

    private fun edgeMargin(): Int = dp(8)

    private fun edgeTolerance(): Int = dp(16)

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

    private fun dp(value: Int): Int = (value * density).roundToInt()

    private companion object {
        /** How long the bubble stays fully visible after a touch. */
        const val IDLE_DELAY_MS = 1_250L
        const val SNAP_DURATION_MS = 180L
        const val HIDDEN_ALPHA = 0.6f
    }
}
