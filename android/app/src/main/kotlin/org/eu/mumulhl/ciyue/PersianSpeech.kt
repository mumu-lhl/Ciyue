package org.eu.mumulhl.ciyue

internal object PersianSpeech {
    const val ESPEAK = "com.reecedunn.espeak"
    private const val STOCK = "org.woheller69.ttsengine"
    val sherpa = listOf("$STOCK.ciyue.stable", "$STOCK.ciyue", STOCK)

    // Companions expose the installed Persian model as a locale, not a model ID.
    // Keep Android's default as a last resort on devices with neither engine.
    fun order(installed: Collection<String>): List<String?> =
        (sherpa + ESPEAK).filter { it in installed } + listOf(null)
}
