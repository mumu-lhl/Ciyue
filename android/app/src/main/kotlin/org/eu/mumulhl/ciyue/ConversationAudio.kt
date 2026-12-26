package org.eu.mumulhl.ciyue

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class ConversationAudio(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "ciyue/conversation")
    private var recognizer: SpeechRecognizer? = null
    private var speech: TextToSpeech? = null
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "stop") {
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
                        "listen" -> listen(language, local, result)
                        "speak" -> speak(language, local, call.argument<String>("text").orEmpty(), result)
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

    private fun listen(language: String, local: Boolean, result: MethodChannel.Result) {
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
            override fun onPartialResults(partialResults: Bundle?) {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })
        engine.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, local)
        })
    }

    private fun speak(language: String, local: Boolean, text: String, result: MethodChannel.Result) {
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
                        val voice = engine.voices?.filter {
                            it.locale.language == locale.language && !it.isNetworkConnectionRequired &&
                                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
                        }?.maxByOrNull { it.quality }
                        if (voice == null || engine.setVoice(voice) != TextToSpeech.SUCCESS) {
                            return@post finish(result, null)
                        }
                    }
                    engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(id: String?) {}
                        override fun onDone(id: String?) = complete("done")
                        @Deprecated("Android callback")
                        override fun onError(id: String?) = complete(null)
                        private fun complete(value: String?) {
                            activity.runOnUiThread { finish(result, value) }
                        }
                    })
                    if (engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "turn") == TextToSpeech.ERROR) {
                        finish(result, null)
                    }
                } catch (_: RuntimeException) {
                    finish(result, null)
                }
            }
        }
    }

    private fun cancel() {
        pending?.let { finish(it, null) }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        cancel()
    }
}
