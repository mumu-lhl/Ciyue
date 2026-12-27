package org.eu.mumulhl.ciyue

import org.junit.Assert.assertArrayEquals
import org.junit.Test

class ConversationCaptureTest {
    @Test
    fun gainOnlyUsesCapturedRangeAndKeepsQuietAndLoudPartsProportional() {
        val source = shortArrayOf(32767, -8192, 2048, 0, 32767)
        assertArrayEquals(shortArrayOf(-16384, 4096, 0), prepareSpeech(source, 1, 4))
        assertArrayEquals(shortArrayOf(-400, 200), prepareSpeech(shortArrayOf(-100, 50), 0, 2))
    }

    @Test
    fun silenceAndFullScaleStayUnchanged() {
        for (samples in listOf(ShortArray(320), shortArrayOf(Short.MIN_VALUE, 42, Short.MAX_VALUE))) {
            assertArrayEquals(samples, prepareSpeech(samples, 0, samples.size))
        }
    }
}
