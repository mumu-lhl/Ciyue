package org.eu.mumulhl.ciyue

import ai.onnxruntime.OrtEnvironment
import org.junit.Test

class SpeechOcrRuntimeTest {
    @Test
    fun speechLibraryLoadsAfterOcrInitializesOnnxRuntime() {
        OrtEnvironment.getEnvironment()
        System.loadLibrary("sherpa-onnx-c-api")
    }
}
