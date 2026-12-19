package org.eu.mumulhl.ciyue.screenocr

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.os.Bundle
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.accessibility.AccessibilityEvent
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat
import androidx.customview.widget.ExploreByTouchHelper
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min

/**
 * Draws the frozen screenshot and makes every recognised word a tap target.
 *
 * A tap looks the word up; dragging from one word to another selects the
 * reading-order range between them, which is how a phrase is formed. The
 * selection is painted immediately so the user sees what will be sent to the
 * dictionary.
 */
class WordOverlayView(context: Context) : View(context) {
    var onSelection: ((List<OcrToken>) -> Unit)? = null
    var onEmptyTap: (() -> Unit)? = null

    private val density = resources.displayMetrics.density
    private val touchSlop = ViewConfiguration.get(context).scaledTouchSlop

    private var screenshot: Bitmap? = null
    private var tokens: List<OcrToken> = emptyList()
    private var selected: Set<Int> = emptySet()
    private var anchor: Int? = null
    private var dragging = false
    private var downX = 0f
    private var downY = 0f

    private val imagePaint = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = ContextCompat.getColor(context, org.eu.mumulhl.ciyue.R.color.screen_ocr_word_fill)
    }
    private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = dp(1.2f)
        strokeJoin = Paint.Join.ROUND
        strokeCap = Paint.Cap.ROUND
        color = ContextCompat.getColor(
            context,
            org.eu.mumulhl.ciyue.R.color.screen_ocr_word_stroke,
        )
    }
    private val selectedFillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = ContextCompat.getColor(
            context,
            org.eu.mumulhl.ciyue.R.color.screen_ocr_word_selected_fill,
        )
    }
    private val selectedStrokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = dp(2f)
        strokeJoin = Paint.Join.ROUND
        strokeCap = Paint.Cap.ROUND
        color = ContextCompat.getColor(
            context,
            org.eu.mumulhl.ciyue.R.color.screen_ocr_word_selected_stroke,
        )
    }
    private val rect = RectF()
    private val dst = RectF()
    private val path = Path()
    private val accessibilityHelper = WordAccessibilityHelper()

    init {
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        ViewCompat.setAccessibilityDelegate(this, accessibilityHelper)
    }

    fun setScreenshot(bitmap: Bitmap) {
        screenshot = bitmap
        invalidate()
        accessibilityHelper.invalidateRoot()
    }

    fun setTokens(value: List<OcrToken>) {
        tokens = value
        selected = emptySet()
        anchor = null
        invalidate()
        accessibilityHelper.invalidateRoot()
    }

    override fun onSizeChanged(width: Int, height: Int, oldWidth: Int, oldHeight: Int) {
        super.onSizeChanged(width, height, oldWidth, oldHeight)
        accessibilityHelper.invalidateRoot()
    }

    override fun dispatchHoverEvent(event: MotionEvent): Boolean =
        accessibilityHelper.dispatchHoverEvent(event) ||
            super.dispatchHoverEvent(event)

    override fun onFocusChanged(
        gainFocus: Boolean,
        direction: Int,
        previouslyFocusedRect: Rect?,
    ) {
        super.onFocusChanged(gainFocus, direction, previouslyFocusedRect)
        accessibilityHelper.onFocusChanged(gainFocus, direction, previouslyFocusedRect)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val bitmap = screenshot ?: return
        dst.set(0f, 0f, width.toFloat(), height.toFloat())
        canvas.drawBitmap(bitmap, null, dst, imagePaint)

        val scaleX = width / bitmap.width.toFloat()
        val scaleY = height / bitmap.height.toFloat()
        fun drawToken(index: Int) {
            val token = tokens[index]
            val isSelected = index in selected
            val fill = if (isSelected) selectedFillPaint else fillPaint
            val stroke = if (isSelected) selectedStrokePaint else strokePaint
            if (token.polygon.size >= 3) {
                path.reset()
                token.polygon.forEachIndexed { pointIndex, point ->
                    val x = point.x * scaleX
                    val y = point.y * scaleY
                    if (pointIndex == 0) path.moveTo(x, y) else path.lineTo(x, y)
                }
                path.close()
                canvas.drawPath(path, fill)
                canvas.drawPath(path, stroke)
            } else {
                val box = token.box
                rect.set(
                    box.left * scaleX - dp(1.5f),
                    box.top * scaleY - dp(1.5f),
                    box.right * scaleX + dp(1.5f),
                    box.bottom * scaleY + dp(1.5f),
                )
                canvas.drawRoundRect(rect, dp(3f), dp(3f), fill)
                canvas.drawRoundRect(rect, dp(3f), dp(3f), stroke)
            }
        }
        // Draw selected words last so their stronger outline stays visible.
        for (index in tokens.indices) {
            if (index !in selected) drawToken(index)
        }
        for (index in tokens.indices) {
            if (index in selected) drawToken(index)
        }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downX = event.x
                downY = event.y
                dragging = false
                val index = findToken(event.x, event.y)
                anchor = if (index >= 0) index else null
                selected = if (index >= 0) setOf(index) else emptySet()
                if (index >= 0) {
                    performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                }
                invalidate()
                accessibilityHelper.invalidateRoot()
                parent?.requestDisallowInterceptTouchEvent(index >= 0)
                return true
            }

            MotionEvent.ACTION_MOVE -> {
                val start = anchor ?: return true
                if (!dragging &&
                    hypot(event.x - downX, event.y - downY) > touchSlop
                ) {
                    dragging = true
                }
                if (dragging) {
                    val current = findToken(event.x, event.y)
                    if (current >= 0) {
                        val low = min(start, current)
                        val high = max(start, current)
                        selected = (low..high).toSet()
                        invalidate()
                        accessibilityHelper.invalidateRoot()
                    }
                }
                return true
            }

            MotionEvent.ACTION_UP -> {
                val start = anchor
                anchor = null
                if (start != null) {
                    if (dragging ||
                        hypot(event.x - downX, event.y - downY) > touchSlop
                    ) {
                        dragging = true
                        val current = findToken(event.x, event.y)
                        if (current >= 0) {
                            val low = min(start, current)
                            val high = max(start, current)
                            selected = (low..high).toSet()
                            invalidate()
                            accessibilityHelper.invalidateRoot()
                        }
                    }
                    val chosen = if (dragging) {
                        selected.sorted().mapNotNull { tokens.getOrNull(it) }
                    } else {
                        performClick()
                        listOfNotNull(tokens.getOrNull(start))
                    }
                    if (chosen.isNotEmpty()) {
                        onSelection?.invoke(chosen)
                    }
                } else if (hypot(event.x - downX, event.y - downY) <= touchSlop) {
                    onEmptyTap?.invoke()
                }
                dragging = false
                return true
            }

            MotionEvent.ACTION_CANCEL -> {
                anchor = null
                dragging = false
                selected = emptySet()
                invalidate()
                accessibilityHelper.invalidateRoot()
                return true
            }
        }
        return true
    }

    override fun performClick(): Boolean {
        super.performClick()
        return true
    }

    private fun findToken(x: Float, y: Float): Int {
        val bitmap = screenshot ?: return -1
        val scaleX = bitmap.width / width.toFloat()
        val scaleY = bitmap.height / height.toFloat()
        val bitmapX = x * scaleX
        val bitmapY = y * scaleY
        val padding = dp(2f) * scaleX

        for (index in tokens.indices.reversed()) {
            val token = tokens[index]
            if (token.polygon.size >= 3) {
                if (pointInPolygon(token.polygon, bitmapX, bitmapY) ||
                    distanceToPolygon(token.polygon, bitmapX, bitmapY) <= padding
                ) {
                    return index
                }
            } else {
                val box = token.box
                if (bitmapX >= box.left - padding &&
                    bitmapX <= box.right + padding &&
                    bitmapY >= box.top - padding &&
                    bitmapY <= box.bottom + padding
                ) {
                    return index
                }
            }
        }
        return -1
    }

    private fun pointInPolygon(
        polygon: List<OcrPoint>,
        x: Float,
        y: Float,
    ): Boolean {
        var inside = false
        var previous = polygon.lastIndex
        for (index in polygon.indices) {
            val current = polygon[index]
            val other = polygon[previous]
            if ((current.y > y) != (other.y > y) &&
                x < (other.x - current.x) * (y - current.y) /
                (other.y - current.y) + current.x
            ) {
                inside = !inside
            }
            previous = index
        }
        return inside
    }

    private fun distanceToPolygon(
        polygon: List<OcrPoint>,
        x: Float,
        y: Float,
    ): Float {
        var bestSquared = Float.MAX_VALUE
        var previous = polygon.lastIndex
        for (index in polygon.indices) {
            val current = polygon[index]
            val other = polygon[previous]
            val squared = distanceSquaredToSegment(
                x,
                y,
                current.x,
                current.y,
                other.x,
                other.y,
            )
            if (squared < bestSquared) bestSquared = squared
            previous = index
        }
        return kotlin.math.sqrt(bestSquared)
    }

    private fun distanceSquaredToSegment(
        px: Float,
        py: Float,
        ax: Float,
        ay: Float,
        bx: Float,
        by: Float,
    ): Float {
        val dx = bx - ax
        val dy = by - ay
        val lengthSquared = dx * dx + dy * dy
        val t = if (lengthSquared == 0f) {
            0f
        } else {
            (((px - ax) * dx + (py - ay) * dy) / lengthSquared)
                .coerceIn(0f, 1f)
        }
        val nearestX = ax + dx * t
        val nearestY = ay + dy * t
        val offsetX = px - nearestX
        val offsetY = py - nearestY
        return offsetX * offsetX + offsetY * offsetY
    }

    private fun selectTokenFromAccessibility(index: Int) {
        val token = tokens.getOrNull(index) ?: return
        selected = setOf(index)
        invalidate()
        accessibilityHelper.invalidateRoot()
        onSelection?.invoke(listOf(token))
    }

    private fun tokenBounds(token: OcrToken): Rect {
        val bitmap = screenshot
        val scaleX = if (bitmap != null && bitmap.width > 0) {
            width / bitmap.width.toFloat()
        } else {
            1f
        }
        val scaleY = if (bitmap != null && bitmap.height > 0) {
            height / bitmap.height.toFloat()
        } else {
            1f
        }
        var left = Float.MAX_VALUE
        var top = Float.MAX_VALUE
        var right = -Float.MAX_VALUE
        var bottom = -Float.MAX_VALUE
        if (token.polygon.size >= 3) {
            for (point in token.polygon) {
                left = min(left, point.x)
                top = min(top, point.y)
                right = max(right, point.x)
                bottom = max(bottom, point.y)
            }
        } else {
            left = token.box.left.toFloat()
            top = token.box.top.toFloat()
            right = token.box.right.toFloat()
            bottom = token.box.bottom.toFloat()
        }
        val bounds = Rect(
            floor(left * scaleX).toInt(),
            floor(top * scaleY).toInt(),
            ceil(right * scaleX).toInt(),
            ceil(bottom * scaleY).toInt(),
        )
        if (bounds.isEmpty) {
            bounds.right = bounds.left + 1
            bounds.bottom = bounds.top + 1
        }
        return bounds
    }

    private inner class WordAccessibilityHelper :
        ExploreByTouchHelper(this@WordOverlayView) {
        override fun getVirtualViewAt(x: Float, y: Float): Int {
            val index = findToken(x, y)
            return if (index >= 0) index else HOST_ID
        }

        override fun getVisibleVirtualViews(virtualViewIds: MutableList<Int>) {
            for (index in tokens.indices) {
                virtualViewIds.add(index)
            }
        }

        override fun onPopulateNodeForVirtualView(
            virtualViewId: Int,
            node: AccessibilityNodeInfoCompat,
        ) {
            val token = tokens.getOrNull(virtualViewId)
            if (token == null) {
                node.contentDescription = ""
                node.setBoundsInParent(Rect(0, 0, 1, 1))
                return
            }
            node.contentDescription = token.text
            node.isFocusable = true
            node.isClickable = true
            node.isSelected = virtualViewId in selected
            node.addAction(AccessibilityNodeInfoCompat.ACTION_CLICK)
            node.setBoundsInParent(tokenBounds(token))
        }

        override fun onPopulateEventForVirtualView(
            virtualViewId: Int,
            event: AccessibilityEvent,
        ) {
            val token = tokens.getOrNull(virtualViewId) ?: return
            event.contentDescription = token.text
        }

        override fun onPerformActionForVirtualView(
            virtualViewId: Int,
            action: Int,
            arguments: Bundle?,
        ): Boolean {
            if (action == AccessibilityNodeInfoCompat.ACTION_CLICK) {
                selectTokenFromAccessibility(virtualViewId)
                return true
            }
            return false
        }
    }

    private fun dp(value: Float): Float = value * density
}
