package org.eu.mumulhl.ciyue.screenocr

import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class PaddlePostprocessTest {
    @Test
    fun `detects and expands a text component`() {
        val width = 20
        val height = 10
        val probabilities = FloatArray(width * height) { 0.05f }
        for (y in 3..5) {
            for (x in 5..8) {
                probabilities[y * width + x] = 0.9f
            }
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = 40,
            originalHeight = 20,
        )

        assertEquals(1, boxes.size)
        val box = boxes.single()
        // The 4x3 block at (5, 3) becomes (10, 6)-(18, 12) after scaling and
        // is expanded by roughly one detection pixel on every side.
        assertTrue(box.left in 6..10)
        assertTrue(box.top in 2..6)
        assertTrue(box.right in 18..22)
        assertTrue(box.bottom in 12..16)
        assertTrue(box.score > 0.85f)
    }

    @Test
    fun `ignores components below the box score threshold`() {
        val probabilities = FloatArray(20 * 10) { 0.05f }
        for (y in 3..5) {
            for (x in 5..8) {
                probabilities[y * 20 + x] = 0.5f
            }
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = 20,
            height = 10,
            originalWidth = 40,
            originalHeight = 20,
        )

        assertTrue(boxes.isEmpty())
    }

    @Test
    fun `merges fragments separated by a small horizontal gap`() {
        val width = 30
        val height = 10
        val probabilities = FloatArray(width * height) { 0.05f }
        for (y in 3..5) {
            for (x in 4..6) probabilities[y * width + x] = 0.9f
            for (x in 11..14) probabilities[y * width + x] = 0.9f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
            unclipRatio = 0f,
        )

        assertEquals(1, boxes.size)
        val box = boxes.single()
        assertEquals(4, box.left)
        assertEquals(15, box.right)
    }

    @Test
    fun `keeps a faint leading glyph without lowering the box score`() {
        val width = 24
        val height = 10
        val probabilities = FloatArray(width * height) { 0.05f }
        for (y in 3..5) {
            // Faint leading glyph: above the connectivity threshold but below
            // the scoring threshold.
            for (x in 4..6) probabilities[y * width + x] = 0.24f
            // Strong rest of the line.
            for (x in 7..12) probabilities[y * width + x] = 0.8f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
            unclipRatio = 0f,
        )

        assertEquals(1, boxes.size)
        val box = boxes.single()
        assertEquals(4, box.left)
        assertEquals(13, box.right)
        assertTrue(box.score > 0.75f)
    }

    @Test
    fun `faint pixels do not drag the box score below the threshold`() {
        val width = 24
        val height = 10
        val probabilities = FloatArray(width * height) { 0.05f }
        for (y in 3..5) {
            for (x in 4..10) probabilities[y * width + x] = 0.21f
            for (x in 11..14) probabilities[y * width + x] = 0.65f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
            unclipRatio = 0f,
        )

        assertEquals(1, boxes.size)
        val box = boxes.single()
        assertEquals(4, box.left)
        assertEquals(15, box.right)
        assertTrue(box.score in 0.63f..0.67f)
    }

    @Test
    fun `orders boxes left to right inside a row`() {
        val width = 30
        val height = 10
        val probabilities = FloatArray(width * height) { 0.05f }
        for (y in 2..4) {
            for (x in 20..24) probabilities[y * width + x] = 0.9f
            for (x in 4..8) probabilities[y * width + x] = 0.9f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = 30,
            originalHeight = 10,
        )

        assertEquals(2, boxes.size)
        assertTrue(boxes[0].left < boxes[1].left)
    }

    @Test
    fun `keeps separate rows in top to bottom order`() {
        val width = 30
        val height = 10
        val probabilities = FloatArray(width * height) { 0.05f }
        // Upper row is on the right, lower row on the left, and their tops
        // differ by less than the old row tolerance.
        for (y in 0..2) {
            for (x in 20..23) probabilities[y * width + x] = 0.9f
        }
        for (y in 5..7) {
            for (x in 4..7) probabilities[y * width + x] = 0.9f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(2, boxes.size)
        assertTrue(boxes[0].top < boxes[1].top)
        assertTrue(boxes[0].left > boxes[1].left)
    }

    @Test
    fun `orders overlapping slanted lines by their oriented centre`() {
        val width = 220
        val height = 140
        val probabilities = FloatArray(width * height) { 0.05f }
        val angle = Math.toRadians(20.0)
        fun fillLine(centerX: Double, centerY: Double, halfWidth: Double) {
            val alongX = cos(angle)
            val alongY = sin(angle)
            for (y in 0 until height) {
                for (x in 0 until width) {
                    val dx = x + 0.5 - centerX
                    val dy = y + 0.5 - centerY
                    val along = dx * alongX + dy * alongY
                    val across = -dx * alongY + dy * alongX
                    if (abs(along) <= halfWidth && abs(across) <= 5.0) {
                        probabilities[y * width + x] = 0.9f
                    }
                }
            }
        }
        // The upper line starts farther right, so a plain left-to-right sweep
        // once their tall bounding boxes overlap would put it second.
        fillLine(centerX = 120.0, centerY = 42.0, halfWidth = 40.0)
        fillLine(centerX = 95.0, centerY = 62.0, halfWidth = 48.0)

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(2, boxes.size)
        val firstCenterY = boxes[0].quad.let {
            (it.topLeft.y + it.topRight.y + it.bottomRight.y + it.bottomLeft.y) / 4f
        }
        val secondCenterY = boxes[1].quad.let {
            (it.topLeft.y + it.topRight.y + it.bottomRight.y + it.bottomLeft.y) / 4f
        }
        assertTrue(firstCenterY < secondCenterY - 10f)
    }

    @Test
    fun `keeps tightly spaced slanted lines separate`() {
        val width = 160
        val height = 110
        val probabilities = FloatArray(width * height) { 0.05f }
        val angle = Math.toRadians(-13.0)
        val alongX = cos(angle)
        val alongY = sin(angle)
        val normalX = -alongY
        val normalY = alongX
        fun fillLine(centerX: Double, centerY: Double, halfWidth: Double) {
            for (y in 0 until height) {
                for (x in 0 until width) {
                    val dx = x + 0.5 - centerX
                    val dy = y + 0.5 - centerY
                    val along = dx * alongX + dy * alongY
                    val across = dx * normalX + dy * normalY
                    if (abs(along) <= halfWidth && abs(across) <= 2.0) {
                        probabilities[y * width + x] = 0.9f
                    }
                }
            }
        }
        // Two tightly stacked lines tilted upwards to the right, like a small
        // two-line label. Their closest pixels are close enough for a vertical
        // bridge to join them into one unreadable strip.
        fillLine(centerX = 70.0, centerY = 40.0, halfWidth = 18.0)
        fillLine(
            centerX = 70.0 + normalX * 8.0,
            centerY = 40.0 + normalY * 8.0,
            halfWidth = 27.0,
        )

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(2, boxes.size)
        val firstCenterY = boxes[0].quad.let {
            (it.topLeft.y + it.topRight.y + it.bottomRight.y + it.bottomLeft.y) / 4f
        }
        val secondCenterY = boxes[1].quad.let {
            (it.topLeft.y + it.topRight.y + it.bottomRight.y + it.bottomLeft.y) / 4f
        }
        assertTrue(firstCenterY < secondCenterY)
    }

    @Test
    fun `keeps bottom-aligned mixed height boxes in one row`() {
        val width = 90
        val height = 40
        val probabilities = FloatArray(width * height) { 0.05f }
        // A small label on the left next to a much taller price on the right,
        // both sitting on the same baseline.
        for (y in 24..29) {
            for (x in 5..24) probabilities[y * width + x] = 0.9f
        }
        for (y in 6..29) {
            for (x in 40..79) probabilities[y * width + x] = 0.9f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(2, boxes.size)
        assertTrue(boxes[0].left < boxes[1].left)
        assertTrue(boxes[0].top > boxes[1].top)
    }

    @Test
    fun `orders parallel slanted rows in a consistent orientation frame`() {
        val width = 220
        val height = 140
        val probabilities = FloatArray(width * height) { 0.05f }
        // Parallel lines descending to the right. The upper line is long and
        // the lower line short and left-aligned, so the lower line's global
        // centre y is above the upper line's centre y.
        for (x in 20..179) {
            for (dy in 0..2) {
                val y = x / 2 + 10 + dy
                if (y in 0 until height) probabilities[y * width + x] = 0.9f
            }
        }
        for (x in 20..59) {
            for (dy in 0..2) {
                val y = x / 2 + 35 + dy
                if (y in 0 until height) probabilities[y * width + x] = 0.9f
            }
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(2, boxes.size)
        val angle = atan2(1.0, 2.0)
        val axisX = cos(angle).toFloat()
        val axisY = sin(angle).toFloat()
        fun normalOffset(box: PaddlePostprocess.Box): Float {
            val quad = box.quad
            val cx = (quad.topLeft.x + quad.topRight.x + quad.bottomRight.x + quad.bottomLeft.x) / 4f
            val cy = (quad.topLeft.y + quad.topRight.y + quad.bottomRight.y + quad.bottomLeft.y) / 4f
            return -axisY * cx + axisX * cy
        }
        assertTrue(normalOffset(boxes[0]) < normalOffset(boxes[1]))
    }

    @Test
    fun `keeps upright tall glyph components left to right`() {
        val width = 40
        val height = 16
        val probabilities = FloatArray(width * height) { 0.05f }
        // Two tall glyph-sized components: their long axes point vertically,
        // so they must not turn the shared reading frame sideways.
        for (y in 3..10) {
            for (x in 4..7) probabilities[y * width + x] = 0.9f
            for (x in 20..23) probabilities[y * width + x] = 0.9f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(2, boxes.size)
        assertTrue(boxes[0].left < boxes[1].left)
    }

    @Test
    fun `does not let a tall divider bridge separate rows`() {
        val width = 64
        val height = 48
        val probabilities = FloatArray(width * height) { 0.05f }
        // Two left-column text rows separated by an oversized component on
        // the right that spans both rows.
        for (y in 10..14) {
            for (x in 5..20) probabilities[y * width + x] = 0.9f
        }
        for (y in 5..35) {
            for (x in 35..44) probabilities[y * width + x] = 0.9f
        }
        for (y in 30..34) {
            for (x in 5..20) probabilities[y * width + x] = 0.9f
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(3, boxes.size)
        fun centerY(box: PaddlePostprocess.Box): Float = (
            box.quad.topLeft.y +
                box.quad.topRight.y +
                box.quad.bottomRight.y +
                box.quad.bottomLeft.y
        ) / 4f
        assertTrue(centerY(boxes[0]) < centerY(boxes[1]))
        assertTrue(centerY(boxes[1]) < centerY(boxes[2]))
    }

    @Test
    fun `uses short slanted lines for the reading frame`() {
        val width = 120
        val height = 110
        val probabilities = FloatArray(width * height) { 0.05f }
        val angle = atan2(-1.0, 2.0)
        val alongX = cos(angle)
        val alongY = sin(angle)
        val normalX = -alongY
        val normalY = alongX
        fun fillLine(centerX: Double, centerY: Double) {
            for (y in 0 until height) {
                for (x in 0 until width) {
                    val dx = x + 0.5 - centerX
                    val dy = y + 0.5 - centerY
                    val along = dx * alongX + dy * alongY
                    val across = dx * normalX + dy * normalY
                    if (abs(along) <= 10.0 && abs(across) <= 4.0) {
                        probabilities[y * width + x] = 0.9f
                    }
                }
            }
        }
        // Two short slanted components on one line. Recognition expansion
        // lowers their aspect ratio, but they are still line-like enough to
        // define the reading direction; the horizontal fallback would put the
        // right component first.
        fillLine(centerX = 30.0, centerY = 70.0)
        fillLine(centerX = 70.0, centerY = 50.0)

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(2, boxes.size)
        assertTrue(boxes[0].left < boxes[1].left)
    }

    @Test
    fun `decodes CTC with blanks and repeated characters`() {
        val characters = listOf("A", "B", "C")
        val classes = characters.size + 1
        val timeSteps = 6
        val output = FloatArray(timeSteps * classes)
        fun set(step: Int, index: Int, value: Float) {
            output[step * classes + index] = value
        }
        set(0, 1, 0.9f) // A
        set(1, 1, 0.8f) // A, collapsed
        set(2, 0, 0.9f) // blank
        set(3, 2, 0.7f) // B
        set(4, 2, 0.6f) // B, collapsed
        set(5, 1, 0.5f) // A again

        val decoded = PaddlePostprocess.decodeCtc(output, timeSteps, classes, characters)

        assertEquals("ABA", PaddlePostprocess.lineText(decoded))
        assertEquals(listOf(0, 3, 5), decoded.map { it.startStep })
        assertEquals(listOf(1, 4, 5), decoded.map { it.endStep })
    }

    @Test
    fun `character cells split the line at the midpoints of their peaks`() {
        val line = TextBox(left = 100, top = 10, right = 200, bottom = 30)
        val decoded = listOf(
            PaddlePostprocess.Char("A", startStep = 2, endStep = 4, confidence = 1f),
            PaddlePostprocess.Char("B", startStep = 5, endStep = 6, confidence = 1f),
            PaddlePostprocess.Char("C", startStep = 8, endStep = 8, confidence = 1f),
        )

        val boxes = PaddlePostprocess.charBoxes(line, decoded, timeSteps = 10)

        assertEquals(listOf(100, 148, 173), boxes.map { it.left })
        assertEquals(listOf(148, 173, 200), boxes.map { it.right })
        assertTrue(boxes.all { it.top == line.top && it.bottom == line.bottom })
    }

    @Test
    fun `the last character reaches the end of the line`() {
        val line = TextBox(left = 0, top = 0, right = 100, bottom = 20)
        val decoded = listOf(
            PaddlePostprocess.Char("A", startStep = 1, endStep = 1, confidence = 1f),
            PaddlePostprocess.Char("B", startStep = 3, endStep = 3, confidence = 1f),
        )

        val boxes = PaddlePostprocess.charBoxes(line, decoded, timeSteps = 10)

        // B's peak spans one step, but the highlight still covers its glyph
        // cell up to the line edge instead of stopping at the peak.
        assertEquals(25, boxes[1].left)
        assertEquals(100, boxes[1].right)
    }

    @Test
    fun `spaces separate the cells of neighbouring words`() {
        val line = TextBox(left = 0, top = 0, right = 100, bottom = 20)
        val decoded = listOf(
            PaddlePostprocess.Char("A", startStep = 1, endStep = 1, confidence = 1f),
            PaddlePostprocess.Char(" ", startStep = 4, endStep = 4, confidence = 1f),
            PaddlePostprocess.Char("B", startStep = 7, endStep = 7, confidence = 1f),
        )

        val boxes = PaddlePostprocess.charBoxes(line, decoded, timeSteps = 10)

        assertEquals(30, boxes[0].right)
        assertEquals(60, boxes[2].left)
    }

    @Test
    fun `detects a slanted text component with an oriented quad`() {
        val width = 80
        val height = 80
        val probabilities = FloatArray(width * height) { 0.05f }
        val centerX = 40.0
        val centerY = 40.0
        val angle = Math.toRadians(25.0)
        val alongX = cos(angle)
        val alongY = sin(angle)
        for (y in 0 until height) {
            for (x in 0 until width) {
                val dx = x + 0.5 - centerX
                val dy = y + 0.5 - centerY
                val along = dx * alongX + dy * alongY
                val across = -dx * alongY + dy * alongX
                if (abs(along) <= 24.0 && abs(across) <= 4.0) {
                    probabilities[y * width + x] = 0.9f
                }
            }
        }

        val boxes = PaddlePostprocess.detectBoxes(
            probabilities = probabilities,
            width = width,
            height = height,
            originalWidth = width,
            originalHeight = height,
        )

        assertEquals(1, boxes.size)
        val quad = boxes.single().quad
        val detectedAngle = atan2(
            (quad.topRight.y - quad.topLeft.y).toDouble(),
            (quad.topRight.x - quad.topLeft.x).toDouble(),
        )
        assertEquals(angle, detectedAngle, Math.toRadians(3.0))
        assertTrue(quad.width > 40f)
        assertTrue(quad.height in 6f..24f)
    }

    @Test
    fun `character cells follow a rotated line quad`() {
        val quad = rotatedQuad(
            centerX = 100f,
            centerY = 100f,
            angle = Math.toRadians(30.0),
            halfWidth = 60f,
            halfHeight = 10f,
        )
        val decoded = listOf(
            PaddlePostprocess.Char("A", startStep = 0, endStep = 0, confidence = 1f),
            PaddlePostprocess.Char("B", startStep = 8, endStep = 8, confidence = 1f),
        )

        val boxes = PaddlePostprocess.charBoxes(quad, decoded, timeSteps = 10)

        assertEquals(2, boxes.size)
        val firstX = (boxes[0].left + boxes[0].right) / 2f
        val firstY = (boxes[0].top + boxes[0].bottom) / 2f
        val secondX = (boxes[1].left + boxes[1].right) / 2f
        val secondY = (boxes[1].top + boxes[1].bottom) / 2f
        assertTrue(secondX > firstX)
        assertTrue(secondY > firstY)
        assertTrue(boxes.all { it.width > 0 && it.height > 0 })
    }

    @Test
    fun `character cells keep the line orientation`() {
        val quad = rotatedQuad(
            centerX = 100f,
            centerY = 100f,
            angle = Math.toRadians(30.0),
            halfWidth = 60f,
            halfHeight = 10f,
        )
        val decoded = listOf(
            PaddlePostprocess.Char("A", startStep = 0, endStep = 0, confidence = 1f),
            PaddlePostprocess.Char("B", startStep = 8, endStep = 8, confidence = 1f),
        )

        val cells = PaddlePostprocess.charQuads(quad, decoded, timeSteps = 10)

        assertEquals(2, cells.size)
        val angle = atan2(
            (cells[0].topRight.y - cells[0].topLeft.y).toDouble(),
            (cells[0].topRight.x - cells[0].topLeft.x).toDouble(),
        )
        assertEquals(Math.toRadians(30.0), angle, Math.toRadians(1.0))
        assertEquals(cells[0].topRight.x, cells[1].topLeft.x, 0.01f)
        assertEquals(cells[0].topRight.y, cells[1].topLeft.y, 0.01f)
    }

    @Test
    fun `rectifies a rotated quad into an upright strip`() {
        val size = 80
        val source = IntArray(size * size) { 0xFFFFFFFF.toInt() }
        val quad = rotatedQuad(
            centerX = 40f,
            centerY = 40f,
            angle = Math.toRadians(25.0),
            halfWidth = 30f,
            halfHeight = 5f,
        )
        val angle = Math.toRadians(25.0)
        val alongX = cos(angle)
        val alongY = sin(angle)
        for (y in 0 until size) {
            for (x in 0 until size) {
                val dx = x + 0.5 - 40.0
                val dy = y + 0.5 - 40.0
                val along = dx * alongX + dy * alongY
                val across = -dx * alongY + dy * alongX
                if (abs(along) <= 30.0 && abs(across) <= 5.0) {
                    source[y * size + x] = if (along < 0) {
                        0xFFFF0000.toInt()
                    } else {
                        0xFF0000FF.toInt()
                    }
                }
            }
        }

        val warped = PaddlePostprocess.warpQuad(
            source = source,
            sourceWidth = size,
            sourceHeight = size,
            quad = quad,
            destWidth = 60,
            destHeight = 10,
        )

        val left = warped[5 * 60 + 5]
        val right = warped[5 * 60 + 54]
        assertTrue((left shr 16 and 0xFF) > 200 && (left and 0xFF) < 50)
        assertTrue((right and 0xFF) > 200 && (right shr 16 and 0xFF) < 50)
    }

    private fun rotatedQuad(
        centerX: Float,
        centerY: Float,
        angle: Double,
        halfWidth: Float,
        halfHeight: Float,
    ): PaddlePostprocess.Quad {
        val axisX = cos(angle).toFloat()
        val axisY = sin(angle).toFloat()
        val downX = -axisY
        val downY = axisX
        fun point(signWidth: Float, signHeight: Float) = PaddlePostprocess.Point(
            centerX + axisX * signWidth * halfWidth + downX * signHeight * halfHeight,
            centerY + axisY * signWidth * halfWidth + downY * signHeight * halfHeight,
        )
        return PaddlePostprocess.Quad(
            topLeft = point(-1f, -1f),
            topRight = point(1f, -1f),
            bottomRight = point(1f, 1f),
            bottomLeft = point(-1f, 1f),
        )
    }
}
