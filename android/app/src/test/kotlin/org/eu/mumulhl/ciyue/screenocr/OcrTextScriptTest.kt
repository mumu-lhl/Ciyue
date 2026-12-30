package org.eu.mumulhl.ciyue.screenocr

import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OcrTextScriptTest {
    @Test
    fun `K8 keeps Persian hamza on the final heh without changing Ketab order`() {
        val alphabet = checkNotNull(javaClass.getResourceAsStream("/k8-alphabet.txt"))
            .bufferedReader().use { it.readLines() } + " "
        val grouped = OcrTextScript.isK8Alphabet(alphabet)
        assertTrue(grouped)
        assertFalse(OcrTextScript.isK8Alphabet(alphabet.drop(1) + " "))
        val labels = "Ciyue هٔمجرت".map { it.toString() }
        val order = OcrTextScript.readingOrder(labels, setOf("persian"), groupedMarks = grouped)
        assertEquals("ترجمهٔ Ciyue", order.joinToString("") { labels[it] })
        assertEquals(labels.indices.toList(), order.sorted())
        val ketab = "Ciyue ٔهمجرت".map { it.toString() }
        val plain = OcrTextScript.readingOrder(ketab, setOf("persian"))
        assertEquals("ترجمهٔ Ciyue", plain.joinToString("") { ketab[it] })
    }

    @Test
    fun `persian order is independent of cyrillic tokenization`() {
        val visual = "Я باتک".map { it.toString() }
        val order = OcrTextScript.readingOrder(visual, setOf("persian", "cyrillic"))
        assertEquals("کتاب Я", order.joinToString("") { visual[it] })
    }

    @Test
    fun `persian labels retain their visual coordinates and embedded runs`() {
        val visual = "2026 باتک Ciyue".map { it.toString() }
        val order = OcrTextScript.readingOrder(visual, setOf("persian"))
        assertEquals("Ciyue کتاب 2026", order.joinToString("") { visual[it] })
        assertEquals(8, order[6])
        assertEquals(visual.indices.toList(), OcrTextScript.readingOrder(visual, setOf("latin")))
        assertEquals("persian", OcrTextScript.detect("پژوهش"))
    }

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
    fun `automatic splitting follows the recognized text`() {
        val cjkModel = setOf("latin", "chinese", "japanese")

        assertEquals(Locale.ROOT, OcrTextScript.localeFor(cjkModel, "Hello"))
        assertEquals(Locale.CHINESE, OcrTextScript.localeFor(cjkModel, "你好"))
        assertEquals(Locale.CHINESE, OcrTextScript.localeFor(cjkModel, "漢字"))
        assertEquals(
            Locale.JAPANESE,
            OcrTextScript.localeFor(cjkModel, "こんにちは"),
        )
        assertEquals(
            Locale.JAPANESE,
            OcrTextScript.localeFor(cjkModel, "漢字とか"),
        )
    }

    @Test
    fun `explicit preference overrides automatic detection`() {
        val cjkModel = setOf("latin", "chinese", "japanese")

        assertEquals(
            Locale.JAPANESE,
            OcrTextScript.localeFor(
                cjkModel,
                "漢字",
                preferredScript = "japanese",
            ),
        )
        assertEquals(
            Locale.CHINESE,
            OcrTextScript.localeFor(
                cjkModel,
                "こんにちは",
                preferredScript = "chinese",
            ),
        )
        assertEquals(
            Locale.forLanguageTag("ru-RU"),
            OcrTextScript.localeFor(
                cjkModel,
                "Hello",
                preferredScript = "cyrillic",
            ),
        )
        assertEquals(
            Locale.CHINESE,
            OcrTextScript.localeFor(
                cjkModel,
                "漢字",
                preferredScript = "auto",
            ),
        )
    }

    @Test
    fun `Han-only text follows a Japanese-only model`() {
        assertEquals(
            Locale.JAPANESE,
            OcrTextScript.localeFor(setOf("japanese"), "漢字"),
        )
    }

    @Test
    fun `punctuation-only candidates have no word characters`() {
        assertFalse(OcrTextScript.hasWordCharacter(""))
        assertFalse(OcrTextScript.hasWordCharacter("  -"))
        assertFalse(OcrTextScript.hasWordCharacter("..."))
        assertTrue(OcrTextScript.hasWordCharacter("Web и API-сервис"))
        assertTrue(OcrTextScript.hasWordCharacter("42"))
        assertTrue(OcrTextScript.hasWordCharacter("你好"))
    }

    @Test
    fun `maps every script to its word-splitting locale`() {
        assertEquals(Locale.ROOT, OcrTextScript.localeForScript("latin"))
        assertEquals(
            Locale.forLanguageTag("ru-RU"),
            OcrTextScript.localeForScript("cyrillic"),
        )
        assertEquals(Locale.CHINESE, OcrTextScript.localeForScript("chinese"))
        assertEquals(Locale.JAPANESE, OcrTextScript.localeForScript("japanese"))
        assertEquals(Locale.KOREAN, OcrTextScript.localeForScript("korean"))
        assertEquals(
            Locale.forLanguageTag("hi-IN"),
            OcrTextScript.localeForScript("devanagari"),
        )
    }
}
