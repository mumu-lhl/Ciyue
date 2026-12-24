package org.eu.mumulhl.ciyue.screenocr

/**
 * A rectangle in the coordinate space of the captured screenshot.
 *
 * Kept independent of [android.graphics.Rect] so the tokenizer can be tested
 * on the JVM without an Android runtime.
 */
data class TextBox(
    val left: Int,
    val top: Int,
    val right: Int,
    val bottom: Int,
) {
    val width: Int get() = (right - left).coerceAtLeast(0)
    val height: Int get() = (bottom - top).coerceAtLeast(0)

    fun union(other: TextBox): TextBox = TextBox(
        left = minOf(left, other.left),
        top = minOf(top, other.top),
        right = maxOf(right, other.right),
        bottom = maxOf(bottom, other.bottom),
    )

    fun contains(x: Float, y: Float): Boolean =
        x >= left && x <= right && y >= top && y <= bottom
}

/** A point in the coordinate space of the captured screenshot. */
data class OcrPoint(
    val x: Float,
    val y: Float,
)

/** One word the user can tap, in reading order. */
data class OcrToken(
    val text: String,
    val box: TextBox,
    val lineIndex: Int,
    val order: Int,
    /** Oriented outline in screenshot pixels, or empty when only [box] is known. */
    val polygon: List<OcrPoint> = emptyList(),
    /** True when whitespace separated this token from the previous one. */
    val hasWhitespaceBefore: Boolean = false,
)

data class OcrResult(
    val tokens: List<OcrToken>,
    val text: String,
    val width: Int,
    val height: Int,
)

/** One character the recognizer aligned inside a line. */
data class OcrElement(
    val text: String,
    val box: TextBox,
    /** Oriented character cell in screenshot pixels when the line is slanted. */
    val polygon: List<OcrPoint> = emptyList(),
)

data class OcrLine(
    val text: String,
    val box: TextBox,
    val elements: List<OcrElement>,
)
