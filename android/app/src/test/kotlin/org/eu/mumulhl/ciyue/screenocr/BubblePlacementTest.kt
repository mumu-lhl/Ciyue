package org.eu.mumulhl.ciyue.screenocr

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BubblePlacementTest {
    private val screenWidth = 1080
    private val screenHeight = 2400
    private val width = 168
    private val margin = 24

    @Test
    fun `idle positions leave exactly half the bubble on screen`() {
        val left = BubblePlacement.hideX(true, screenWidth, width)
        val right = BubblePlacement.hideX(false, screenWidth, width)

        assertEquals(-width / 2, left)
        assertEquals(width / 2, left + width)
        assertEquals(screenWidth - width / 2, right)
        assertEquals(width / 2, screenWidth - right)
    }

    @Test
    fun `snapping shows the whole bubble but keeps the edge margin`() {
        assertEquals(0, BubblePlacement.snapX(true, screenWidth, width, margin))
        assertEquals(
            screenWidth - width - margin,
            BubblePlacement.snapX(false, screenWidth, width, margin),
        )
    }

    @Test
    fun `bounds never go negative on very small displays`() {
        assertEquals(0, BubblePlacement.maxX(100, width, margin))
        assertEquals(0, BubblePlacement.maxY(100, width, margin))
    }

    @Test
    fun `the nearest edge is chosen from the bubble center`() {
        assertTrue(BubblePlacement.nearestEdgeIsLeft(0, width, screenWidth))
        assertTrue(
            BubblePlacement.nearestEdgeIsLeft(
                screenWidth / 2 - width,
                width,
                screenWidth,
            ),
        )
        assertFalse(
            BubblePlacement.nearestEdgeIsLeft(
                screenWidth - width,
                width,
                screenWidth,
            ),
        )
    }

    @Test
    fun `a bubble snapped to either edge hides on the same side`() {
        val left = BubblePlacement.snapX(true, screenWidth, width, margin)
        val right = BubblePlacement.snapX(false, screenWidth, width, margin)

        assertTrue(BubblePlacement.nearestEdgeIsLeft(left, width, screenWidth))
        assertFalse(BubblePlacement.nearestEdgeIsLeft(right, width, screenWidth))
    }

    @Test
    fun `only an edge-docked bubble can hide when idle`() {
        assertTrue(BubblePlacement.canHide(edgeDocked = true, touching = false))
        assertFalse(BubblePlacement.canHide(edgeDocked = false, touching = false))
        assertFalse(BubblePlacement.canHide(edgeDocked = true, touching = true))
    }

    @Test
    fun `only positions close to a horizontal edge count as on edge`() {
        val tolerance = 40
        val rightSnap = BubblePlacement.snapX(false, screenWidth, width, margin)

        assertTrue(
            BubblePlacement.isOnEdge(
                0,
                screenWidth,
                width,
                margin,
                tolerance,
            ),
        )
        assertTrue(
            BubblePlacement.isOnEdge(
                -width / 2,
                screenWidth,
                width,
                margin,
                tolerance,
            ),
        )
        assertTrue(
            BubblePlacement.isOnEdge(
                rightSnap,
                screenWidth,
                width,
                margin,
                tolerance,
            ),
        )
        assertTrue(
            BubblePlacement.isOnEdge(
                screenWidth - width,
                screenWidth,
                width,
                margin,
                tolerance,
            ),
        )
        assertFalse(
            BubblePlacement.isOnEdge(
                tolerance + 1,
                screenWidth,
                width,
                margin,
                tolerance,
            ),
        )
        assertFalse(
            BubblePlacement.isOnEdge(
                rightSnap - tolerance - 1,
                screenWidth,
                width,
                margin,
                tolerance,
            ),
        )
        assertFalse(
            BubblePlacement.isOnEdge(
                (screenWidth - width) / 2,
                screenWidth,
                width,
                margin,
                tolerance,
            ),
        )
    }
}
