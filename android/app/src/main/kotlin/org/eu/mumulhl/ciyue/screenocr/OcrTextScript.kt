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
    // Identify the exact K8 vocabulary once at model load. Other Persian
    // readers can emit combining marks in a different order.
    fun isK8Alphabet(labels: List<String>): Boolean {
        if (labels.size != 750 || labels.last() != " ") return false
        val bytes = labels.dropLast(1).joinToString("\n").toByteArray()
        val hash = java.security.MessageDigest.getInstance("SHA-256").digest(bytes)
        return java.math.BigInteger(1, hash).toString(16) ==
            "1db33cbe81a24bf3b31ec13cf13e8eaac8a7f93a5b0ea738802e79256d740eb0"
    }

    // Arabic PP-OCR emits visual order. Reorder indices, not the CTC
    // timesteps, so each tappable character keeps its original image box.
    fun readingOrder(
        labels: List<String>,
        scripts: Set<String>,
        groupedMarks: Boolean = false,
    ): List<Int> {
        val indices = labels.indices.toList()
        if ("persian" !in scripts || labels.isEmpty()) return indices
        val visual = labels.joinToString("")
        if (visual.codePoints().noneMatch { Character.UnicodeScript.of(it) == Character.UnicodeScript.ARABIC }) {
            return indices
        }
        val bidi = java.text.Bidi(visual, java.text.Bidi.DIRECTION_RIGHT_TO_LEFT)
        val order = indices.toTypedArray()
        var offset = 0
        val levels = ByteArray(labels.size) { index ->
            val level = bidi.getLevelAt(offset).toByte()
            offset += labels[index].length
            level
        }
        if (groupedMarks) {
            // K8 keeps the base and its diacritics together in visual order.
            // Reverse their indices before BiDi reverses the surrounding run.
            var base = 0
            while (base < labels.size) {
                var end = base + 1
                if (levels[base].toInt() % 2 != 0) {
                    while (end < labels.size && levels[end] == levels[base] &&
                        labels[end].isNotEmpty() && Character.getType(labels[end].codePointAt(0)) ==
                        Character.NON_SPACING_MARK.toInt()) end++
                    if (end > base + 1) order.reverse(base, end)
                }
                base = end
            }
        }
        java.text.Bidi.reorderVisually(levels, 0, order, 0, order.size)
        return order.toList()
    }

    fun detect(text: String): String {
        var hasJapanese = false
        var hasKorean = false
        var hasDevanagari = false
        var hasCyrillic = false
        var hasPersian = false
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
                Character.UnicodeScript.ARABIC -> hasPersian = true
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
            hasPersian -> "persian"
            hasHan -> "chinese"
            else -> "latin"
        }
    }

    /**
     * Automatic word splitting follows the recognized text: Han-only text
     * defaults to Chinese, while the presence of kana marks it as Japanese.
     * An explicit [preferredScript] chosen in settings overrides automatic
     * detection for every line.
     */
    fun localeFor(
        supportedScripts: Set<String>,
        text: String,
        preferredScript: String? = null,
    ): Locale {
        val preferred = preferredScript
            ?.takeIf { it.isNotEmpty() && it != "auto" }
        if (preferred != null) return localeForScript(preferred)

        val detected = detect(text)
        // A model that only claims Japanese should not be split with Chinese
        // rules just because the line happens to contain only Han glyphs.
        val script = if (
            detected == "chinese" &&
            "chinese" !in supportedScripts &&
            "japanese" in supportedScripts
        ) {
            "japanese"
        } else {
            detected
        }
        return localeForScript(script)
    }

    /**
     * Returns whether [text] contains at least one letter or digit.
     *
     * A recognizer that does not know the line's script can still assign high
     * confidence to a short run of spaces and punctuation. Such a result has no
     * tappable words and must not win over a real transcription from another
     * active model.
     */
    fun hasWordCharacter(text: String): Boolean {
        var index = 0
        while (index < text.length) {
            val codePoint = text.codePointAt(index)
            if (Character.isLetterOrDigit(codePoint)) return true
            index += Character.charCount(codePoint)
        }
        return false
    }

    fun localeForScript(script: String): Locale = when (script) {
        "persian" -> Locale.forLanguageTag("fa-IR")
        "cyrillic" -> Locale.forLanguageTag("ru-RU")
        "chinese" -> Locale.CHINESE
        "japanese" -> Locale.JAPANESE
        "korean" -> Locale.KOREAN
        "devanagari" -> Locale.forLanguageTag("hi-IN")
        else -> Locale.ROOT
    }
}
