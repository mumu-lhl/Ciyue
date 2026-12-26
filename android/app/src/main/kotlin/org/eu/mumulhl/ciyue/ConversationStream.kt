package org.eu.mumulhl.ciyue

import org.json.JSONObject
import org.vosk.Model
import org.vosk.Recognizer
import java.io.Closeable

// One decoder consumes every frame. Querying the hypothesis never resets decoder state.
internal class ConversationStream(path: String) : Closeable {
    private val model = Model(path)
    private val decoder = try {
        Recognizer(model, 16000f)
    } catch (error: Throwable) {
        model.close()
        throw error
    }
    private val hypotheses = StreamHypotheses()

    fun accept(frame: ShortArray, end: Long, previewAvailable: Boolean): StreamCaption? {
        val final = decoder.acceptWaveForm(frame, frame.size)
        return hypotheses.accept(end, final, previewAvailable) {
            if (final) JSONObject(decoder.result).optString("text")
            else JSONObject(decoder.partialResult).optString("partial")
        }
    }

    fun finish(end: Long): StreamCaption? = hypotheses.finish(end) {
        JSONObject(decoder.finalResult).optString("text")
    }

    override fun close() {
        try { decoder.close() } finally { model.close() }
    }
}
