package org.eu.mumulhl.ciyue.screenocr

import java.util.Locale

/**
 * Chooses a word-splitting locale for a recognized line.
 *
 * Several recognition models can be active together (for example a CJK model
 * and a Cyrillic model), and a single model can cover several scripts. The
 * winning line text therefore decides how it should be segmented instead of
 * the device language. Kept free of Android types for JVM tests.
 */
internal object OcrTextScript {
    fun detect(text: String): String {
        var hasJapanese = false
        var hasKorean = false
        var hasDevanagari = false
        var hasCyrillic = false
        var hasHan = false
        var index = 0
        while (index < text.length) {
            val codePoint = text.codePointAt(index)
            when (Character.UnicodeScript.of(codePoint)) {
                Character.UnicodeScript.HIRAGANA,
                Character.UnicodeScript.KATAKANA -> hasJapanese = true
                Character.UnicodeScript.HANGUL -> hasKorean = true
                Character.UnicodeScript.DEVANAGARI -> hasDevanagari = true
                Character.UnicodeScript.CYRILLIC -> hasCyrillic = true
                Character.UnicodeScript.HAN -> hasHan = true
                else -> Unit
            }
            index += Character.charCount(codePoint)
        }
        return when {
            hasJapanese -> "japanese"
            hasKorean -> "korean"
            hasDevanagari -> "devanagari"
            hasCyrillic -> "cyrillic"
            hasHan -> "chinese"
            else -> "latin"
        }
    }

    fun localeFor(
        supportedScripts: Set<String>,
        text: String,
        preferredScript: String? = null,
    ): Locale {
        val detected = detect(text)
        val candidates = when (detected) {
            "chinese" -> if (preferredScript == "japanese") {
                listOf("japanese", "chinese")
            } else {
                listOf("chinese", "japanese")
            }
            "latin" -> listOf(
                "latin",
                "cyrillic",
                "chinese",
                "japanese",
                "korean",
                "devanagari",
            )
            else -> listOf(detected)
        }
        val chosen = candidates.firstOrNull { it in supportedScripts }
            ?: preferredScript?.takeIf { it in supportedScripts }
            ?: supportedScripts.firstOrNull()
            ?: detected
        return localeForScript(chosen)
    }

    fun localeForScript(script: String): Locale = when (script) {
        "cyrillic" -> Locale.forLanguageTag("ru-RU")
        "chinese" -> Locale.CHINESE
        "japanese" -> Locale.JAPANESE
        "korean" -> Locale.KOREAN
        "devanagari" -> Locale.forLanguageTag("hi-IN")
        else -> Locale.ROOT
    }
}
