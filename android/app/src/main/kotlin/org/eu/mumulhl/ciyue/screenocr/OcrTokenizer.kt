package org.eu.mumulhl.ciyue.screenocr

import java.text.BreakIterator
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Turns recognized lines into tappable words.
 *
 * The recognizer reports one box per aligned character. For Latin text a word
 * is a run of characters between spaces; for scripts written without spaces
 * [BreakIterator] with the script's locale segments the line into words. Each
 * word borrows the union of the character boxes it covers. When no element can
 * be matched (the recognizer sometimes normalises the line text), the word
 * falls back to a proportional slice of the line box, which keeps the
 * highlight roughly on the text.
 */
object OcrTokenizer {
    fun tokenize(lines: List<OcrLine>, locale: Locale): List<OcrToken> =
        tokenize(lines, List(lines.size) { locale })

    fun tokenize(lines: List<OcrLine>, locales: List<Locale>): List<OcrToken> {
        require(locales.size == lines.size) {
            "Each OCR line needs a matching tokenizer locale"
        }
        val tokens = mutableListOf<OcrToken>()
        var order = 0

        lines.forEachIndexed { lineIndex, line ->
            val text = line.text
            if (text.isBlank()) return@forEachIndexed

            val spans = buildSpans(text, line.elements)
            val iterator = BreakIterator.getWordInstance(locales[lineIndex])
            iterator.setText(text)
            var previousTokenEnd = -1

            var start = iterator.first()
            var end = iterator.next()
            while (end != BreakIterator.DONE) {
                val range = wordRange(text, start, end, locales[lineIndex])
                if (range != null) {
                    val tokenStart = range.first
                    val tokenEnd = range.last + 1
                    val geometry = union(spans, tokenStart, tokenEnd)
                    val box = geometry?.box
                        ?: proportional(line.box, text.length, tokenStart, tokenEnd)
                    val hasWhitespaceBefore = previousTokenEnd >= 0 &&
                        text.substring(previousTokenEnd, tokenStart)
                            .any { it.isWhitespace() }
                    tokens += OcrToken(
                        text = text.substring(tokenStart, tokenEnd),
                        box = box,
                        lineIndex = lineIndex,
                        order = order++,
                        polygon = geometry?.polygon.orEmpty(),
                        hasWhitespaceBefore = hasWhitespaceBefore,
                    )
                    previousTokenEnd = tokenEnd
                }
                start = end
                end = iterator.next()
            }
        }

        return tokens
    }

    /**
     * Joins the selected words into the query sent to the dictionary.
     *
     * Latin words keep the spaces between them; CJK words do not, because the
     * segmentation already produced dictionary-sized units.
     */
    fun joinTokens(tokens: List<OcrToken>): String {
        if (tokens.isEmpty()) return ""
        val builder = StringBuilder()
        var previous: OcrToken? = null
        for (token in tokens.sortedBy { it.order }) {
            if (previous != null && needsSpace(previous, token)) {
                builder.append(' ')
            }
            builder.append(token.text)
            previous = token
        }
        return builder.toString()
    }

    private fun needsSpace(left: OcrToken, right: OcrToken): Boolean {
        if (left.text.isEmpty() || right.text.isEmpty()) return false
        val last = left.text.codePointBefore(left.text.length)
        val first = right.text.codePointAt(0)
        if (!isCjk(last) && !isCjk(first)) return true
        // Mixed-script selections can have a real space between a CJK and a
        // non-CJK word ("猫 cat"); preserve it from the recognized line.
        return left.lineIndex == right.lineIndex && right.hasWhitespaceBefore
    }

    private fun isCjk(codePoint: Int): Boolean =
        codePoint in 0x1100..0x11FF || // Hangul Jamo
            codePoint in 0x3040..0x30FF || // Hiragana and Katakana
            codePoint in 0x31F0..0x31FF || // Katakana Phonetic Extensions
            codePoint in 0x3400..0x4DBF || // CJK Extension A
            codePoint in 0x4E00..0x9FFF || // CJK Unified Ideographs
            codePoint in 0xA960..0xA97F || // Hangul Jamo Extension A
            codePoint in 0xAC00..0xD7AF || // Hangul Syllables
            codePoint in 0xD7B0..0xD7FF || // Hangul Jamo Extension B
            codePoint in 0xF900..0xFAFF || // CJK Compatibility Ideographs
            codePoint in 0xFF66..0xFF9F || // Halfwidth Katakana
            codePoint in 0x20000..0x2CEAF || // CJK Extensions B-F
            codePoint in 0x2F800..0x2FA1F // CJK Compatibility Supplement

