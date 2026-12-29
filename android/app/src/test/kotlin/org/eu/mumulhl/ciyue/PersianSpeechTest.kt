package org.eu.mumulhl.ciyue

import org.junit.Assert.assertEquals
import org.junit.Test

class PersianSpeechTest {
    @Test
    fun preferStableThenPreviewThenStockBeforeEspeak() {
        val stock = "org.woheller69.ttsengine"
        val preview = "$stock.ciyue"
        val stable = "$preview.stable"
        val espeak = "com.reecedunn.espeak"
        assertEquals(
            listOf(stable, preview, stock, espeak, null),
            PersianSpeech.order(listOf(espeak, stock, preview, stable, stock)),
        )
        assertEquals(listOf(espeak, null), PersianSpeech.order(listOf(espeak)))
        assertEquals(listOf(null), PersianSpeech.order(listOf("other")))
    }
}
