package org.eu.mumulhl.ciyue

import org.junit.Assert.*
import org.junit.Test

class ConversationSegmenterTest {
    private val quiet = ShortArray(320)
    private val voice = ShortArray(320) { if (it % 2 == 0) 4000 else -4000 }
    private val segmenter = ConversationSegmenter()

    @Test fun finishEmitsUnpausedSpeechOnceWithoutPadding() {
        repeat(30) { assertNull(segmenter.push(voice)) }
        val preview = segmenter.preview()!!
        assertArrayEquals(preview, segmenter.finish())
        assertNull(segmenter.finish())
    }

    @Test fun finishDoesNotRepeatCompletedChunksOrEmitClicks() {
        repeat(150) { segmenter.push(voice) }
        assertNull(segmenter.finish())
        repeat(4) { segmenter.push(voice) }
        assertNull(segmenter.finish())
        repeat(5) { segmenter.push(voice) }
        assertEquals(1600, segmenter.finish()!!.size)
    }

    @Test fun blankEndpointClearsDraftWithoutUsingAFinalSlot() {
        val stream = StreamHypotheses()
        assertEquals("A", stream.accept(300, false, true) { "A" }?.text)
        val clear = stream.accept(320, true, false) { "  " }
        assertEquals(StreamCaption("", true, 0, 320), clear)
        assertEquals(StreamCaption("A", true, 320, 620), stream.accept(620, false, true) { "A" })
        assertEquals(StreamCaption("A", false, 320, 640), stream.accept(640, true, false) { "A" })
    }

    @Test fun busyPreviewDoesNotConsumeTheNextHypothesisOrDelayFinals() {
        val stream = StreamHypotheses()
        assertEquals("A", stream.accept(300, false, true) { "A" }?.text)
        assertNull(stream.accept(600, false, false) { error("busy preview was polled") })
        assertEquals("B", stream.accept(620, false, true) { "B" }?.text)
        assertNull(stream.accept(920, false, true) { "B" })
        assertEquals(StreamCaption("B", false, 0, 940), stream.accept(940, true, false) { "B" })
        assertEquals("B", stream.accept(1240, false, true) { "B" }?.text)
        assertEquals(StreamCaption("tail", false, 940, 1300), stream.finish(1300) { "tail" })
    }

    @Test fun slowTranslationsBoundFinalsAndSignalEachOverloadOnce() {
        var skipped = 0
        val backlog = CaptionBacklog { skipped++ }
        repeat(3) { assertTrue(backlog.reserve()) }
        repeat(100) { assertFalse(backlog.reserve()) }
        assertEquals(1, skipped)
        backlog.complete()
        assertTrue(backlog.reserve())
        assertFalse(backlog.reserve())
        assertEquals(2, skipped)
        repeat(3) { backlog.complete() }
        assertTrue(backlog.isEmpty())
        repeat(100) {
            assertTrue(backlog.reserve())
            backlog.complete()
        }
        assertEquals(2, skipped)
    }

    @Test fun silenceWarningClearsWhenAudioResumes() {
        val silence = ConversationSilence()
        repeat(299) { assertFalse(silence.push(quiet)) }
        assertTrue(silence.push(quiet))
        assertFalse(silence.push(voice))
    }

    @Test fun previewsDoNotConsumeFinalSamples() {
        repeat(150) { index ->
            val final = segmenter.push(voice)
            val snapshot = segmenter.preview()
            if ((index + 1) % 30 == 0 && index < 149) assertEquals((index + 1) * 320, snapshot!!.size)
            else assertNull(snapshot)
            if (index == 149) assertEquals(48000, final!!.size)
        }
    }

    @Test fun ignoresSilenceAndClicks() {
        repeat(1500) { assertNull(segmenter.push(quiet)) }
        repeat(3) { assertNull(segmenter.push(voice)) }
        repeat(40) { assertNull(segmenter.push(quiet)) }
    }

    @Test fun preRollRetainsTheLastTenFramesAcrossBufferBoundaries() {
        for (duration in listOf(10, 11, 149, 150, 151, 291, 1501)) {
            repeat(duration) { index ->
                assertNull(segmenter.push(ShortArray(320) { (index % 50).toShort() }))
            }
            repeat(5) { assertNull(segmenter.push(voice)) }
            val chunk = segmenter.finish()!!
            assertEquals(15 * 320, chunk.size)
            repeat(10) { i ->
                assertEquals((duration - 10 + i) % 50, chunk[i * 320].toInt())
            }
            assertArrayEquals(voice, chunk.copyOfRange(3200, 3520))
        }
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
