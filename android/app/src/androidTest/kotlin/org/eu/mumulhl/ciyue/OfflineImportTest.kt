package org.eu.mumulhl.ciyue

import android.graphics.BitmapFactory
import androidx.test.platform.app.InstrumentationRegistry
import org.eu.mumulhl.ciyue.screenocr.OcrEngine
import org.eu.mumulhl.ciyue.screenocr.ScreenOcrSettings
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.File

class OfflineImportTest {
    @Test fun realMediaAndBookPages() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val assets = instrumentation.context.assets
        assumeTrue(assets.list("offline")?.contains("rec.onnx") == true)
        val context = instrumentation.targetContext
        val root = java.nio.file.Files.createTempDirectory(context.cacheDir.toPath(), "k8").toFile()
        try {
            for (name in listOf("rec.onnx", "det.onnx", "keys.txt", "speech.wav", "speech.mp4")) {
                assets.open("offline/$name").use { input ->
                    File(root, name).outputStream().use { input.copyTo(it) }
                }
            }
            for (name in listOf("speech.wav", "speech.mp4")) {
                val path = File(root, name).path
                val pcm = MediaSpeech.decode(path) { false }
                check(pcm.size in 320000..384000 && pcm.any { it.toInt() != 0 })
                check(runCatching { MediaSpeech.decode(path) { true } }.isFailure)
            }
            val model = ScreenOcrSettings.ActiveModel(root, setOf("persian"))
            OcrEngine(listOf(model)).use { engine ->
                for (page in listOf("0003", "0007")) {
                    val image = assets.open("offline/$page.png").use { BitmapFactory.decodeStream(it)!! }
                    try {
                        val start = android.os.SystemClock.elapsedRealtime()
                        val result = engine.recognize(image)
                        android.util.Log.i("OfflineImport", "${model.directory.name} $page ${android.os.SystemClock.elapsedRealtime()-start} ms ${result.tokens.size} words ${result.text.take(180)}")
                        // Transcribed from the pinned scans, in page order.
                        val anchors = if (page == "0003") listOf("خدا", "حافظ", "تاریخ", "انتشار")
                            else listOf("حزب", "صحیح", "دوستانه", "سیاسی")
                        val text = result.text.replace('ي', 'ی').replace('ك', 'ک')
                        var offset = 0
                        for (word in anchors) {
                            val index = text.indexOf(word, offset)
                            check(index >= 0) { "$page missing or out of order: $word" }
                            offset = index + word.length
                        }
                        check(result.tokens.isNotEmpty() && result.text.any { it in '\u0600'..'\u06ff' })
                    } finally { image.recycle() }
                }
            }
        } finally { root.deleteRecursively() }
    }
}
