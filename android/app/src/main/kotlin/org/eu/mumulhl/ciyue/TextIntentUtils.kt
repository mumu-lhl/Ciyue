package org.eu.mumulhl.ciyue

import android.content.Intent

object TextIntentUtils {
    @Suppress("DEPRECATION")
    fun extractText(intent: Intent?): String {
        val extras = intent?.extras ?: return ""
        return firstText(
            extras.get(ColorDict.EXTRA_QUERY),
            extras.get(Intent.EXTRA_PROCESS_TEXT),
            extras.get(Intent.EXTRA_TEXT),
        )
    }

    internal fun firstText(vararg candidates: Any?): String {
        for (value in candidates) {
            val text = when (value) {
                is CharSequence -> value.toString().trim()
                is Array<*> -> joinText(value.asIterable())
                is Iterable<*> -> joinText(value)
                else -> continue
            }
            if (text.isNotEmpty()) return text
        }
        return ""
    }

    private fun joinText(values: Iterable<*>): String =
        values.filterIsInstance<CharSequence>()
            .map { it.toString().trim() }
            .filter { it.isNotEmpty() }
            .joinToString(" ")
}
