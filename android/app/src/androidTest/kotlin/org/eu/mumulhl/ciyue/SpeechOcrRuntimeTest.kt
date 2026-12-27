package org.eu.mumulhl.ciyue

import ai.onnxruntime.OrtEnvironment
import androidx.test.platform.app.InstrumentationRegistry
import org.eu.mumulhl.ciyue.screenocr.OcrEngine
import org.eu.mumulhl.ciyue.screenocr.ScreenOcrSettings
import org.junit.Test

class SpeechOcrRuntimeTest {
    @Test
    fun packagedPersianReaderOpensWithoutAnImportedModel() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val model = ScreenOcrSettings.ActiveModel(java.io.File("ketab"), setOf("persian"), context.assets)
        OcrEngine(listOf(model)).close()
    }

    @Test
    fun speechLibraryLoadsAfterOcrInitializesOnnxRuntime() {
        OrtEnvironment.getEnvironment()
        System.loadLibrary("sherpa-onnx-c-api")
    }
}
