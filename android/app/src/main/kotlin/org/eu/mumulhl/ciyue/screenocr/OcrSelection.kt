package org.eu.mumulhl.ciyue.screenocr

import kotlin.math.max
import kotlin.math.min

/**
 * Resolves the words covered by a drag between two recognised tokens.
 *
 * Tokens are stored in reading order, which interleaves columns row by row:
 * on a two-pane screen the right column's lines can sit between two lines of
 * the left column. Selecting a plain index range would therefore pull in
 * unrelated words from the neighbouring column when the finger moves to the
 * next line. Instead, intermediate lines are only kept when their horizontal
 * bounds overlap the column spanned by the anchor and current lines.
 */
internal object OcrSelection {
    fun range(
        tokens: List<OcrToken>,
        anchorIndex: Int,
        currentIndex: Int,
    ): Set<Int> {
        if (tokens.isEmpty()) return emptySet()
        val start = anchorIndex.coerceIn(0, tokens.lastIndex)
        val end = currentIndex.coerceIn(0, tokens.lastIndex)
        if (start == end) return setOf(start)

        val anchor = tokens[start]
        val current = tokens[end]
        if (anchor.lineIndex == current.lineIndex) {
            val low = min(start, end)
            val high = max(start, end)
            return (low..high)
                .filter { tokens[it].lineIndex == anchor.lineIndex }
                .toSet()
        }

        val forward = start < end
        val lineBounds = lineBounds(tokens)
        val anchorBounds = lineBounds.getValue(anchor.lineIndex)
        val currentBounds = lineBounds.getValue(current.lineIndex)
        val bandLeft = min(anchorBounds.left, currentBounds.left)
        val bandRight = max(anchorBounds.right, currentBounds.right)
        val firstLine = min(anchor.lineIndex, current.lineIndex)
        val lastLine = max(anchor.lineIndex, current.lineIndex)

        val selected = mutableSetOf<Int>()
        for (index in tokens.indices) {
            val token = tokens[index]
            when {
                token.lineIndex == anchor.lineIndex -> {
                    if (forward && index >= start) selected += index
                    if (!forward && index <= start) selected += index
                }
                token.lineIndex == current.lineIndex -> {
                    if (forward && index <= end) selected += index
                    if (!forward && index >= end) selected += index
                }
                token.lineIndex in firstLine..lastLine -> {
                    val bounds = lineBounds.getValue(token.lineIndex)
                    if (bounds.right > bandLeft && bounds.left < bandRight) {
                        selected += index
                    }
                }
            }
        }
        return selected
    }

    private fun lineBounds(tokens: List<OcrToken>): Map<Int, TextBox> {
        val bounds = mutableMapOf<Int, TextBox>()
        for (token in tokens) {
            val box = token.box
            val existing = bounds[token.lineIndex]
            bounds[token.lineIndex] = existing?.union(box) ?: box
        }
        return bounds
    }
}