    /**
     * Returns the UTF-16 range of the first through last word grapheme in
     * [start, end), or null when the interval has no letter/digit. Working on
     * grapheme clusters keeps combining marks (such as Devanagari vowel
     * signs) attached to their base letter and handles surrogate pairs.
     */
    private fun wordRange(
        text: String,
        start: Int,
        end: Int,
        locale: Locale,
    ): IntRange? {
        if (start >= end) return null
        val slice = text.substring(start, end)
        val characters = BreakIterator.getCharacterInstance(locale)
        characters.setText(slice)
        var tokenStart = -1
        var tokenEnd = -1
        var clusterStart = characters.first()
        var clusterEnd = characters.next()
        while (clusterEnd != BreakIterator.DONE) {
            var hasWordChar = false
            var index = clusterStart
            while (index < clusterEnd) {
                val codePoint = slice.codePointAt(index)
                if (Character.isLetterOrDigit(codePoint)) {
                    hasWordChar = true
                    break
                }
                index += Character.charCount(codePoint)
            }
            if (hasWordChar) {
                if (tokenStart < 0) tokenStart = clusterStart
                tokenEnd = clusterEnd
            }
            clusterStart = clusterEnd
            clusterEnd = characters.next()
        }
        if (tokenStart < 0) return null
        return (start + tokenStart)..(start + tokenEnd - 1)
    }

    private data class Span(
        val start: Int,
        val end: Int,
        val box: TextBox,
        val polygon: List<OcrPoint>,
    )

    private data class Geometry(
        val box: TextBox,
        val polygon: List<OcrPoint>,
    )

    private fun buildSpans(text: String, elements: List<OcrElement>): List<Span> {
        val spans = mutableListOf<Span>()
        var cursor = 0
        for (element in elements) {
            val value = element.text
            if (value.isEmpty()) continue
            var index = text.indexOf(value, cursor)
            if (index < 0) index = text.indexOf(value)
            if (index < 0) continue
            spans += Span(index, index + value.length, element.box, element.polygon)
            cursor = index + value.length
        }
        return spans
    }

    private fun union(spans: List<Span>, start: Int, end: Int): Geometry? {
        var result: TextBox? = null
        val corners = mutableListOf<OcrPoint>()
        var missingPolygon = false
        var matched = false
        for (span in spans) {
            if (span.start >= end || span.end <= start) continue
            matched = true
            result = result?.union(span.box) ?: span.box
            if (span.polygon.size >= 3) {
                corners += span.polygon
            } else {
                missingPolygon = true
            }
        }
        val box = result ?: return null
        val polygon = if (!missingPolygon && corners.isNotEmpty()) {
            convexHull(corners)
        } else {
            emptyList()
        }
        return Geometry(box, polygon)
    }

    private fun convexHull(points: List<OcrPoint>): List<OcrPoint> {
        if (points.size < 3) return emptyList()
        val sorted = points.sortedWith(compareBy({ it.x }, { it.y }))
        val unique = mutableListOf<OcrPoint>()
        for (point in sorted) {
            val last = unique.lastOrNull()
            if (last == null || last.x != point.x || last.y != point.y) {
                unique.add(point)
            }
        }
        if (unique.size < 3) return emptyList()

        fun cross(origin: OcrPoint, a: OcrPoint, b: OcrPoint): Double =
            (a.x - origin.x).toDouble() * (b.y - origin.y) -
                (a.y - origin.y).toDouble() * (b.x - origin.x)

        val hull = mutableListOf<OcrPoint>()
        for (point in unique) {
            while (
                hull.size >= 2 &&
                cross(hull[hull.size - 2], hull[hull.size - 1], point) <= 1e-3
            ) {
                hull.removeAt(hull.size - 1)
            }
            hull.add(point)
        }
        val lowerSize = hull.size + 1
        for (index in unique.size - 2 downTo 0) {
            val point = unique[index]
            while (
                hull.size >= lowerSize &&
                cross(hull[hull.size - 2], hull[hull.size - 1], point) <= 1e-3
            ) {
                hull.removeAt(hull.size - 1)
            }
            hull.add(point)
        }
        if (hull.isNotEmpty()) hull.removeAt(hull.size - 1)
        return if (hull.size >= 3) hull else emptyList()
    }

    private fun proportional(
        line: TextBox,
        lineLength: Int,
        start: Int,
        end: Int,
    ): TextBox {
        if (lineLength <= 0) return line
        val width = line.width.toFloat()
        return TextBox(
            left = line.left + (width * start / lineLength).roundToInt(),
            top = line.top,
            right = line.left + (width * end / lineLength).roundToInt(),
            bottom = line.bottom,
        )
    }
}
