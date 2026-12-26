package org.eu.mumulhl.ciyue

import org.junit.Assert.*
import org.junit.Test

class ConversationSegmenterTest {
    private val quiet = ShortArray(320)
    private val voice = ShortArray(320) { if (it % 2 == 0) 4000 else -4000 }
    private val segmenter = ConversationSegmenter()

    @Test fun ignoresSilenceAndClicks() {
        repeat(1500) { assertNull(segmenter.push(quiet)) }
        repeat(3) { assertNull(segmenter.push(voice)) }
        repeat(40) { assertNull(segmenter.push(quiet)) }
    }

    @Test fun splitsAtPauseAndKeepsPreRoll() {
        repeat(20) { assertNull(segmenter.push(quiet)) }
        repeat(12) { assertNull(segmenter.push(voice)) }
        repeat(11) { assertNull(segmenter.push(quiet)) }
        val result = segmenter.push(quiet)!!
        assertEquals(34 * 320, result.size)
        assertArrayEquals(voice, result.copyOfRange(3200, 3520))
        repeat(31) { assertNull(segmenter.push(quiet)) }
    }

    @Test fun prefersShortGapsAfterLongSpeech() {
        repeat(80) { assertNull(segmenter.push(voice)) }
        repeat(3) { assertNull(segmenter.push(quiet)) }
        assertEquals(84 * 320, segmenter.push(quiet)!!.size)
    }

    @Test fun continuousSpeechDoesNotDropBoundaryFrames() {
        repeat(2) {
            repeat(149) { assertNull(segmenter.push(voice)) }
            val result = segmenter.push(voice)!!
            assertEquals(48000, result.size)
            assertArrayEquals(voice, result.takeLast(320).toShortArray())
        }
    }
}
