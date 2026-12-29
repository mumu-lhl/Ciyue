package org.eu.mumulhl.ciyue.screenocr

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

/**
 * Guards the store-managed Persian OCR contract: keys.txt line order must map
 * directly to CTC class indices, and a Ketab graph must be dispatched to
 * runKetab regardless of where the model was installed from.
 */
class KetabCharacterMappingTest {
    @get:Rule
    val temp = TemporaryFolder()

    private fun writeKeys(characters: List<String>): File {
        val file = File(temp.root, KetabReaderContract.KEYS_FILE)
        // Mirrors store.dart's keys.txt generation: the dict followed by a
        // blank entry line for the CTC blank token.
        file.writeText("${characters.joinToString("\n")}\n \n")
        return file
    }

    @Test
    fun `store keys file maps CTC classes to the expected Persian text`() {
        val dict = listOf(" ", "ا", "ب", "ت", "ک")
        val characters = KetabReaderContract.readCharacters(writeKeys(dict))
        // The trailing blank entry is harmless padding; CTC uses classes = dict.size + 1
        // with class 0 as blank and class (i + 1) mapping to dict[i].
        assertEquals(dict + listOf(" "), characters)

        val classes = dict.size + 1
        // Visual RTL run "باتک" (class indices: ب=3, ا=2, ت=4, ک=5), with blanks
        // between steps so no character is collapsed as a repeated CTC label.
        val steps = listOf(3, 0, 2, 0, 4, 0, 5)
        val output = FloatArray(steps.size * classes)
        for ((step, cls) in steps.withIndex()) output[step * classes + cls] = 0.9f

        val decoded = PaddlePostprocess.decodeCtc(output, steps.size, classes, characters)
        val logical = OcrTextScript.readingOrder(decoded.map { it.text }, setOf("persian"))
        assertEquals("کتاب", logical.joinToString("") { decoded[it].text })
    }

    @Test
    fun `reordered keys file changes the recognized text`() {
        val classes = 6
        val steps = listOf(3, 0, 2, 0, 4, 0, 5)
        val output = FloatArray(steps.size * classes)
        for ((step, cls) in steps.withIndex()) output[step * classes + cls] = 0.9f

        val original = KetabReaderContract.readCharacters(writeKeys(listOf(" ", "ا", "ب", "ت", "ک")))
        val swapped = KetabReaderContract.readCharacters(writeKeys(listOf(" ", "ب", "ا", "ت", "ک")))

        fun decode(characters: List<String>): String {
            val decoded = PaddlePostprocess.decodeCtc(output, steps.size, classes, characters)
            val order = OcrTextScript.readingOrder(decoded.map { it.text }, setOf("persian"))
            return order.joinToString("") { decoded[it].text }
        }

        assertEquals("کتاب", decode(original))
        assertEquals("کتبا", decode(swapped))
    }

    @Test
    fun `ketab reader is detected by its graph signature`() {
        assertTrue(
            KetabReaderContract.isKetabReader(
                scripts = setOf("persian"),
                inputNames = setOf("image", "widths"),
                outputNames = setOf("logprobs", "lengths"),
            ),
        )
        assertFalse(
            KetabReaderContract.isKetabReader(
                scripts = setOf("persian"),
                inputNames = setOf("input"),
                outputNames = setOf("output"),
            ),
        )
        assertFalse(
            KetabReaderContract.isKetabReader(
                scripts = setOf("latin"),
                inputNames = setOf("image", "widths"),
                outputNames = setOf("logprobs", "lengths"),
            ),
        )
    }
}
