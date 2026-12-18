package org.eu.mumulhl.ciyue.screenocr

import org.junit.Assert.assertEquals
import org.junit.Test

class OverlayPanelPlacementTest {
    private val minLeft = 0
    private val maxRight = 1080
    private val minTop = 80
    private val maxBottom = 2400

    @Test
    fun `in-bounds drag translation is kept as-is`() {
        assertEquals(
            10f,
            OverlayPanelPlacement.clampX(
                translation = 10f,
                baseLeft = 12,
                width = 1056,
                minLeft = minLeft,
                maxRight = maxRight,
            ),
        )
        assertEquals(
            120f,
            OverlayPanelPlacement.clampY(
                translation = 120f,
                baseTop = 104,
                height = 64,
                minTop = minTop,
                maxBottom = maxBottom,
            ),
        )
    }

    @Test
    fun `translation stops when the panel reaches each edge`() {
        assertEquals(
            -12f,
            OverlayPanelPlacement.clampX(
                translation = -500f,
                baseLeft = 12,
                width = 600,
                minLeft = minLeft,
                maxRight = maxRight,
            ),
        )
        assertEquals(
            468f,
            OverlayPanelPlacement.clampX(
                translation = 900f,
                baseLeft = 12,
                width = 600,
                minLeft = minLeft,
                maxRight = maxRight,
            ),
        )
        assertEquals(
            -24f,
            OverlayPanelPlacement.clampY(
                translation = -500f,
                baseTop = 104,
                height = 64,
                minTop = minTop,
                maxBottom = maxBottom,
            ),
        )
        assertEquals(
            2232f,
            OverlayPanelPlacement.clampY(
                translation = 9000f,
                baseTop = 104,
                height = 64,
                minTop = minTop,
                maxBottom = maxBottom,
            ),
        )
    }

    @Test
    fun `a panel larger than the bounds stays pinned to the minimum edge`() {
        assertEquals(
            -12f,
            OverlayPanelPlacement.clampX(
                translation = 200f,
                baseLeft = 12,
                width = 1200,
                minLeft = minLeft,
                maxRight = maxRight,
            ),
        )
        assertEquals(
            -24f,
            OverlayPanelPlacement.clampY(
                translation = 1f,
                baseTop = 104,
                height = 64,
                minTop = minTop,
                maxBottom = minTop + 20,
            ),
        )
        assertEquals(
            -24f,
            OverlayPanelPlacement.clampY(
                translation = -500f,
                baseTop = 104,
                height = 64,
                minTop = minTop,
                maxBottom = minTop + 20,
            ),
        )
    }
}
