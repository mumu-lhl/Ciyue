package org.eu.mumulhl.ciyue

import ai.onnxruntime.OrtEnvironment
import androidx.test.platform.app.InstrumentationRegistry
import java.util.zip.ZipFile
import org.junit.Assert.assertFalse
import org.junit.Test

class SpeechOcrRuntimeTest {
    @Test
    fun installedApksContainNoOnnxModels() {
        val app = InstrumentationRegistry.getInstrumentation().targetContext.applicationInfo
        for (path in listOf(app.sourceDir) + app.splitSourceDirs.orEmpty().toList()) {
            ZipFile(path).use { apk ->
                for (entry in apk.entries().asSequence()) {
                    assertFalse("Unexpected model in $path: ${entry.name}",
                        entry.name.endsWith(".onnx", ignoreCase = true))
                }
            }
        }
    }

    @Test
    fun speechLibraryLoadsAfterOcrInitializesOnnxRuntime() {
        OrtEnvironment.getEnvironment()
        System.loadLibrary("sherpa-onnx-c-api")
    }
}
