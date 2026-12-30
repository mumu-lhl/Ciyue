package org.eu.mumulhl.ciyue.screenocr

import java.io.File

/** Pure, Android/ONNX-free helpers for the store-managed OCR reader contract. */
internal object KetabReaderContract {
    const val KEYS_FILE = "keys.txt"

    /** Reads an installed model's keys.txt character table in exact line order. */
    fun readCharacters(file: File): List<String> =
        file.bufferedReader(Charsets.UTF_8).use { reader -> reader.readLines() }

    /**
     * Detects the iw4p/ketab-ocr reader contract by its ONNX graph signature
     * alone. Script labels only govern reading order and punctuation mirroring,
     * so a locally imported Ketab graph dispatches to runKetab even if the user
     * did not select Persian.
     */
    fun isKetabReader(
        inputNames: Set<String>,
        outputNames: Set<String>,
    ): Boolean = inputNames == setOf("image", "widths") &&
        outputNames.containsAll(listOf("logprobs", "lengths"))
}
