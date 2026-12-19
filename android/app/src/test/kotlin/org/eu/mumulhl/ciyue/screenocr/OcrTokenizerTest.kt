package org.eu.mumulhl.ciyue.screenocr

import java.util.Locale
import kotlin.math.cos
import kotlin.math.sin
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * The tokenizer is deliberately free of Android types, so it can be tested on
 * the JVM without an emulator.
 */
class OcrTokenizerTest {
    private fun element(text: String, left: Int, right: Int): OcrElement =
        OcrElement(text, TextBox(left, 0, right, 20))

    private fun line(
        text: String,
        elements: List<OcrElement>,
        left: Int = 0,
        right: Int = 200,
    ): OcrLine = OcrLine(text, TextBox(left, 0, right, 20), elements)

    @Test
    fun `latin words keep their own boxes`() {
        val line = line(
            "Hello brave world",
            listOf(
                element("Hello", 0, 40),
                element("brave", 50, 90),
                element("world", 100, 140),
            ),
        )

        val tokens = OcrTokenizer.tokenize(listOf(line), Locale.ROOT)

        assertEquals(listOf("Hello", "brave", "world"), tokens.map { it.text })
        assertEquals(TextBox(0, 0, 40, 20), tokens[0].box)
        assertEquals(TextBox(50, 0, 90, 20), tokens[1].box)
        assertEquals(TextBox(100, 0, 140, 20), tokens[2].box)
    }

    @Test
    fun `punctuation is not part of a word`() {
        val line = line(
            "Hello, world!",
            listOf(
                element("Hello,", 0, 50),
                element("world!", 60, 110),
            ),
        )

        val tokens = OcrTokenizer.tokenize(listOf(line), Locale.ROOT)

        assertEquals(listOf("Hello", "world"), tokens.map { it.text })
    }

    @Test
    fun `cjk words borrow the union of their characters`() {
        val line = line(
            "你好世界",
            listOf(
                element("你", 0, 20),
                element("好", 20, 40),
                element("世", 40, 60),
                element("界", 60, 80),
            ),
            right = 80,
        )

        val tokens = OcrTokenizer.tokenize(listOf(line), Locale.CHINESE)

        assertEquals("你好世界", tokens.joinToString("") { it.text })
        assertTrue(tokens.isNotEmpty())
        // Every character is covered by the union of its word's boxes.
        assertEquals(0, tokens.first().box.left)
        assertEquals(80, tokens.last().box.right)
    }

    @Test
    fun `lines can use different locales in one result`() {
        val lines = listOf(
            line("你好", listOf(element("你", 0, 20), element("好", 20, 40)), right = 40),
            line("hello world", listOf(element("hello", 0, 40), element("world", 50, 90))),
        )

        val tokens = OcrTokenizer.tokenize(
            lines,
            listOf(Locale.CHINESE, Locale.ROOT),
        )

        assertEquals(listOf("你好", "hello", "world"), tokens.map { it.text })
    }

    @Test
    fun `slanted word polygon follows its character cells`() {
        val angle = Math.toRadians(25.0)
        val axisX = cos(angle).toFloat()
        val axisY = sin(angle).toFloat()
        val downX = -axisY
        val downY = axisX
        fun point(u: Float, v: Float): OcrPoint = OcrPoint(
            x = 100f + (u * 2f - 1f) * 60f * axisX + (v * 2f - 1f) * 10f * downX,
            y = 100f + (u * 2f - 1f) * 60f * axisY + (v * 2f - 1f) * 10f * downY,
        )
        fun cell(u0: Float, u1: Float): List<OcrPoint> = listOf(
            point(u0, 0f),
            point(u1, 0f),
            point(u1, 1f),
            point(u0, 1f),
        )
        fun bounds(points: List<OcrPoint>): TextBox = TextBox(
            left = points.minOf { it.x }.toInt(),
            top = points.minOf { it.y }.toInt(),
            right = kotlin.math.ceil(points.maxOf { it.x }).toInt(),
            bottom = kotlin.math.ceil(points.maxOf { it.y }).toInt(),
        )
        val first = cell(0f, 0.1f)
        val second = cell(0.1f, 0.2f)
        val line = OcrLine(
            text = "Hi",
            box = bounds(first + second),
            elements = listOf(
                OcrElement("H", bounds(first), first),
                OcrElement("i", bounds(second), second),
            ),
        )

        val tokens = OcrTokenizer.tokenize(listOf(line), Locale.ROOT)

        assertEquals(listOf("Hi"), tokens.map { it.text })
        val polygon = tokens.single().polygon
        assertEquals(4, polygon.size)
        val expected = cell(0f, 0.2f)
        for (corner in expected) {
            assertTrue(
                polygon.any { candidate ->
                    kotlin.math.hypot(
                        (candidate.x - corner.x).toDouble(),
                        (candidate.y - corner.y).toDouble(),
                    ) < 0.01
                },
            )
        }
        val topLeft = polygon.minBy {
            kotlin.math.hypot(
                (it.x - expected[0].x).toDouble(),
                (it.y - expected[0].y).toDouble(),
            )
        }
        val topRight = polygon.minBy {
            kotlin.math.hypot(
                (it.x - expected[1].x).toDouble(),
                (it.y - expected[1].y).toDouble(),
            )
        }
        assertTrue(topRight.y > topLeft.y)
    }

    @Test
    fun `missing element boxes fall back to the line box`() {
        val line = line("alpha beta", emptyList(), left = 10, right = 110)

        val tokens = OcrTokenizer.tokenize(listOf(line), Locale.ROOT)

        assertEquals(listOf("alpha", "beta"), tokens.map { it.text })
        assertTrue(tokens.all { it.box.left >= 10 && it.box.right <= 110 })
    }

    @Test
    fun `joining latin words adds spaces`() {
        val tokens = listOf(
            OcrToken("one", TextBox(0, 0, 10, 10), 0, 0),
            OcrToken("two", TextBox(12, 0, 22, 10), 0, 1),
        )

        assertEquals("one two", OcrTokenizer.joinTokens(tokens))
    }

    @Test
    fun `joining cjk words does not add spaces`() {
        val tokens = listOf(
            OcrToken("你", TextBox(0, 0, 10, 10), 0, 0),
            OcrToken("好", TextBox(10, 0, 20, 10), 0, 1),
        )

        assertEquals("你好", OcrTokenizer.joinTokens(tokens))
    }

    @Test
    fun `combining marks stay attached to their letter`() {
        val line = line(
            "कि",
            listOf(element("कि", 0, 20)),
            right = 20,
        )

        val tokens = OcrTokenizer.tokenize(
            listOf(line),
            java.util.Locale.forLanguageTag("hi-IN"),
        )

        assertEquals(listOf("कि"), tokens.map { it.text })
    }

    @Test
    fun `supplementary unicode letters are tokenized by code point`() {
        val text = "\uD840\uDC00"
        val line = line(
            text,
            listOf(element(text, 0, 20)),
            right = 20,
        )

        val tokens = OcrTokenizer.tokenize(listOf(line), Locale.CHINESE)

        assertEquals(listOf(text), tokens.map { it.text })
    }

    @Test
    fun `joining mixed script words preserves a recognized space`() {
        val line = line(
            "猫 cat",
            listOf(element("猫", 0, 20), element("cat", 30, 70)),
            right = 70,
        )

        val tokens = OcrTokenizer.tokenize(listOf(line), Locale.CHINESE)

        assertEquals(listOf("猫", "cat"), tokens.map { it.text })
        assertEquals("猫 cat", OcrTokenizer.joinTokens(tokens))
    }
}
