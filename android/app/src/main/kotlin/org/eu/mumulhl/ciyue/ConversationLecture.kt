package org.eu.mumulhl.ciyue

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread

internal class ConversationLecture(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "ciyue/lecture")
    @Volatile private var session: Int? = null
    private var overlay: CaptionOverlay? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val id = call.argument<Int>("id")!!
                    if (session != null || Build.VERSION.SDK_INT < 31) {
                        return@setMethodCallHandler result.error("busy", null, null)
                    }
                    session = id
                    if (call.argument<Boolean>("overlay") == true) {
                        try {
                            check(Settings.canDrawOverlays(activity))
                            check(ConversationCaptionService.owner == null)
                            val link = CaptionOverlay({ if (session == id) capture(id) },
                                { failed -> if (session == id) finish(failed) })
                            overlay = link
                            ConversationCaptionService.owner = link
                            activity.startForegroundService(Intent(activity, ConversationCaptionService::class.java)
                                .putExtra("title", call.argument<String>("title"))
                                .putExtra("stop", call.argument<String>("stop")))
                        } catch (_: Exception) {
                            stop()
                            return@setMethodCallHandler result.error("overlay", null, null)
                        }
                    } else capture(id)
                    result.success(null)
                }
                "stop" -> {
                    stop()
                    result.success(null)
                }
                "display" -> {
                    if (session == call.argument<Int>("id")) overlay?.display?.invoke(call.argument<String>("text").orEmpty())
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun capture(id: Int) {
        thread(name = "Ciyue lecture microphone") {
            val inFlight = AtomicInteger()
            var dropped = false
            try {
                val mono = AudioFormat.CHANNEL_IN_MONO
                val pcm = AudioFormat.ENCODING_PCM_16BIT
                val min = AudioRecord.getMinBufferSize(16000, mono, pcm)
                check(min > 0)
                val recorder = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,
                    16000, mono, pcm, maxOf(6400, min))
                try {
                    if (session != id) return@thread
                    recorder.startRecording()
                    check(recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING)
                    val frames = ConversationSegmenter()
                    val frame = ShortArray(320)
                    while (session == id) {
                        var offset = 0
                        while (offset < frame.size && session == id) {
                            val count = recorder.read(frame, offset, frame.size - offset)
                            check(count > 0)
                            offset += count
                        }
                        if (session != id) break
                        val samples = frames.push(frame) ?: continue
                        if (inFlight.get() >= 3) {
                            if (!dropped) activity.runOnUiThread {
                                if (session == id) channel.invokeMethod("skipped", id)
                            }
                            dropped = true
                            continue
                        }
                        dropped = false
                        val bytes = ByteBuffer.allocate(samples.size * 2).order(ByteOrder.LITTLE_ENDIAN)
                        bytes.asShortBuffer().put(samples)
                        inFlight.incrementAndGet()
                        activity.runOnUiThread {
                            if (session == id) channel.invokeMethod("chunk", mapOf("id" to id, "pcm" to bytes.array()),
                                object : MethodChannel.Result {
                                    override fun success(result: Any?) { inFlight.decrementAndGet() }
                                    override fun error(code: String, message: String?, details: Any?) = notImplemented()
                                    override fun notImplemented() {
                                        if (session == id) finish(true)
                                    }
                                })
                        }
                    }
                } finally {
                    recorder.release()
                }
            } catch (_: Exception) {
                activity.runOnUiThread { if (session == id) finish(true) }
            }
        }
    }

    private fun finish(failed: Boolean) {
        val id = session ?: return
        stop()
        channel.invokeMethod(if (failed) "failed" else "ended", id)
    }

    private fun stop() {
        session = null
        if (overlay != null && ConversationCaptionService.owner === overlay) {
            ConversationCaptionService.owner = null
            activity.stopService(Intent(activity, ConversationCaptionService::class.java))
        }
        overlay = null
    }

    fun dispose() {
        stop()
        channel.setMethodCallHandler(null)
    }
}
