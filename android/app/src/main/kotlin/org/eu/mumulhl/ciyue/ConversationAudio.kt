package org.eu.mumulhl.ciyue

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.Voice
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class ConversationAudio(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "ciyue/conversation")
    private val peer = ConversationPeer(activity, channel)
    internal val lecture = ConversationLecture(activity, messenger)
    companion object { const val PICK_IMPORT = 4721 }
    private var picker: MethodChannel.Result? = null
    private var pickingK8 = false
    private var selected: android.net.Uri? = null

    fun picked(code: Int, data: Intent?) {
        val request = picker ?: return
        picker = null
        selected = data?.data?.takeIf { code == Activity.RESULT_OK && it.scheme == "content" }
        if (!pickingK8) return request.success(selected != null)
        val uri = selected ?: return request.success(null)
        selected = null
        kotlin.concurrent.thread {
            val archive = runCatching {
                val file = File.createTempFile("k8-", ".zip", activity.cacheDir)
                try {
                    checkNotNull(activity.contentResolver.openInputStream(uri)).use { input ->
                        file.outputStream().use { output ->
                            val buffer = ByteArray(64 * 1024)
                            var remaining = 32 * 1024 * 1024
                            while (true) {
                                val count = input.read(buffer)
                                if (count < 0) break
                                require(count <= remaining)
                                output.write(buffer, 0, count)
                                remaining -= count
                            }
                        }
                    }
                    file
                } catch (error: Throwable) {
                    file.delete()
                    throw error
                }
            }.getOrNull()
            activity.runOnUiThread {
                if (activity.isDestroyed) archive?.delete()
                else if (archive == null) request.error("archive", null, null)
                else request.success(archive.absolutePath)
            }
        }
    }

    private fun pick(model: Boolean, result: MethodChannel.Result, k8: Boolean = false) {
        if (picker != null) return result.error("busy", null, null)
        selected = null
        pickingK8 = k8
        picker = result
        try {
            activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "*/*"
                if (k8) {
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/zip", "application/octet-stream"))
                } else if (!model) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("audio/*", "video/*"))
            }, PICK_IMPORT)
        } catch (_: RuntimeException) {
            picker = null
            result.error("picker", null, null)
        }
    }

    private val decodeCancellation = TinyDecodeCancellation()
    private val deadlines = android.os.Handler(android.os.Looper.getMainLooper())

    @Volatile private var mediaGeneration = 0
    private var searchCapture = false
    private var capture: ConversationCapture? = null
    private var recognizer: SpeechRecognizer? = null
    private var speech: TextToSpeech? = null
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method.startsWith("peer")) {
                peer.handle(call, result)
            } else if (call.method == "pickK8") {
                pick(false, result, k8 = true)
            } else if (call.method == "pickImport") {
                pick(call.argument<Boolean>("model") == true, result)
            } else if (call.method == "tinyInstall" || call.method == "mediaPcm") {
                val uri = selected ?: return@setMethodCallHandler result.error("missing", null, null)
                selected = null
                val generation = ++mediaGeneration
                kotlin.concurrent.thread {
                    val data = runCatching {
                        if (call.method == "tinyInstall") TinyClient.install(activity, uri)
                        else MediaSpeech.decode(activity, uri) { generation != mediaGeneration }
                    }.getOrNull()
                    activity.runOnUiThread {
                        if (generation != mediaGeneration) result.success(null)
                        else if (data == null) result.error("media", null, null)
                        else result.success(data)
                    }
                }
            } else if (call.method == "tinyAvailable") {
                result.success(TinyClient.available(activity))
            } else if (call.method == "tinyDecode") {
                val pcm = call.argument<ByteArray>("pcm")!!
                val lang = call.argument<String>("language")!!
                val search = call.argument<Boolean>("search") == true
                val request = runCatching { decodeCancellation.open(search) }.getOrNull()
                    ?: return@setMethodCallHandler result.error("pipe", null, null)
                val release = request.release
                // Match tinyDecode's Dart deadline even if the provider is still busy.
                deadlines.postDelayed(release, 30_000L)
                kotlin.concurrent.thread {
                    val text = runCatching {
                        request.reader.use { TinyClient.decode(activity, pcm, lang, it) }
                    }.getOrNull()
                    activity.runOnUiThread {
                        deadlines.removeCallbacks(release)
                        release.run()
                        if (text == null) result.error("tiny", null, null) else result.success(text)
                    }
                }
            } else if (call.method == "cancelSearch") {
                cancelSearch()
                result.success(null)
            } else if (call.method == "capture" || call.method == "searchCapture") {
                if (pending != null) return@setMethodCallHandler result.error("busy", null, null)
                pending = result
                searchCapture = call.method == "searchCapture"
                val task = ConversationCapture()
                capture = task
                kotlin.concurrent.thread {
                    val pcm = runCatching { task.read() }.getOrNull()
                    activity.runOnUiThread {
                        if (pending === result) {
                            pending = null
                            capture = null
                            if (pcm == null) result.error("capture", null, null)
                            else {
                                val bytes = java.nio.ByteBuffer.allocate(pcm.size * 2)
                                    .order(java.nio.ByteOrder.LITTLE_ENDIAN)
                                bytes.asShortBuffer().put(pcm)
                                result.success(bytes.array())
                            }
                        }
                    }
                }
            } else if (call.method == "capability") {
                val sdk = Build.VERSION.SDK_INT
                val available = sdk >= 31 && runCatching {
                    SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)
                }.getOrDefault(false)
                result.success(mapOf("sdk" to sdk, "recognition" to available))
            } else if (call.method == "stop") {
                cancel()
                result.success(null)
            } else if (pending != null) {
                result.error("busy", null, null)
            } else {
                val language = call.argument<String>("language").orEmpty()
                val local = call.argument<Boolean>("local") != false
                pending = result
                try {
                    when (call.method) {
                        "listen", "support", "download" -> listen(language, local, result, call.method)
                        "speak" -> speak(language, local, call.argument<String>("text").orEmpty(), result, call.argument<Boolean>("slow") == true)
                        else -> finish(result, null)
                    }
                } catch (_: RuntimeException) {
                    finish(result, null)
                }
            }
        }
    }

    private fun finish(result: MethodChannel.Result, value: String?) {
        if (pending !== result) return
        pending = null
        recognizer?.destroy()
        recognizer = null
        speech?.stop()
        speech?.shutdown()
        speech = null
        if (value.isNullOrBlank()) result.error("unavailable", null, null)
        else result.success(value)
    }

    private fun listen(language: String, local: Boolean, result: MethodChannel.Result, action: String) {
        // EXTRA_PREFER_OFFLINE alone can be ignored by the default recognizer.
        val engine = if (local) {
            if (Build.VERSION.SDK_INT < 31 || !SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)) {
                return finish(result, null)
            }
            SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
        } else {
            SpeechRecognizer.createSpeechRecognizer(activity)
        }
        recognizer = engine
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, local)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        }
        if (action != "listen") {
            if (Build.VERSION.SDK_INT < 33) return finish(result, "unknown")
            if (action == "download") engine.triggerModelDownload(intent)
            engine.checkRecognitionSupport(intent, activity.mainExecutor, object : RecognitionSupportCallback {
                override fun onError(error: Int) = finish(result, "unknown")
                override fun onSupportResult(support: RecognitionSupport) {
                    fun matches(tag: String) = tag.equals(language, true) ||
                        tag.equals(language.substringBefore("-"), true)
                    val state = when {
                        support.installedOnDeviceLanguages.any(::matches) -> "installed"
                        support.pendingOnDeviceLanguages.any(::matches) -> "pending"
                        support.supportedOnDeviceLanguages.any(::matches) -> "available"
                        else -> "unknown"
                    }
                    finish(result, state)
                }
            })
            return
        }
        engine.setRecognitionListener(object : RecognitionListener {
            override fun onResults(results: Bundle?) {
                finish(result, results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull())
            }
            override fun onError(error: Int) = finish(result, null)
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onPartialResults(partialResults: Bundle?) {
                if (pending !== result) return
                partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?.firstOrNull()?.let { channel.invokeMethod("partial", it) }
            }
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })
        engine.startListening(intent)
    }

    private fun speak(language: String, local: Boolean, text: String, result: MethodChannel.Result, slow: Boolean) {
        speech = TextToSpeech(activity.applicationContext) { status ->
            activity.window.decorView.post {
                if (pending !== result) return@post
                val engine = speech ?: return@post
                try {
                    val locale = Locale.forLanguageTag(language)
                    if (status != TextToSpeech.SUCCESS || engine.setLanguage(locale) < 0) {
                        return@post finish(result, null)
                    }
                    if (local) {
                        val preferred = engine.voice?.name
                        val voice = engine.voices?.filter {
                            it.locale.language == locale.language && !it.isNetworkConnectionRequired &&
                                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
                        }?.maxWithOrNull(
                            compareBy<Voice> { it.locale == locale }
                                .thenBy { it.name == preferred }
                                .thenBy { it.quality }
                                .thenBy { it.name },
                        )
                        if (voice == null || engine.setVoice(voice) != TextToSpeech.SUCCESS) {
                            return@post finish(result, null)
                        }
                    }
                    val espeak = local && engine.defaultEngine == "com.reecedunn.espeak"
                    val espeakEnglish = espeak && locale.language == "en"
                    if (slow) engine.setSpeechRate(0.65f)
                    else if (espeak && locale.language == "fa") engine.setSpeechRate(0.82f)
                    else if (espeakEnglish) {
                        engine.setSpeechRate(0.75f)
                        engine.setPitch(1.10f)
                    }
                    // Give unpunctuated headings a pause before the next sentence.
                    val spoken = if (espeakEnglish) {
                        text.replace(Regex("""(?<=[a-zA-Z])\s*\n(?=[A-Z])"""), ". ")
                    } else text
                    engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(id: String?) {}
                        override fun onDone(id: String?) = complete("done")
                        @Deprecated("Android callback")
                        override fun onError(id: String?) = complete(null)
                        private fun complete(value: String?) {
                            activity.runOnUiThread { finish(result, value) }
                        }
                    })
                    if (engine.speak(spoken, TextToSpeech.QUEUE_FLUSH, null, "turn") == TextToSpeech.ERROR) {
                        finish(result, null)
                    }
                } catch (_: RuntimeException) {
                    finish(result, null)
                }
            }
        }
    }

    fun cancelSearch() {
        decodeCancellation.cancelSearch()
        if (searchCapture && capture != null) cancelCapture()
    }

    private fun cancel() {
        mediaGeneration++
        decodeCancellation.cancelRegular()
        // Stop belongs to Conversation. A pending speech request without a
        // microphone task must still finish after a previous search capture.
        if (!searchCapture || capture == null) cancelCapture()
    }

    private fun cancelCapture() {
        capture?.cancelled = true
        capture = null
        pending?.let { finish(it, null) }
    }

    fun dispose() {
        picker?.success(if (pickingK8) null else false)
        picker = null
        selected = null
        cancelSearch()
        lecture.dispose()
        peer.close()
        channel.setMethodCallHandler(null)
        cancel()
    }
}
