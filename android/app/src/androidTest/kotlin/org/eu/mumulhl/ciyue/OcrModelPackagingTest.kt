package org.eu.mumulhl.ciyue

import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.zip.ZipFile

/**
 * End-to-end guard against re-bundling OCR weights: inspects the installed
 * base and split APKs, not just the source tree. A Gradle task that injects
 * generated ONNX assets would be caught here even if the source assets folder
 * stays clean.
 */
class OcrModelPackagingTest {
    @Test
    fun installedApksContainNoBundledOnnxModels() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val info = context.applicationInfo
        val apks = listOfNotNull(info.sourceDir) + info.splitSourceDirs.orEmpty()
        assertTrue("Expected at least the base APK", apks.isNotEmpty())

        val offenders = mutableListOf<String>()
        for (path in apks) {
            ZipFile(path).use { zip ->
                val entries = zip.entries()
                while (entries.hasMoreElements()) {
                    val name = entries.nextElement().name
                    if (name.endsWith(".onnx", ignoreCase = true) ||
                        name.startsWith("assets/ketab/")
                    ) {
                        offenders += "${path.substringAfterLast('/')}!$name"
                    }
                }
            }
        }
        assertTrue("Bundled OCR assets found in APK: $offenders", offenders.isEmpty())
    }
}
