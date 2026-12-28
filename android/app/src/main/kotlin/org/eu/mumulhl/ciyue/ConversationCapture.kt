package org.eu.mumulhl.ciyue

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder

internal class ConversationCapture {
    @Volatile var cancelled = false

    // 20 ms frames, with a rolling noise floor before speech begins.
    @SuppressLint("MissingPermission")
    fun read(): ShortArray? {
        val format = AudioFormat.ENCODING_PCM_16BIT
        val mono = AudioFormat.CHANNEL_IN_MONO
        val min = AudioRecord.getMinBufferSize(16000, mono, format)
        if (min <= 0 || cancelled) return null
        val recorder = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,
            16000, mono, format, maxOf(min, 16000))
        try {
            if (recorder.state != AudioRecord.STATE_INITIALIZED || cancelled) return null
            recorder.startRecording()
            val samples = ShortArray(16000 * 25)
            var floor = 60.0
            var start = -1
            var voiced = 0
            var quiet = 0
            var offset = 0
            while (!cancelled && offset + 320 <= samples.size) {
                val n = recorder.read(samples, offset, 320)
                if (n <= 0) return null
                var energy = 0.0
                for (i in offset until offset + n) energy += kotlin.math.abs(samples[i].toInt())
                energy /= n
                if (energy > maxOf(160.0, floor * 2.8)) {
                    if (start < 0) start = maxOf(0, offset - 8000)
                    voiced++
                    quiet = 0
                } else if (start < 0) {
                    floor = 0.93 * floor + 0.07 * energy
                } else if (++quiet >= (if (voiced >= 100) 75 else 45)) {
                    // Longer utterances often contain a mid-sentence pause.
                    if (voiced >= 5) break
                    start = -1
                    voiced = 0
                }
                offset += n
                if (start < 0 && offset >= 16000 * 8) return null
            }
            return if (cancelled || voiced < 5) null else prepareSpeech(samples, start, offset)
        } finally {
            recorder.release()
        }
    }
}

// Quiet microphones can leave consonants close to the quantization floor.
// Use a single bounded gain for the entire utterance, never frame-by-frame
// gain that pumps background noise between syllables.
internal fun prepareSpeech(samples: ShortArray, start: Int, end: Int): ShortArray {
    var peak = 0
    for (i in start until end) peak = maxOf(peak, kotlin.math.abs(samples[i].toInt()))
    if (peak == 0 || peak >= 16384) return samples.copyOfRange(start, end)
    val gain = minOf(4.0, 16384.0 / peak)
    return ShortArray(end - start) { (samples[it + start] * gain).toInt().toShort() }
}
