package org.eu.mumulhl.ciyue.screenocr

import java.util.Arrays
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * The pure parts of the PP-OCR pipeline, kept free of Android and ONNX types
 * so they can be exercised by JVM tests.
 *
 * PaddleOCR's reference post-processing finds polygons in the detection map,
 * scores them, and expands ("unclips") them before perspective-cropping. This
 * implementation derives an oriented minimum-area rectangle for every
 * connected component, expands it along its own axes and rectifies the crop
 * before recognition, so slanted text is not flattened into an axis-aligned
 * bounding box.
 */
internal object PaddlePostprocess {
    data class Point(
        val x: Float,
        val y: Float,
    )

    /**
     * The four corners of a text line in screenshot coordinates, ordered
     * top-left, top-right, bottom-right, bottom-left in the line's own reading
     * orientation.
     */
    data class Quad(
        val topLeft: Point,
        val topRight: Point,
        val bottomRight: Point,
        val bottomLeft: Point,
    ) {
        val minX: Float
            get() = minOf(topLeft.x, topRight.x, bottomRight.x, bottomLeft.x)

        val maxX: Float
            get() = maxOf(topLeft.x, topRight.x, bottomRight.x, bottomLeft.x)

        val minY: Float
            get() = minOf(topLeft.y, topRight.y, bottomRight.y, bottomLeft.y)

        val maxY: Float
            get() = maxOf(topLeft.y, topRight.y, bottomRight.y, bottomLeft.y)

        val width: Float
            get() = max(
                hypot(topRight.x - topLeft.x, topRight.y - topLeft.y),
                hypot(bottomRight.x - bottomLeft.x, bottomRight.y - bottomLeft.y),
            )

        val height: Float
            get() = max(
                hypot(bottomLeft.x - topLeft.x, bottomLeft.y - topLeft.y),
                hypot(bottomRight.x - topRight.x, bottomRight.y - topRight.y),
            )

        fun translated(dx: Float, dy: Float): Quad = Quad(
            topLeft = Point(topLeft.x + dx, topLeft.y + dy),
            topRight = Point(topRight.x + dx, topRight.y + dy),
            bottomRight = Point(bottomRight.x + dx, bottomRight.y + dy),
            bottomLeft = Point(bottomLeft.x + dx, bottomLeft.y + dy),
        )

        companion object {
            fun fromRect(left: Int, top: Int, right: Int, bottom: Int): Quad =
                fromRect(left.toFloat(), top.toFloat(), right.toFloat(), bottom.toFloat())

            fun fromRect(left: Float, top: Float, right: Float, bottom: Float): Quad = Quad(
                topLeft = Point(left, top),
                topRight = Point(right, top),
                bottomRight = Point(right, bottom),
                bottomLeft = Point(left, bottom),
            )
        }
    }

