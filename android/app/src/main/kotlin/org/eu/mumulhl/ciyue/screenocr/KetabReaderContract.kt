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
     * rather than by filename or bundled assets, so a store-installed model
     * uses runKetab.
     */
    fun isKetabReader(
        scripts: Set<String>,
        inputNames: Set<String>,
        outputNames: Set<String>,
    ): Boolean = "persian" in scripts &&
        inputNames == setOf("image", "widths") &&
        outputNames.containsAll(listOf("logprobs", "lengths"))
}
