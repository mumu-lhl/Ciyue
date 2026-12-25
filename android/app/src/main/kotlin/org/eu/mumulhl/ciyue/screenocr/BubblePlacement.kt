package org.eu.mumulhl.ciyue.screenocr

/**
 * Pure geometry for the floating bubble's edge states.
 *
 * `x` is the window's left edge in screen pixels. A bubble left away from the
 * left and right edges stays fully visible where the user put it. At an edge
 * it can hide halfway past the edge, leaving only half visible and tappable.
 */
internal object BubblePlacement {
    /** Rightmost `x` that shows the whole bubble with the edge margin. */
    fun maxX(screenWidth: Int, width: Int, margin: Int): Int =
        (screenWidth - width - margin).coerceAtLeast(0)

    /** Lowest `y` that shows the whole bubble with the edge margin. */
    fun maxY(screenHeight: Int, height: Int, margin: Int): Int =
        (screenHeight - height - margin).coerceAtLeast(0)

    /** `x` that shows the whole bubble against the given edge. */
    fun snapX(left: Boolean, screenWidth: Int, width: Int, margin: Int): Int =
        if (left) 0 else maxX(screenWidth, width, margin)

    /** `x` that leaves exactly half the bubble visible at the given edge. */
    fun hideX(left: Boolean, screenWidth: Int, width: Int): Int =
        if (left) -width / 2 else screenWidth - width / 2

    /** Which edge the bubble belongs to, decided by its center. */
    fun nearestEdgeIsLeft(x: Int, width: Int, screenWidth: Int): Boolean =
        x + width / 2 < screenWidth / 2

    /** True when [x] is close enough to a horizontal edge to hide there. */
    fun isOnEdge(
        x: Int,
        screenWidth: Int,
        width: Int,
        margin: Int,
        tolerance: Int,
    ): Boolean {
        val leftSnap = snapX(true, screenWidth, width, margin)
        val rightSnap = snapX(false, screenWidth, width, margin)
        return x <= leftSnap + tolerance || x >= rightSnap - tolerance
    }

    /**
     * Whether an idle bubble should hide. An interior placement stays visible
     * even if a display-size change clamps its coordinates to an edge, and an
     * active touch must never be hidden mid-gesture.
     */
    fun canHide(edgeDocked: Boolean, touching: Boolean): Boolean =
        edgeDocked && !touching
}
