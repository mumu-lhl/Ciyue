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

/** One word the user can tap, in reading order. */
data class OcrToken(
    val text: String,
    val box: TextBox,
    val lineIndex: Int,
    val order: Int,
)

data class OcrResult(
    val tokens: List<OcrToken>,
    val width: Int,
    val height: Int,
)

/** One character the recognizer aligned inside a line. */
data class OcrElement(
    val text: String,
    val box: TextBox,
)

data class OcrLine(
    val text: String,
    val box: TextBox,
    val elements: List<OcrElement>,
)
