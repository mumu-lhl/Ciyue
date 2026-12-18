package org.eu.mumulhl.ciyue.screenocr

import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Test

class OcrTextScriptTest {
    @Test
    fun `detects writing systems from recognized text`() {
        assertEquals("latin", OcrTextScript.detect("Hello world"))
        assertEquals("cyrillic", OcrTextScript.detect("Привет мир"))
        assertEquals("japanese", OcrTextScript.detect("こんにちは世界"))
        assertEquals("korean", OcrTextScript.detect("안녕하세요"))
        assertEquals("devanagari", OcrTextScript.detect("नमस्ते"))
        assertEquals("chinese", OcrTextScript.detect("你好世界"))
    }

    @Test
    fun `picks the matching locale among a model's scripts`() {
        val cjkModel = setOf("latin", "chinese", "japanese")

        assertEquals(Locale.ROOT, OcrTextScript.localeFor(cjkModel, "Hello"))
        assertEquals(Locale.CHINESE, OcrTextScript.localeFor(cjkModel, "你好"))
        assertEquals(
            Locale.JAPANESE,
            OcrTextScript.localeFor(cjkModel, "こんにちは"),
        )
        assertEquals(
            Locale.JAPANESE,
            OcrTextScript.localeFor(
                cjkModel,
                "漢字",
                preferredScript = "japanese",
            ),
        )
    }

    @Test
    fun `falls back to the model's script when text has no matching script`() {
        assertEquals(
            Locale.forLanguageTag("ru-RU"),
            OcrTextScript.localeFor(
                setOf("cyrillic"),
                "Hello",
            ),
        )
        assertEquals(
            Locale.forLanguageTag("hi-IN"),
            OcrTextScript.localeForScript("devanagari"),
        )
    }
}
