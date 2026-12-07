package org.eu.mumulhl.ciyue.screenocr

import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * The pure parts of the PP-OCR pipeline, kept free of Android and ONNX types
 * so they can be exercised by JVM tests.
 *
 * PaddleOCR's reference post-processing finds polygons in the detection map,
 * scores them, and expands ("unclips") them before perspective-cropping. Screen
 * text is axis-aligned, so connected components and their bounding boxes give
 * the same line regions without OpenCV, and the crop stays a plain bitmap
 * rectangle.
 */
internal object PaddlePostprocess {
    data class Box(
        val left: Int,
        val top: Int,
        val right: Int,
        val bottom: Int,
        val score: Float,
    )

    /** One decoded character together with its CTC alignment. */
    data class Char(
        val text: String,
        val startStep: Int,
        val endStep: Int,
        val confidence: Float,
    )

    /**
     * Turns the detector's probability map into line boxes in screenshot
     * coordinates.
     *
     * A component must be large enough to be text and its mean probability must
     * clear [boxThreshold]. The box is then expanded by the same distance
     * PaddleOCR's `unclip` uses, approximated for an axis-aligned rectangle:
     * `area * ratio / perimeter`. Expansion restores the margins that the DB
     * detector shrinks away, which the recognizer needs to see whole glyphs.
     */
    fun detectBoxes(
        probabilities: FloatArray,
        width: Int,
        height: Int,
        originalWidth: Int,
        originalHeight: Int,
        threshold: Float = 0.3f,
        boxThreshold: Float = 0.6f,
        unclipRatio: Float = 1.5f,
    ): List<Box> {
        if (width <= 0 || height <= 0) return emptyList()
        if (probabilities.size < width * height) return emptyList()

        val mask = BooleanArray(width * height)
        for (index in 0 until width * height) {
            mask[index] = probabilities[index] >= threshold
        }

        val visited = BooleanArray(width * height)
        val stack = IntArray(width * height)
        val boxes = mutableListOf<Box>()
        val scaleX = originalWidth.toFloat() / width
        val scaleY = originalHeight.toFloat() / height

        for (start in 0 until width * height) {
            if (!mask[start] || visited[start]) continue

            var stackSize = 0
            stack[stackSize++] = start
            visited[start] = true

            var minX = width
            var maxX = -1
            var minY = height
            var maxY = -1
            var count = 0
            var probabilitySum = 0f

            while (stackSize > 0) {
                val index = stack[--stackSize]
                val x = index % width
                val y = index / width
                count++
                probabilitySum += probabilities[index]
                if (x < minX) minX = x
                if (x > maxX) maxX = x
                if (y < minY) minY = y
                if (y > maxY) maxY = y

                for (dy in -1..1) {
                    val ny = y + dy
                    if (ny !in 0 until height) continue
                    for (dx in -1..1) {
                        if (dx == 0 && dy == 0) continue
                        val nx = x + dx
                        if (nx !in 0 until width) continue
                        val next = ny * width + nx
                        if (!mask[next] || visited[next]) continue
                        visited[next] = true
                        stack[stackSize++] = next
                    }
                }
            }

            val componentWidth = maxX - minX + 1
            val componentHeight = maxY - minY + 1
            if (count < 6 || min(componentWidth, componentHeight) < 3) continue
            val score = probabilitySum / count
            if (score < boxThreshold) continue

            val distance = componentWidth * componentHeight * unclipRatio /
                (2f * (componentWidth + componentHeight))
            val left = floor((minX - distance) * scaleX).toInt()
            val top = floor((minY - distance) * scaleY).toInt()
            val right = ceil((maxX + 1 + distance) * scaleX).toInt()
            val bottom = ceil((maxY + 1 + distance) * scaleY).toInt()
            val clippedLeft = left.coerceIn(0, originalWidth)
            val clippedTop = top.coerceIn(0, originalHeight)
            val clippedRight = right.coerceIn(0, originalWidth)
            val clippedBottom = bottom.coerceIn(0, originalHeight)
            if (clippedRight - clippedLeft < 2 || clippedBottom - clippedTop < 2) continue

            boxes += Box(clippedLeft, clippedTop, clippedRight, clippedBottom, score)
        }

        return sortInReadingOrder(boxes)
    }