    data class Box(
        val left: Int,
        val top: Int,
        val right: Int,
        val bottom: Int,
        val score: Float,
        val quad: Quad = Quad.fromRect(left, top, right, bottom),
        /** Long-to-short axis ratio of the component before recognition expansion. */
        val lineAspect: Float = 1f,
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
     * A component must be large enough to be text and the mean probability of
     * its stronger pixels must clear [boxThreshold]. Fainter pixels are still
     * kept for connectivity and box bounds so a faint first glyph stays in the
     * line even though it does not lower the box score. Its minimum-area
     * rectangle is then expanded by the same distance PaddleOCR's `unclip`
     * uses (`area * ratio / perimeter`). Expansion restores the margins that
     * the DB detector shrinks away, which the recognizer needs to see whole
     * glyphs.
     */
    fun detectBoxes(
        probabilities: FloatArray,
        width: Int,
        height: Int,
        originalWidth: Int,
        originalHeight: Int,
        threshold: Float = 0.2f,
        boxThreshold: Float = 0.6f,
        unclipRatio: Float = 1.5f,
    ): List<Box> {
        if (width <= 0 || height <= 0) return emptyList()
        if (probabilities.size < width * height) return emptyList()

        val mask = BooleanArray(width * height)
        for (index in 0 until width * height) {
            mask[index] = probabilities[index] >= threshold
        }

        // DB can split one line into separate components when a glyph or a
        // word space dips just below the pixel threshold. A lower threshold
        // recovers faint edge glyphs, and a small horizontal expansion bridges
        // the gaps between fragments before grouping so a clipped first letter
        // stays part of its line. Expansion is horizontal only: tightly spaced
        // or slanted rows can be only a pixel apart vertically, and even a
        // one-pixel vertical bridge merges them into one line box. Box scores
        // still use the stronger pixels so the weaker pixels do not make a
        // line fall below boxThreshold.
        val scoreThreshold = max(threshold, 0.3f)
        val dilateX = 3
        val groupedMask = BooleanArray(width * height)
        for (y in 0 until height) {
            val row = y * width
            for (x in 0 until width) {
                if (!mask[row + x]) continue
                val startX = max(0, x - dilateX)
                val endX = min(width - 1, x + dilateX)
                for (nx in startX..endX) {
                    groupedMask[row + nx] = true
                }
            }
        }

        val visited = BooleanArray(width * height)
        val stack = IntArray(width * height)
        val componentPixels = IntArray(width * height)
        val boxes = mutableListOf<Box>()
        val scaleX = originalWidth.toFloat() / width
        val scaleY = originalHeight.toFloat() / height

        for (start in 0 until width * height) {
            if (!groupedMask[start] || visited[start]) continue

            var stackSize = 0
            stack[stackSize++] = start
            visited[start] = true

            var count = 0
            var strongCount = 0
            var probabilitySum = 0f

            while (stackSize > 0) {
                val index = stack[--stackSize]
                val x = index % width
                val y = index / width
                if (mask[index]) {
                    componentPixels[count++] = index
                    val probability = probabilities[index]
                    if (probability >= scoreThreshold) {
                        strongCount++
                        probabilitySum += probability
                    }
                }

                for (dy in -1..1) {
                    val ny = y + dy
                    if (ny !in 0 until height) continue
                    for (dx in -1..1) {
                        if (dx == 0 && dy == 0) continue
                        val nx = x + dx
                        if (nx !in 0 until width) continue
                        val next = ny * width + nx
                        if (!groupedMask[next] || visited[next]) continue
                        visited[next] = true
                        stack[stackSize++] = next
                    }
                }
            }

            if (count < 6 || strongCount < 6) continue
            val score = probabilitySum / strongCount
            if (score < boxThreshold) continue

            val rect = orientedRect(componentPixels, count, width) ?: continue
            if (min(rect.width, rect.height) < 3.0) continue

            val distance = rect.width * rect.height * unclipRatio /
                (2.0 * (rect.width + rect.height))
            val halfWidth = rect.width / 2.0 + distance
            val halfHeight = rect.height / 2.0 + distance

            fun corner(signWidth: Double, signHeight: Double): Point {
                val x = rect.centerX +
                    rect.axisX * signWidth * halfWidth +
                    rect.downX * signHeight * halfHeight
                val y = rect.centerY +
                    rect.axisY * signWidth * halfWidth +
                    rect.downY * signHeight * halfHeight
                return Point((x * scaleX).toFloat(), (y * scaleY).toFloat())
            }

            val quad = Quad(
                topLeft = corner(-1.0, -1.0),
                topRight = corner(1.0, -1.0),
                bottomRight = corner(1.0, 1.0),
                bottomLeft = corner(-1.0, 1.0),
            )
            val left = floor(quad.minX.toDouble()).toInt().coerceIn(0, originalWidth)
            val top = floor(quad.minY.toDouble()).toInt().coerceIn(0, originalHeight)
            val right = ceil(quad.maxX.toDouble()).toInt().coerceIn(0, originalWidth)
            val bottom = ceil(quad.maxY.toDouble()).toInt().coerceIn(0, originalHeight)
            if (right - left < 2 || bottom - top < 2) continue

            boxes += Box(
                left = left,
                top = top,
                right = right,
                bottom = bottom,
                score = score,
                quad = quad,
                lineAspect = (rect.width / rect.height).toFloat(),
            )
        }

        return sortInReadingOrder(boxes)
    }

    private data class HullPoint(val x: Double, val y: Double)

    private data class OrientedRect(
        val centerX: Double,
        val centerY: Double,
        val axisX: Double,
        val axisY: Double,
        val downX: Double,
        val downY: Double,
        val width: Double,
        val height: Double,
    )

    private fun cross(origin: HullPoint, a: HullPoint, b: HullPoint): Double =
        (a.x - origin.x) * (b.y - origin.y) - (a.y - origin.y) * (b.x - origin.x)

    /**
     * Fits the minimum-area rectangle around the component's pixel centres and
     * grows it by half a pixel on every side so it covers whole pixels. The
     * long axis becomes the reading direction, oriented so the text is not
     * mirrored or read right-to-left when it was merely tilted.
     */
    private fun orientedRect(
        componentPixels: IntArray,
        count: Int,
        mapWidth: Int,
    ): OrientedRect? {
        val packed = LongArray(count)
        for (index in 0 until count) {
            val pixel = componentPixels[index]
            val x = pixel % mapWidth
            val y = pixel / mapWidth
            packed[index] = (x.toLong() shl 32) or (y.toLong() and 0xFFFFFFFFL)
        }
        Arrays.sort(packed)

        val points = ArrayList<HullPoint>(count)
        for (value in packed) {
            val x = (value ushr 32).toInt()
            val y = (value and 0xFFFFFFFFL).toInt()
            points.add(HullPoint(x + 0.5, y + 0.5))
        }
        if (points.isEmpty()) return null

        val hull = ArrayList<HullPoint>(count * 2)
        for (point in points) {
            while (
                hull.size >= 2 &&
                cross(hull[hull.size - 2], hull[hull.size - 1], point) <= 0.0
            ) {
                hull.removeAt(hull.size - 1)
            }
            hull.add(point)
        }
        val lowerSize = hull.size + 1
        for (index in points.size - 2 downTo 0) {
            val point = points[index]
            while (
                hull.size >= lowerSize &&
                cross(hull[hull.size - 2], hull[hull.size - 1], point) <= 0.0
            ) {
                hull.removeAt(hull.size - 1)
            }
            hull.add(point)
        }
        if (hull.isNotEmpty()) hull.removeAt(hull.size - 1)

        if (hull.size < 3) {
            var minX = Double.POSITIVE_INFINITY
            var maxX = Double.NEGATIVE_INFINITY
            var minY = Double.POSITIVE_INFINITY
            var maxY = Double.NEGATIVE_INFINITY
            for (point in points) {
                if (point.x < minX) minX = point.x
                if (point.x > maxX) maxX = point.x
                if (point.y < minY) minY = point.y
                if (point.y > maxY) maxY = point.y
            }
            return orientedRect(
                centerX = (minX + maxX) / 2.0,
                centerY = (minY + maxY) / 2.0,
                axisX = 1.0,
                axisY = 0.0,
                downX = 0.0,
                downY = 1.0,
                width = maxX - minX + 1.0,
                height = maxY - minY + 1.0,
            )
        }

        var bestArea = Double.POSITIVE_INFINITY
        var bestUx = 1.0
        var bestUy = 0.0
        var bestVx = 0.0
        var bestVy = 1.0
        var bestMinU = 0.0
        var bestMaxU = 0.0
        var bestMinV = 0.0
        var bestMaxV = 0.0

        for (index in hull.indices) {
            val first = hull[index]
            val second = hull[(index + 1) % hull.size]
            val dx = second.x - first.x
            val dy = second.y - first.y
            val length = hypot(dx, dy)
            if (length < 1e-9) continue
            val ux = dx / length
            val uy = dy / length
            val vx = -uy
            val vy = ux

            var minU = Double.POSITIVE_INFINITY
            var maxU = Double.NEGATIVE_INFINITY
            var minV = Double.POSITIVE_INFINITY
            var maxV = Double.NEGATIVE_INFINITY
            for (point in hull) {
                val u = point.x * ux + point.y * uy
                val v = point.x * vx + point.y * vy
                if (u < minU) minU = u
                if (u > maxU) maxU = u
                if (v < minV) minV = v
                if (v > maxV) maxV = v
            }
            val area = (maxU - minU) * (maxV - minV)
            if (area < bestArea - 1e-9) {
                bestArea = area
                bestUx = ux
                bestUy = uy
                bestVx = vx
                bestVy = vy
                bestMinU = minU
                bestMaxU = maxU
                bestMinV = minV
                bestMaxV = maxV
            }
        }
        if (!bestArea.isFinite()) return null

        val midU = (bestMinU + bestMaxU) / 2.0
        val midV = (bestMinV + bestMaxV) / 2.0
        val centerX = bestUx * midU + bestVx * midV
        val centerY = bestUy * midU + bestVy * midV
        var width = bestMaxU - bestMinU + 1.0
        var height = bestMaxV - bestMinV + 1.0
        var axisX = bestUx
        var axisY = bestUy
        if (height > width) {
            val tempWidth = width
            width = height
            height = tempWidth
            axisX = bestVx
            axisY = bestVy
        }
        if (axisX < -1e-6 || (abs(axisX) <= 1e-6 && axisY < 0.0)) {
            axisX = -axisX
            axisY = -axisY
        }
        var downX = -axisY
        var downY = axisX
        if (downY < 0.0) {
            downX = -downX
            downY = -downY
        }
        return orientedRect(centerX, centerY, axisX, axisY, downX, downY, width, height)
    }

    private fun orientedRect(
        centerX: Double,
        centerY: Double,
        axisX: Double,
        axisY: Double,
        downX: Double,
        downY: Double,
        width: Double,
        height: Double,
    ): OrientedRect = OrientedRect(
        centerX = centerX,
        centerY = centerY,
        axisX = axisX,
        axisY = axisY,
        downX = downX,
        downY = downY,
        width = width,
        height = height,
    )

    /**
     * Sorts top-to-bottom, then left-to-right inside a row.
     *
     * Ordering happens in one orientation frame shared by all detected boxes,
     * estimated from the long line axes. This keeps parallel slanted rows
     * ordered by their perpendicular offset: a long upper row and a shorter
     * lower row do not trade places just because the tilt changes their global
     * y centres. Row membership is decided by projected interval overlap, so
     * bottom-aligned text of different heights stays on the same row.
     */
    private fun sortInReadingOrder(boxes: MutableList<Box>): List<Box> {
        if (boxes.size < 2) return boxes
        val frame = readingFrame(boxes)
        val items = boxes
            .map { sortableBox(it, frame) }
            .sortedWith(compareBy({ it.normalCenter }, { it.along }))
        val rows = mutableListOf<Row>()
        for (item in items) {
            val row = rows.lastOrNull()
            if (row != null && sharesRow(row, item)) {
                row.add(item)
            } else {
                rows += Row(item)
            }
        }
        return rows.flatMap { row ->
            row.items
                .sortedWith(compareBy({ it.along }, { it.normalCenter }))
                .map { it.box }
        }
    }

    private data class ReadingFrame(
        val axisX: Float,
        val axisY: Float,
        val normalX: Float,
        val normalY: Float,
    )

    private data class SortableBox(
        val box: Box,
        val along: Float,
        val normalCenter: Float,
        val normalMin: Float,
        val normalMax: Float,
    )

    private class Row(first: SortableBox) {
        val items = mutableListOf(first)
        var normalMin = first.normalMin
        var normalMax = first.normalMax

        fun add(item: SortableBox) {
            items += item
            // Keep only the shared core: expanding the row interval with a
            // tall component would let subsequent rows fall inside this row.
            normalMin = max(normalMin, item.normalMin)
            normalMax = min(normalMax, item.normalMax)
        }
    }

    private fun readingFrame(boxes: List<Box>): ReadingFrame {
        var sumX = 0.0
        var sumY = 0.0
        for (box in boxes) {
            val quad = box.quad
            // Only line-like horizontal-ish components should define the page
            // tilt. Check the aspect ratio before recognition expansion: the
            // added margins lower the ratio of short slanted lines, and square
            // or tall vertical glyphs must not turn the frame sideways.
            // Without such line evidence keep the horizontal fallback.
            if (box.lineAspect < 2f) continue
            val dx = ((quad.topRight.x - quad.topLeft.x) +
                (quad.bottomRight.x - quad.bottomLeft.x)) / 2.0
            val dy = ((quad.topRight.y - quad.topLeft.y) +
                (quad.bottomRight.y - quad.bottomLeft.y)) / 2.0
            if (abs(dx) < abs(dy)) continue
            val length = hypot(dx, dy)
            if (length < 1e-6) continue
            // Longer lines estimate the page tilt more reliably than short
            // fragments or punctuation-sized components.
            val weight = quad.width.toDouble() * quad.width.toDouble()
            sumX += dx / length * weight
            sumY += dy / length * weight
        }
        val length = hypot(sumX, sumY)
        val axisX: Float
        val axisY: Float
        if (length < 1e-6) {
            axisX = 1f
            axisY = 0f
        } else {
            axisX = (sumX / length).toFloat()
            axisY = (sumY / length).toFloat()
        }
        return ReadingFrame(
            axisX = axisX,
            axisY = axisY,
            normalX = -axisY,
            normalY = axisX,
        )
    }

    private fun sortableBox(box: Box, frame: ReadingFrame): SortableBox {
        val quad = box.quad
        val corners = listOf(
            quad.topLeft,
            quad.topRight,
            quad.bottomRight,
            quad.bottomLeft,
        )
        var alongSum = 0f
        var normalSum = 0f
        var normalMin = Float.POSITIVE_INFINITY
        var normalMax = Float.NEGATIVE_INFINITY
        for (corner in corners) {
            alongSum += corner.x * frame.axisX + corner.y * frame.axisY
            val normal = corner.x * frame.normalX + corner.y * frame.normalY
            normalSum += normal
            if (normal < normalMin) normalMin = normal
            if (normal > normalMax) normalMax = normal
        }
        return SortableBox(
            box = box,
            along = alongSum / corners.size,
            normalCenter = normalSum / corners.size,
            normalMin = normalMin,
            normalMax = normalMax,
        )
    }

    private fun sharesRow(row: Row, item: SortableBox): Boolean {
        val rowHeight = row.normalMax - row.normalMin
        val itemHeight = item.normalMax - item.normalMin
        if (rowHeight <= 0f || itemHeight <= 0f) return false
        val overlap = min(row.normalMax, item.normalMax) -
            max(row.normalMin, item.normalMin)
        if (overlap <= 0f) return false
        return overlap >= min(rowHeight, itemHeight) * 0.5f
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

    private fun boundaries(decoded: List<Char>, timeSteps: Int): DoubleArray {
        val centers = decoded.map { (it.startStep + it.endStep + 1) / 2.0 }
        val boundaries = DoubleArray(decoded.size + 1)
        boundaries[0] = 0.0
        boundaries[decoded.size] = timeSteps.toDouble()
        for (index in 1 until decoded.size) {
            boundaries[index] = (centers[index - 1] + centers[index]) / 2.0
        }
        return boundaries
    }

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

        val boundaries = boundaries(decoded, timeSteps)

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

    /**
     * Maps decoded characters onto an oriented line quad. Every cell keeps the
     * line's orientation, which lets the overlay highlight slanted words along
     * their baseline instead of using overlapping axis-aligned rectangles.
     */
    fun charQuads(
        quad: Quad,
        decoded: List<Char>,
        timeSteps: Int,
    ): List<Quad> {
        if (decoded.isEmpty() || timeSteps <= 0) return emptyList()
        if (quad.width <= 0f || quad.height <= 0f) return emptyList()

        val boundaries = boundaries(decoded, timeSteps)

        return decoded.indices.map { index ->
            val u0 = (boundaries[index] / timeSteps).toFloat()
            val u1 = (boundaries[index + 1] / timeSteps).toFloat()
            Quad(
                topLeft = quadPoint(quad, u0, 0f),
                topRight = quadPoint(quad, u1, 0f),
                bottomRight = quadPoint(quad, u1, 1f),
                bottomLeft = quadPoint(quad, u0, 1f),
            )
        }
    }

    fun bounds(quad: Quad): TextBox {
        val left = floor(quad.minX.toDouble()).toInt()
        val top = floor(quad.minY.toDouble()).toInt()
        val right = ceil(quad.maxX.toDouble()).toInt().coerceAtLeast(left + 1)
        val bottom = ceil(quad.maxY.toDouble()).toInt().coerceAtLeast(top + 1)
        return TextBox(left, top, right, bottom)
    }

    /**
     * Maps decoded characters onto an oriented line quad as axis-aligned
     * bounds. Kept for callers that only need a tappable rectangle.
     */
    fun charBoxes(
        quad: Quad,
        decoded: List<Char>,
        timeSteps: Int,
    ): List<TextBox> =
        charQuads(quad, decoded, timeSteps).map(::bounds)

    /**
     * Rectifies the quadrilateral into a `destWidth x destHeight` image using
     * bilinear sampling. Output pixels are packed Android ARGB, matching
     * `Bitmap.getPixels`.
     */
    fun warpQuad(
        source: IntArray,
        sourceWidth: Int,
        sourceHeight: Int,
        quad: Quad,
        destWidth: Int,
        destHeight: Int,
    ): IntArray {
        if (
            sourceWidth <= 0 || sourceHeight <= 0 ||
            destWidth <= 0 || destHeight <= 0 ||
            source.size < sourceWidth * sourceHeight
        ) {
            return IntArray(0)
        }

        fun pixelAt(x: Int, y: Int): Int {
            val cx = x.coerceIn(0, sourceWidth - 1)
            val cy = y.coerceIn(0, sourceHeight - 1)
            return source[cy * sourceWidth + cx]
        }

        val result = IntArray(destWidth * destHeight)
        for (y in 0 until destHeight) {
            val v = (y + 0.5f) / destHeight
            for (x in 0 until destWidth) {
                val u = (x + 0.5f) / destWidth
                val point = quadPoint(quad, u, v)
                val sx = point.x - 0.5f
                val sy = point.y - 0.5f
                val x0 = floor(sx.toDouble()).toInt()
                val y0 = floor(sy.toDouble()).toInt()
                val fx = sx - x0
                val fy = sy - y0
                val p00 = pixelAt(x0, y0)
                val p10 = pixelAt(x0 + 1, y0)
                val p01 = pixelAt(x0, y0 + 1)
                val p11 = pixelAt(x0 + 1, y0 + 1)
                val w00 = (1f - fx) * (1f - fy)
                val w10 = fx * (1f - fy)
                val w01 = (1f - fx) * fy
                val w11 = fx * fy

                val red = ((p00 shr 16 and 0xFF) * w00 +
                    (p10 shr 16 and 0xFF) * w10 +
                    (p01 shr 16 and 0xFF) * w01 +
                    (p11 shr 16 and 0xFF) * w11)
                    .roundToInt().coerceIn(0, 255)
                val green = ((p00 shr 8 and 0xFF) * w00 +
                    (p10 shr 8 and 0xFF) * w10 +
                    (p01 shr 8 and 0xFF) * w01 +
                    (p11 shr 8 and 0xFF) * w11)
                    .roundToInt().coerceIn(0, 255)
                val blue = ((p00 and 0xFF) * w00 +
                    (p10 and 0xFF) * w10 +
                    (p01 and 0xFF) * w01 +
                    (p11 and 0xFF) * w11)
                    .roundToInt().coerceIn(0, 255)
                result[y * destWidth + x] =
                    (0xFF shl 24) or (red shl 16) or (green shl 8) or blue
            }
        }
        return result
    }

    private fun quadPoint(quad: Quad, u: Float, v: Float): Point {
        val topX = quad.topLeft.x + (quad.topRight.x - quad.topLeft.x) * u
        val topY = quad.topLeft.y + (quad.topRight.y - quad.topLeft.y) * u
        val bottomX = quad.bottomLeft.x + (quad.bottomRight.x - quad.bottomLeft.x) * u
        val bottomY = quad.bottomLeft.y + (quad.bottomRight.y - quad.bottomLeft.y) * u
        return Point(
            x = topX + (bottomX - topX) * v,
            y = topY + (bottomY - topY) * v,
        )
    }

}
