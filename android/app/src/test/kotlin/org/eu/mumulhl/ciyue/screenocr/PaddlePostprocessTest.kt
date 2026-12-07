package org.eu.mumulhl.ciyue.screenocr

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
}