    /**
     * Sorts top-to-bottom, then left-to-right inside a row. The second pass
     * keeps boxes whose tops differ by a few pixels from being interleaved.
     */
    private fun sortInReadingOrder(boxes: MutableList<Box>): List<Box> {
        boxes.sortWith(compareBy({ it.top }, { it.left }))
        for (index in 0 until boxes.size - 1) {
            var cursor = index
            while (cursor >= 0) {
                val current = boxes[cursor]
                val next = boxes[cursor + 1]
                if (next.top - current.top < ROW_TOLERANCE && next.left < current.left) {
                    boxes[cursor] = next
                    boxes[cursor + 1] = current
                    cursor--
                } else {
                    break
                }
            }
        }
        return boxes
    }

    /**
     * CTC greedy decoding. Blank is class 0, characters start at class 1, and
     * consecutive equal classes are one character. The alignment is kept so the
     * caller can turn every character into a tappable box.
     */
    fun decodeCtc(
        output: FloatArray,
        timeSteps: Int,
        classes: Int,
        characters: List<String>,
    ): List<Char> {
        if (timeSteps <= 0 || classes <= 0) return emptyList()
        if (output.size < timeSteps * classes) return emptyList()

        val decoded = mutableListOf<Char>()
        var previous = -1
        var startStep = -1

        fun emit(endStep: Int) {
            if (previous <= 0 || startStep < 0) return
            val index = previous - 1
            if (index in characters.indices) {
                decoded += Char(
                    text = characters[index],
                    startStep = startStep,
                    endStep = endStep,
                    confidence = output[startStep * classes + previous],
                )
            }
        }

        for (step in 0 until timeSteps) {
            val base = step * classes
            var bestIndex = 0
            var best = output[base]
            for (index in 1 until classes) {
                val value = output[base + index]
                if (value > best) {
                    best = value
                    bestIndex = index
                }
            }
            if (bestIndex != previous) {
                emit(step - 1)
                previous = bestIndex
                startStep = step
            }
        }
        emit(timeSteps - 1)
        return decoded
    }

    fun lineText(decoded: List<Char>): String =
        buildString { decoded.forEach { append(it.text) } }

    /**
     * Maps every decoded character onto the line box in screenshot pixels.
     *
     * A CTC timestep only marks where a character's probability peaks; it is
     * narrower than the glyph. Using the peak span directly leaves the last
     * letter of a word partly unhighlighted. The characters are instead given
     * adjacent Voronoi cells: the boundary between two characters is the
     * midpoint of their peaks, and the first/last cells reach the line edges.
     * Spaces take part in the division, so an internal word ends where its
     * last glyph ends rather than at the start of the next word.
     */
    fun charBoxes(
        line: TextBox,
        decoded: List<Char>,
        timeSteps: Int,
    ): List<TextBox> {
        if (decoded.isEmpty() || timeSteps <= 0 || line.width <= 0) {
            return emptyList()
        }

        val centers = decoded.map { (it.startStep + it.endStep + 1) / 2.0 }
        val boundaries = DoubleArray(decoded.size + 1)
        boundaries[0] = 0.0
        boundaries[decoded.size] = timeSteps.toDouble()
        for (index in 1 until decoded.size) {
            boundaries[index] = (centers[index - 1] + centers[index]) / 2.0
        }

        fun x(step: Double): Int =
            line.left + (line.width * step / timeSteps).roundToInt()

        return decoded.indices.map { index ->
            val left = x(boundaries[index]).coerceIn(line.left, line.right - 1)
            val right = x(boundaries[index + 1]).coerceIn(left + 1, line.right)
            TextBox(
                left = left,
                top = line.top,
                right = right,
                bottom = line.bottom,
            )
        }
    }

    private const val ROW_TOLERANCE = 10
}
