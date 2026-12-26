package org.eu.mumulhl.ciyue

import org.json.JSONObject
import org.vosk.Model
import org.vosk.Recognizer
import java.io.Closeable

internal data class StreamCaption(val text: String, val interim: Boolean, val start: Long, val end: Long)

// One decoder consumes every frame. Querying the hypothesis never resets decoder state.
internal class ConversationStream(path: String) : Closeable {
    private val model = Model(path)
    private val decoder = try {
        Recognizer(model, 16000f)
    } catch (error: Throwable) {
        model.close()
        throw error
    }
    private var previous = ""
    private var start = 0L
    private var lastPoll = 0L

    fun accept(frame: ShortArray, end: Long): StreamCaption? {
        val final = decoder.acceptWaveForm(frame, frame.size)
        if (!final && end - lastPoll < 300) return null
        lastPoll = end
        val text = if (final) JSONObject(decoder.result).optString("text").trim()
            else JSONObject(decoder.partialResult).optString("partial").trim()
        if (!final && previous == text) return null
        val result = StreamCaption(text, !final, start, end)
        if (final) {
            start = end
            previous = ""
        } else previous = text
        return result
    }

    fun finish(end: Long): StreamCaption? {
        if (end <= start) return null
        val text = JSONObject(decoder.finalResult).optString("text").trim()
        return if (text.isEmpty()) null else StreamCaption(text, false, start, end)
    }

    override fun close() {
        try { decoder.close() } finally { model.close() }
    }
}
