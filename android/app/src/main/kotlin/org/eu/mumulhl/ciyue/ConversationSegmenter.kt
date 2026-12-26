package org.eu.mumulhl.ciyue

import java.util.concurrent.atomic.AtomicInteger

// The capture thread reserves slots. Flutter replies release them on the main thread.
internal class CaptionBacklog(private val skipped: () -> Unit) {
    private val pending = AtomicInteger()
    private var overloaded = false

    fun reserve(): Boolean {
        if (pending.get() >= 3) {
            if (!overloaded) skipped()
            overloaded = true
            return false
        }
        pending.incrementAndGet()
        overloaded = false
        return true
    }

    fun complete() {
        pending.decrementAndGet()
    }

    fun isEmpty() = pending.get() == 0
}

// 16 kHz mono, 20 ms frames. Keep 200 ms before the onset so quiet
// consonants preceding the first voiced frame are not lost.
internal class ConversationSegmenter {
    private val buffer = ShortArray(16000 * 3)
    private var used = 0
    private var voiced = 0
    private var quiet = 0
    private var floor = 60.0


    // Snapshots leave the audio intact for the final recognition pass.
    fun preview(): ShortArray? =
        if (voiced >= 15 && used > 0 && used % 9600 == 0) buffer.copyOf(used) else null

    fun push(frame: ShortArray): ShortArray? {
        require(frame.size == 320)
        val level = frame.sumOf { kotlin.math.abs(it.toInt()) } / 320.0
        if (level > maxOf(160.0, floor * 2.8)) {
            voiced++
            quiet = 0
        } else if (voiced == 0) {
            floor = floor * 0.93 + level * 0.07
            if (used >= 3200) {
                buffer.copyInto(buffer, 0, used - 2880, used)
                used = 2880
            }
        } else {
            quiet++
        }
        frame.copyInto(buffer, used)
        used += frame.size
        // Prefer a word boundary after 1.6 s. Earlier pauses need 240 ms.
        val pauseFrames = if (used >= 25600) 4 else 12
        if (quiet < pauseFrames && used < buffer.size) return null
        return finish()
    }

    fun finish(): ShortArray? {
        val chunk = if (voiced >= 5) buffer.copyOf(used) else null
        used = 0
        voiced = 0
        quiet = 0
        return chunk
    }
}

internal class ConversationSilence {
    private var count = 0
    fun push(frame: ShortArray): Boolean {
        count = if (frame.sumOf { kotlin.math.abs(it.toInt()) } < frame.size) minOf(300, count + 1) else 0
        return count == 300
    }
}
