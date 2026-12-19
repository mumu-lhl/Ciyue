package org.eu.mumulhl.ciyue.screenocr

import kotlin.math.max

/**
 * Geometry for dragging the screen-OCR selection toolbar.
 *
 * The toolbar keeps its laid-out position and is moved with a translation, so
 * a drag only has to keep the translated rect inside the usable screen area.
 */
internal object OverlayPanelPlacement {
    /** Returns the translation that keeps the panel horizontally in bounds. */
    fun clampX(
        translation: Float,
        baseLeft: Int,
        width: Int,
        minLeft: Int,
        maxRight: Int,
    ): Float {
        val maxLeft = max(minLeft, maxRight - width)
        return (baseLeft + translation)
            .coerceIn(minLeft.toFloat(), maxLeft.toFloat()) - baseLeft
    }

    /** Returns the translation that keeps the panel vertically in bounds. */
    fun clampY(
        translation: Float,
        baseTop: Int,
        height: Int,
        minTop: Int,
        maxBottom: Int,
    ): Float {
        val maxTop = max(minTop, maxBottom - height)
        return (baseTop + translation)
            .coerceIn(minTop.toFloat(), maxTop.toFloat()) - baseTop
    }
}
