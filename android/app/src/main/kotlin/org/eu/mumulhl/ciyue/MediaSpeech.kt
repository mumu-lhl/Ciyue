package org.eu.mumulhl.ciyue

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Bounded local file import. No microphone, projection or network source. */
internal object MediaSpeech {
    fun decode(path: String, cancelled: () -> Boolean): ByteArray {
        return read(cancelled) { extractor ->
            java.io.FileInputStream(path).use { extractor.setDataSource(it.fd) }
        }
    }

    fun decode(context: android.content.Context, uri: android.net.Uri, cancelled: () -> Boolean): ByteArray {
        require(uri.scheme == "content")
        return read(cancelled) { it.setDataSource(context, uri, null) }
    }

    private fun read(cancelled: () -> Boolean, open: (MediaExtractor) -> Unit): ByteArray {
        val extractor = MediaExtractor()
        try {
            open(extractor)
            val track = (0 until extractor.trackCount).first {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            }
            extractor.selectTrack(track)
            val format = extractor.getTrackFormat(track)
            val mime = format.getString(MediaFormat.KEY_MIME)!!
            val pcm = MonoPcm()
            if (mime == "audio/raw") {
                pcm.configure(format)
                val data = ByteBuffer.allocateDirect(1024 * 1024)
                while (!cancelled()) {
                    data.clear()
                    val size = extractor.readSampleData(data, 0)
                    if (size < 0) break
                    data.position(0)
                    data.limit(size)
                    pcm.append(data)
                    if (!extractor.advance()) break
                }
            } else {
                val codec = MediaCodec.createDecoderByType(mime)
                try {
                    codec.configure(format, null, null, 0)
                    codec.start()
                    val info = MediaCodec.BufferInfo()
                    var ended = false
                    var idle = 0
                    while (!cancelled()) {
                        check(++idle < 1000)
                        if (!ended) {
                            val slot = codec.dequeueInputBuffer(5000)
                            if (slot >= 0) {
                                val count = extractor.readSampleData(codec.getInputBuffer(slot)!!, 0)
                                ended = count < 0
                                codec.queueInputBuffer(slot, 0, maxOf(0, count),
                                    if (ended) 0L else extractor.sampleTime,
                                    if (ended) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
                                if (!ended) extractor.advance()
                                idle = 0
                            }
                        }
                        val slot = codec.dequeueOutputBuffer(info, 10000)
                        if (slot == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) pcm.configure(codec.outputFormat)
                        if (slot >= 0) {
                            idle = 0
                            try {
                                if (info.size > 0) pcm.append(codec.getOutputBuffer(slot)!!)
                            } finally {
                                codec.releaseOutputBuffer(slot, false)
                            }
                            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                        }
                    }
                } finally {
                    codec.release()
                }
            }
            check(!cancelled())
            return pcm.finish()
        } finally {
            extractor.release()
        }
    }

    private class MonoPcm {
        private val bytes = ByteArrayOutputStream()
        private var rate = 0
        private var channels = 0
        private var phase = 0
        private var sum = 0
        private var count = 0

        fun configure(format: MediaFormat) {
            rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            require(rate in 8000..192000 && channels in 1..8)
            require(!format.containsKey(MediaFormat.KEY_PCM_ENCODING) ||
                format.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_16BIT)
        }

        fun append(data: ByteBuffer) {
            require(channels > 0 && data.remaining() % (2 * channels) == 0)
            data.order(ByteOrder.LITTLE_ENDIAN)
            while (data.hasRemaining()) {
                var sample = 0
                repeat(channels) { sample += data.short.toInt() }
                sum += sample / channels
                count++
                phase += 16000
                if (phase >= rate) {
                    val value = sum / count
                    while (phase >= rate) {
                        require(bytes.size() < 32000 * 300)
                        bytes.write(value)
                        bytes.write(value shr 8)
                        phase -= rate
                    }
                    sum = 0
                    count = 0
                }
            }
        }

        fun finish() = bytes.toByteArray().also { require(it.isNotEmpty()) }
    }
}
