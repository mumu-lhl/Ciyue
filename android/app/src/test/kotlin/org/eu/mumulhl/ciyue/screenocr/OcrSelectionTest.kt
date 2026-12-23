package org.eu.mumulhl.ciyue.screenocr

import org.junit.Assert.assertEquals
import org.junit.Test

class OcrSelectionTest {
    @Test
    fun `selects words between two tokens on the same line`() {
        val tokens = listOf(
            token("one", 0, 0, 20, 10, line = 0),
            token("two", 30, 0, 50, 10, line = 0),
            token("three", 60, 0, 80, 10, line = 0),
            token("next", 0, 20, 20, 30, line = 1),
        )

        assertEquals(setOf(0, 1, 2), OcrSelection.range(tokens, 0, 2))
        assertEquals(setOf(1, 2), OcrSelection.range(tokens, 2, 1))
    }

    @Test
    fun `skips another column when dragging to the next line`() {
        val tokens = listOf(
            token("Облик", 183, 1110, 292, 1144, line = 0),
            token("Высота", 1106, 1182, 1263, 1235, line = 1),
            token("карточки", 1282, 1184, 1480, 1237, line = 1),
            token("История", 179, 1252, 331, 1303, line = 3),
        )

        val selected = OcrSelection.range(tokens, 0, 3)

        assertEquals(setOf(0, 3), selected)
        assertEquals(
            listOf("Облик", "История"),
            selected.sorted().map { tokens[it].text },
        )
    }

    @Test
    fun `keeps only same-column words across several rows`() {
        val tokens = listOf(
            token("A", 100, 0, 300, 20, line = 0),
            token("right0", 900, 10, 1100, 30, line = 1),
            token("B", 100, 40, 300, 60, line = 2),
            token("right1", 900, 50, 1100, 70, line = 3),
            token("C", 100, 80, 300, 100, line = 4),
        )

        assertEquals(setOf(0, 2, 4), OcrSelection.range(tokens, 0, 4))
    }

    @Test
    fun `includes whole intermediate lines in a paragraph`() {
        val tokens = listOf(
            token("one", 100, 0, 150, 20, line = 0),
            token("two", 160, 0, 220, 20, line = 0),
            token("three", 100, 30, 170, 50, line = 1),
            token("four", 180, 30, 240, 50, line = 1),
            token("five", 100, 60, 160, 80, line = 2),
            token("six", 170, 60, 220, 80, line = 2),
        )

        assertEquals(setOf(0, 1, 2, 3, 4), OcrSelection.range(tokens, 0, 4))
        assertEquals(setOf(1, 2, 3, 4, 5), OcrSelection.range(tokens, 5, 1))
    }

    private fun token(
        text: String,
        left: Int,
        top: Int,
        right: Int,
        bottom: Int,
        line: Int,
    ): OcrToken = OcrToken(
        text = text,
        box = TextBox(left, top, right, bottom),
        lineIndex = line,
        order = 0,
    )
}
