package org.eu.mumulhl.ciyue.screenocr

import java.util.Locale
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
}
