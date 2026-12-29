package org.eu.mumulhl.ciyue

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioPlaybackCaptureConfiguration
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Handler
import android.os.Looper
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
    private class Session(val id: Int)
    @Volatile private var session: Session? = null
    @Volatile private var draining: Session? = null
    private var overlay: CaptionOverlay? = null

    companion object { const val REQUEST = 4720 }
    private var pending: ((Intent) -> Unit)? = null
    private var projection: MediaProjection? = null

    fun complete(code: Int, data: Intent?) {
        val accept = pending ?: return
        pending = null
        if (code != Activity.RESULT_OK || data == null) finish(false)
        else try { accept(data) } catch (_: Exception) { finish(true) }
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val id = call.argument<Int>("id")!!
                    if (session != null || Build.VERSION.SDK_INT < 31) {
                        return@setMethodCallHandler result.error("busy", null, null)
                    }
                    val current = Session(id)
                    session = current
                    val floating = call.argument<Boolean>("overlay") == true
                    val playback = call.argument<Boolean>("playback") == true
                    val streamPath = call.argument<String>("streamPath")
                    fun launch(token: Intent?) {
                        if (session !== current) return
                        if (floating) check(Settings.canDrawOverlays(activity))
                        check(ConversationCaptionService.owner == null)
                        val link = CaptionOverlay(playback, floating, {
                            if (session === current) {
                                if (playback) {
                                    val manager = checkNotNull(activity.getSystemService(MediaProjectionManager::class.java))
                                    val active = requireNotNull(manager.getMediaProjection(Activity.RESULT_OK, requireNotNull(token)))
                                    projection = active
                                    active.registerCallback(object : MediaProjection.Callback() {
                                        override fun onStop() {
                                            if (session === current) finish(false)
                                        }
                                    }, Handler(Looper.getMainLooper()))
                                    capture(current, streamPath, active)
                                } else capture(current, streamPath)
                            }
                        }, { failed -> if (session === current) finish(failed) }, {
                            if (session === current && draining !== current) {
                                draining = current
                                Handler(Looper.getMainLooper()).postDelayed({
                                    if (session === current && draining === current) finish(true)
                                }, 5000L)
                            }
                        })
                        overlay = link
                        ConversationCaptionService.owner = link
                        activity.startForegroundService(Intent(activity, ConversationCaptionService::class.java)
                            .putExtra("title", call.argument<String>("title"))
                            .putExtra("stop", call.argument<String>("stop")))
                    }
                    try {
                        if (playback) {
                            val manager = checkNotNull(activity.getSystemService(MediaProjectionManager::class.java))
                            pending = { launch(it) }
                            activity.startActivityForResult(manager.createScreenCaptureIntent(), REQUEST)
                        } else if (floating) launch(null)
                        else capture(current, streamPath)
                    } catch (_: Exception) {
                        stop()
                        return@setMethodCallHandler result.error("capture", null, null)
                    }
                    result.success(null)
                }
                "drain" -> {
                    if (session != null && session?.id == call.argument<Int>("id")) {
                        if (pending != null) finish(false) else draining = session
                    }
                    result.success(null)
                }
                "stop" -> {
                    stop()
                    result.success(null)
                }
                "display" -> {
                    if (session?.id == call.argument<Int>("id")) overlay?.display?.invoke(call.argument<String>("text").orEmpty())
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun capture(current: Session, streamPath: String?, media: MediaProjection? = null) {
        val id = current.id
        thread(name = "Ciyue lecture audio") {
            val backlog = CaptionBacklog {
                activity.runOnUiThread {
                    if (session === current) channel.invokeMethod("skipped", id)
                }
            }
            try {
                if (session !== current) return@thread
                val mono = AudioFormat.CHANNEL_IN_MONO
                val pcm = AudioFormat.ENCODING_PCM_16BIT
                val min = AudioRecord.getMinBufferSize(16000, mono, pcm)
                check(min > 0)
                val bufferBytes = maxOf(if (streamPath == null) 6400 else 64000, min)
                val recorder = if (media != null) {
                    val config = AudioPlaybackCaptureConfiguration.Builder(media)
                        .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                        .addMatchingUsage(AudioAttributes.USAGE_GAME)
                        .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                        .excludeUid(android.os.Process.myUid()).build()
                    AudioRecord.Builder().setAudioPlaybackCaptureConfig(config)
                        .setAudioFormat(AudioFormat.Builder().setEncoding(pcm)
                            .setSampleRate(16000).setChannelMask(mono).build())
                        .setBufferSizeInBytes(bufferBytes).build()
                } else AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,
                    16000, mono, pcm, bufferBytes)
                var stream: ConversationStream? = null
                try {
                    if (session !== current) return@thread
                    if (streamPath != null) stream = ConversationStream(streamPath)
                    if (session !== current) return@thread
                    recorder.startRecording()
                    val origin = android.os.SystemClock.elapsedRealtime()
                    check(recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING)
                    val frames = if (stream == null) ConversationSegmenter() else null
                    val silence = ConversationSilence()
                    val frame = ShortArray(320)
                    var elapsed = 0L
                    var silent = false
                    val previewBusy = AtomicInteger()
                    val resumePreviews = java.util.concurrent.atomic.AtomicLong(0L)
                    while (session === current && draining !== current) {
                        var offset = 0
                        while (offset < frame.size && session === current) {
                            val count = recorder.read(frame, offset, frame.size - offset)
                            check(count > 0)
                            offset += count
                        }
                        if (session !== current) break
                        elapsed += 20
                        if (media != null && silent != silence.push(frame)) {
                            silent = !silent
                            val event = if (silent) "silent" else "audible"
                            activity.runOnUiThread {
                                if (session === current) channel.invokeMethod(event, id)
                            }
                        }
                        val update = stream?.accept(frame, elapsed, previewAvailable = previewBusy.get() == 0)
                        if (stream != null && update == null) continue
                        val complete = frames?.push(frame)
                        val preview = update?.interim ?: (complete == null)
                        if (!preview) {
                            if (!backlog.reserve()) continue
                        } else if (update == null && (previewBusy.get() != 0 || !backlog.isEmpty() ||
                            android.os.SystemClock.elapsedRealtime() < resumePreviews.get())) continue

                        val samples = if (update == null) {
                            complete ?: frames?.preview() ?: continue
                        } else null
                        val end = elapsed
                        val chunk = mutableMapOf<String, Any>(
                            "id" to id, "preview" to preview, "originMs" to origin, "endMs" to end
                        )
                        if (update != null) {
                            chunk["startMs"] = update.start
                            chunk["transcript"] = update.text
                        } else if (samples != null) {
                            chunk["startMs"] = end - samples.size / 16
                            chunk["pcm"] = ByteBuffer.allocate(samples.size * 2).order(ByteOrder.LITTLE_ENDIAN)
                                .apply { asShortBuffer().put(samples) }.array()
                        }
                        if (preview) previewBusy.incrementAndGet()
                        val sent = android.os.SystemClock.elapsedRealtime()
                        activity.runOnUiThread {
                            if (session === current) channel.invokeMethod("chunk", chunk,
                                object : MethodChannel.Result {
                                    override fun success(result: Any?) {
                                        if (preview && android.os.SystemClock.elapsedRealtime() - sent >= 800) {
                                            resumePreviews.set(android.os.SystemClock.elapsedRealtime() + 15000L)
                                        }
                                        if (preview) previewBusy.decrementAndGet() else backlog.complete()
                                    }
                                    override fun error(code: String, message: String?, details: Any?) = notImplemented()
                                    override fun notImplemented() {
                                        if (session === current) finish(true)
                                    }
                                })
                        }
                    }
                    if (session === current && draining === current) {
                        recorder.stop()
                        val last = stream?.finish(elapsed)
                        val tail = frames?.finish()
                        val pcmTail = tail?.let { samples ->
                            ByteBuffer.allocate(samples.size * 2).order(ByteOrder.LITTLE_ENDIAN)
                                .apply { asShortBuffer().put(samples) }.array()
                        }
                        activity.runOnUiThread {
                            if (session === current) {
                                if (last != null) channel.invokeMethod("chunk", mapOf(
                                    "id" to id, "transcript" to last.text, "preview" to false,
                                    "originMs" to origin, "startMs" to last.start, "endMs" to last.end
                                ))
                                if (pcmTail != null) channel.invokeMethod("chunk", mapOf(
                                    "id" to id, "pcm" to pcmTail, "preview" to false,
                                    "originMs" to origin, "startMs" to elapsed - pcmTail.size / 32,
                                    "endMs" to elapsed
                                ))
                                channel.invokeMethod("drained", id)
                                stop()
                            }
                        }
                    }
                } finally {
                    recorder.release()
                    stream?.close()
                }
            } catch (_: LinkageError) {
                activity.runOnUiThread { if (session === current) finish(true) }
            } catch (_: Exception) {
                activity.runOnUiThread { if (session === current) finish(true) }
            }
        }
    }

    private fun finish(failed: Boolean) {
        val id = session?.id ?: return
        stop()
        channel.invokeMethod(if (failed) "failed" else "ended", id)
    }

    private fun stop() {
        session = null
        draining = null
        pending = null
        projection?.stop()
        projection = null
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
