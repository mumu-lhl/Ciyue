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
     * A merged line must be large enough to be text and the mean probability
     * of its stronger pixels must clear [boxThreshold]. Fainter pixels are
     * still kept for connectivity and box bounds so a faint first glyph stays
     * in the line even though it does not lower the box score. The line's
     * minimum-area rectangle is then expanded by the same distance PaddleOCR's
     * `unclip` uses (`area * ratio / perimeter`). Expansion restores the
     * margins that the DB detector shrinks away, which the recognizer needs to
     * see whole glyphs.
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
        // recovers faint edge glyphs, and same-row fragments are merged across
        // small horizontal gaps relative to glyph height so a clipped first
        // letter stays part of its line without joining separate columns or
        // rows. Box scores still use the stronger pixels so the weaker pixels
        // do not make a line fall below boxThreshold.
        val scoreThreshold = max(threshold, 0.3f)
        val strongMask = BooleanArray(width * height) {
            probabilities[it] >= scoreThreshold
        }
        val stack = IntArray(width * height)
        val labels = IntArray(width * height) { -1 }
        val allPixels = IntArray(width * height)
        var pixelCursor = 0
        val components = mutableListOf<RawComponent>()
        val pendingUnions = mutableListOf<Pair<Int, Int>>()

        fun scanComponents(
            sourceMask: BooleanArray,
            weakPass: Boolean,
            strongComponentCount: Int,
        ) {
            for (start in 0 until width * height) {
                if (!sourceMask[start] || labels[start] != -1) continue

                val componentId = components.size
                val pixelStart = pixelCursor
                var stackSize = 0
                stack[stackSize++] = start
                labels[start] = componentId
                val adjacentStrong = mutableSetOf<Int>()

                var count = 0
                var strongCount = 0
                var probabilitySum = 0f
                var minX = Int.MAX_VALUE
                var minY = Int.MAX_VALUE
                var maxX = Int.MIN_VALUE
                var maxY = Int.MIN_VALUE

                while (stackSize > 0) {
                    val index = stack[--stackSize]
                    val x = index % width
                    val y = index / width
                    allPixels[pixelCursor++] = index
                    count++
                    if (x < minX) minX = x
                    if (x > maxX) maxX = x
                    if (y < minY) minY = y
                    if (y > maxY) maxY = y
                    val probability = probabilities[index]
                    if (probability >= scoreThreshold) {
                        strongCount++
                        probabilitySum += probability
                    }

                    for (dy in -1..1) {
                        val ny = y + dy
                        if (ny !in 0 until height) continue
                        for (dx in -1..1) {
                            if (dx == 0 && dy == 0) continue
                            val nx = x + dx
                            if (nx !in 0 until width) continue
                            val next = ny * width + nx
                            if (weakPass) {
                                val neighborLabel = labels[next]
                                if (neighborLabel in 0 until strongComponentCount) {
                                    adjacentStrong += neighborLabel
                                }
                            }
                            if (!sourceMask[next] || labels[next] != -1) continue
                            labels[next] = componentId
                            stack[stackSize++] = next
                        }
                    }
                }

                if (weakPass && adjacentStrong.size > 1) {
                    // This faint run bridges separate strong rows/seeds.
                    // Dropping it keeps those strong components apart.
                    pixelCursor = pixelStart
                    continue
                }
                components += RawComponent(
                    start = pixelStart,
                    count = count,
                    minX = minX,
                    minY = minY,
                    maxX = maxX,
                    maxY = maxY,
                    strongCount = strongCount,
                    probabilitySum = probabilitySum,
                )
                if (weakPass && adjacentStrong.size == 1) {
                    pendingUnions += componentId to adjacentStrong.first()
                }
            }
        }

        // Strong pixels define the text seeds first; faint pixels are grouped
        // separately and attached to a single seed when adjacent, so a faint
        // bridge cannot connect two strong rows during flood fill.
        scanComponents(strongMask, weakPass = false, strongComponentCount = 0)
        val strongComponentCount = components.size
        scanComponents(mask, weakPass = true, strongComponentCount)

        val componentRects = arrayOfNulls<OrientedRect>(components.size)
        val componentMinorHeights = FloatArray(components.size)
        for (index in components.indices) {
            val component = components[index]
            val pixels = IntArray(component.count) {
                allPixels[component.start + it]
            }
            val rect = orientedRect(pixels, component.count, width)
            componentRects[index] = rect
            componentMinorHeights[index] = rect?.let {
                min(it.width, it.height).toFloat()
            } ?: min(
                component.maxX - component.minX + 1,
                component.maxY - component.minY + 1,
            ).toFloat()
        }

        val parents = IntArray(components.size) { it }
        fun find(value: Int): Int {
            var root = value
            while (parents[root] != root) root = parents[root]
            var current = value
            while (parents[current] != current) {
                val next = parents[current]
                parents[current] = root
                current = next
            }
            return root
        }

        fun union(first: Int, second: Int) {
            val rootFirst = find(first)
            val rootSecond = find(second)
            if (rootFirst != rootSecond) parents[rootSecond] = rootFirst
        }

        for ((weak, strong) in pendingUnions) {
            union(weak, strong)
        }

        for (firstIndex in components.indices) {
            val first = components[firstIndex]
            val firstRect = componentRects[firstIndex] ?: continue
            for (secondIndex in firstIndex + 1 until components.size) {
                val second = components[secondIndex]
                val secondRect = componentRects[secondIndex] ?: continue
                val gap = when {
                    first.maxX < second.minX -> second.minX - first.maxX - 1
                    second.maxX < first.minX -> first.minX - second.maxX - 1
                    else -> 0
                }
                val firstHeight = first.maxY - first.minY + 1
                val secondHeight = second.maxY - second.minY + 1
                val minHeight = min(firstHeight, secondHeight)
                val maxHeight = max(firstHeight, secondHeight)
                val minMinor = min(
                    componentMinorHeights[firstIndex],
                    componentMinorHeights[secondIndex],
                )
                // Tiny faint fragments can be only a couple of pixels tall;
                // keep a small floor while staying narrower than a column
                // gutter sized relative to the glyph's minor-axis height.
                val maxGap = max(4, (minMinor * 0.75f).roundToInt())
                if (gap > maxGap) continue
                val overlap = min(first.maxY, second.maxY) -
                    max(first.minY, second.minY) + 1
                if (overlap * 2 < minHeight) continue

                val firstMajor = max(firstRect.width, firstRect.height).toFloat()
                val secondMajor = max(secondRect.width, secondRect.height).toFloat()
                val firstElongated = firstMajor > componentMinorHeights[firstIndex] * 2.5f
                val secondElongated = secondMajor > componentMinorHeights[secondIndex] * 2.5f
                val similarHeight = maxHeight <= minHeight * 2f
                if (firstElongated && secondElongated && !similarHeight) {
                    val dot = abs(
                        firstRect.axisX * secondRect.axisX +
                            firstRect.axisY * secondRect.axisY,
                    )
                    if (dot < 0.7) continue
                }
                if (firstElongated || secondElongated) {
                    val referenceIsFirst = firstMajor >= secondMajor
                    val reference = if (referenceIsFirst) firstRect else secondRect
                    val referenceMinor = componentMinorHeights[
                        if (referenceIsFirst) firstIndex else secondIndex
                    ]
                    val normalX = -reference.axisY
                    val normalY = reference.axisX
                    val normalOffset = abs(
                        (secondRect.centerX - firstRect.centerX) * normalX +
                            (secondRect.centerY - firstRect.centerY) * normalY,
                    )
                    if (normalOffset > referenceMinor * 0.5) continue
                } else {
                    val firstCenterY = (first.minY + first.maxY) / 2f
                    val secondCenterY = (second.minY + second.maxY) / 2f
                    if (abs(firstCenterY - secondCenterY) > minMinor * 0.5f + 1f) {
                        continue
                    }
                }
                union(firstIndex, secondIndex)
            }
        }

        val groupCounts = IntArray(components.size)
        val groupStrongCounts = IntArray(components.size)
        val groupProbabilitySums = FloatArray(components.size)
        val groupMembers = Array(components.size) { mutableListOf<Int>() }
        for (index in components.indices) {
            val root = find(index)
            val component = components[index]
            groupCounts[root] += component.count
            groupStrongCounts[root] += component.strongCount
            groupProbabilitySums[root] += component.probabilitySum
            groupMembers[root] += index
        }
        val groupPixels = arrayOfNulls<IntArray>(components.size)
        for (root in groupCounts.indices) {
            if (groupCounts[root] > 0) {
                groupPixels[root] = IntArray(groupCounts[root])
            }
        }
        val groupOffsets = IntArray(components.size)
        for (index in components.indices) {
            val root = find(index)
            val component = components[index]
            val destination = groupPixels[root]!!
            System.arraycopy(
                allPixels,
                component.start,
                destination,
                groupOffsets[root],
                component.count,
            )
            groupOffsets[root] += component.count
        }

        val boxes = mutableListOf<Box>()
        val scaleX = originalWidth.toFloat() / width
        val scaleY = originalHeight.toFloat() / height

        fun boxFor(rect: OrientedRect, score: Float): Box? {
            if (min(rect.width, rect.height) < 3.0) return null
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
            if (right - left < 2 || bottom - top < 2) return null
            return Box(left, top, right, bottom, score, quad)
        }

        for (root in groupCounts.indices) {
            val members = groupMembers[root]
            if (members.isEmpty()) continue
            val count = groupCounts[root]
            val strongCount = groupStrongCounts[root]
            val score = if (strongCount > 0) {
                groupProbabilitySums[root] / strongCount
            } else {
                0f
            }

            var emitted = false
            if (count >= 6 && strongCount >= 6 && score >= boxThreshold) {
                val componentPixels = groupPixels[root]
                val rect = componentPixels?.let {
                    orientedRect(it, count, width)
                }
                if (rect != null) {
                    val maxComponentMinor = members.maxOf {
                        componentMinorHeights[it]
                    }
                    if (rect.height <= maxComponentMinor * 2f) {
                        val box = boxFor(rect, score)
                        if (box != null) {
                            boxes += box
                            emitted = true
                        }
                    }
                }
            }

            if (!emitted && members.size > 1) {
                for (memberIndex in members) {
                    val component = components[memberIndex]
                    if (component.count < 6 || component.strongCount < 6) continue
                    val componentScore =
                        component.probabilitySum / component.strongCount
                    if (componentScore < boxThreshold) continue
                    val pixels = IntArray(component.count) {
                        allPixels[component.start + it]
                    }
                    val rect = orientedRect(pixels, component.count, width) ?: continue
                    val box = boxFor(rect, componentScore) ?: continue
                    boxes += box
                }
            }
        }

        return sortInReadingOrder(boxes)
    }

    private data class RawComponent(
        val start: Int,
        val count: Int,
        val minX: Int,
        val minY: Int,
        val maxX: Int,
        val maxY: Int,
        val strongCount: Int,
        val probabilitySum: Float,
    )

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
     * Sorts top-to-bottom, then left-to-right inside a row. Row membership is
     * decided from vertical overlap first, so a lower row is never pulled
     * ahead of an upper row just because its left edge is farther left.
     */
    private fun sortInReadingOrder(boxes: MutableList<Box>): List<Box> {
        if (boxes.size < 2) return boxes
        // Use oriented line centres instead of the axis-aligned top edge:
        // slanted lines have tall bounding boxes whose tops belong to their
        // right-hand end, so sorting by `top` can reorder a whole paragraph.
        boxes.sortWith(compareBy({ quadCenterY(it) }, { it.left }))
        val rows = mutableListOf<MutableList<Box>>()
        for (box in boxes) {
            val row = rows.lastOrNull()
            if (row != null && sharesRow(row, box)) {
                row += box
            } else {
                rows += mutableListOf(box)
            }
        }
        val readingRows = rows.map { row ->
            val representative = row.maxByOrNull {
                max(it.quad.width, it.quad.height)
            } ?: row.first()
            val axisDx = representative.quad.topRight.x -
                representative.quad.topLeft.x
            val axisDy = representative.quad.topRight.y -
                representative.quad.topLeft.y
            val axisLength = hypot(axisDx.toDouble(), axisDy.toDouble()).toFloat()
            val axisX = if (axisLength > 0f) axisDx / axisLength else 1f
            val axisY = if (axisLength > 0f) axisDy / axisLength else 0f
            var sumX = 0f
            var sumY = 0f
            var axisMin = Float.MAX_VALUE
            var axisMax = -Float.MAX_VALUE
            for (box in row) {
                val center = quadCenter(box)
                sumX += center.x
                sumY += center.y
                val corners = listOf(
                    box.quad.topLeft,
                    box.quad.topRight,
                    box.quad.bottomRight,
                    box.quad.bottomLeft,
                )
                for (corner in corners) {
                    val projection = corner.x * axisX + corner.y * axisY
                    if (projection < axisMin) axisMin = projection
                    if (projection > axisMax) axisMax = projection
                }
            }
            ReadingRow(
                boxes = row,
                axisX = axisX,
                axisY = axisY,
                axisMin = axisMin,
                axisMax = axisMax,
                centerX = sumX / row.size,
                centerY = sumY / row.size,
            )
        }.sortedWith(::compareReadingRows)
        return readingRows.flatMap { readingRow ->
            readingRow.boxes.sortedWith(
                compareBy({ it.left }, { quadCenterY(it) }),
            )
        }
    }

    private data class ReadingRow(
        val boxes: MutableList<Box>,
        val axisX: Float,
        val axisY: Float,
        val axisMin: Float,
        val axisMax: Float,
        val centerX: Float,
        val centerY: Float,
    )

    private fun compareReadingRows(first: ReadingRow, second: ReadingRow): Int {
        val dot = abs(first.axisX * second.axisX + first.axisY * second.axisY)
        if (dot >= 0.9f) {
            val axisOverlap = min(first.axisMax, second.axisMax) -
                max(first.axisMin, second.axisMin)
            if (axisOverlap > 0f) {
                var normalX = -first.axisY
                var normalY = first.axisX
                if (normalY < -0.01f ||
                    (abs(normalY) <= 0.01f && normalX < 0f)
                ) {
                    normalX = -normalX
                    normalY = -normalY
                }
                val firstProjection = first.centerX * normalX +
                    first.centerY * normalY
                val secondProjection = second.centerX * normalX +
                    second.centerY * normalY
                if (abs(firstProjection - secondProjection) > 0.01f) {
                    return firstProjection.compareTo(secondProjection)
                }
            }
        }
        val byY = first.centerY.compareTo(second.centerY)
        if (byY != 0) return byY
        return first.centerX.compareTo(second.centerX)
    }

    private fun quadCenter(box: Box): Point = Point(
        x = (
            box.quad.topLeft.x +
                box.quad.topRight.x +
                box.quad.bottomRight.x +
                box.quad.bottomLeft.x
            ) / 4f,
        y = (
            box.quad.topLeft.y +
                box.quad.topRight.y +
                box.quad.bottomRight.y +
                box.quad.bottomLeft.y
            ) / 4f,
    )

    private fun quadCenterY(box: Box): Float = quadCenter(box).y

    private fun sharesRow(row: List<Box>, box: Box): Boolean {
        val reference = row.first()
        val rowHeight = reference.quad.height
        val boxHeight = box.quad.height
        val minHeight = min(rowHeight, boxHeight)
        if (minHeight <= 0f) return false

        val downX = reference.quad.bottomLeft.x - reference.quad.topLeft.x
        val downY = reference.quad.bottomLeft.y - reference.quad.topLeft.y
        val downLength = hypot(downX.toDouble(), downY.toDouble()).toFloat()
        if (downLength <= 0f) return false
        val normalX = downX / downLength
        val normalY = downY / downLength

        val referenceCenter = quadCenter(reference)
        val boxCenter = quadCenter(box)
        val referenceProjection = referenceCenter.x * normalX +
            referenceCenter.y * normalY
        val boxProjection = boxCenter.x * normalX + boxCenter.y * normalY

        val referenceTop = referenceProjection - rowHeight / 2f
        val referenceBottom = referenceProjection + rowHeight / 2f
        val boxTop = boxProjection - boxHeight / 2f
        val boxBottom = boxProjection + boxHeight / 2f
        val overlap = min(referenceBottom, boxBottom) - max(referenceTop, boxTop)
        if (overlap <= 0f) return false
        return overlap >= minHeight / 2f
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
