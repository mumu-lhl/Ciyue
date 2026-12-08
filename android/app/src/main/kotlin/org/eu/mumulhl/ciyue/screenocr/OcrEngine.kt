package org.eu.mumulhl.ciyue.screenocr

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.graphics.Bitmap
import java.io.Closeable
import java.io.File
import java.nio.FloatBuffer
import java.util.Locale
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Offline text recognition backed by PaddleOCR's PP-OCR models (Apache-2.0)
 * running on ONNX Runtime (MIT).
 *
 * The models are downloaded from the Resource Store and live in a directory
 * with `det.onnx`, `rec.onnx`, and `keys.txt`, so recognition works without a
 * network at capture time and the APK stays small. Detection is shared by
 * every writing system; only the recognition model changes with the selected
 * model and [ScreenOcrSettings.Script].
 *
 * [OrtSession.run] is thread-safe, but a model change closes the sessions, so
 * recognition and [close] are serialized by [lock]. The service runs
 * recognition on a background dispatcher and keeps one engine per model.
 */
class OcrEngine(
    private val modelDirectory: File,
    script: ScreenOcrSettings.Script,
) : Closeable {
    private val lock = ReentrantLock()
    private val environment = OrtEnvironment.getEnvironment()
    private val locale: Locale = script.locale()
    private val detSession: OrtSession
    private val recSession: OrtSession
    private val detInputName: String
    private val recInputName: String
    private val characters: List<String>
    private var closed = false

    init {
        val options = OrtSession.SessionOptions().apply {
            setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
            setIntraOpNumThreads(
                Runtime.getRuntime().availableProcessors().coerceIn(1, 4),
            )
        }
        var det: OrtSession? = null
        var rec: OrtSession? = null
        var keys: List<String>? = null
        try {
            det = createSession(File(modelDirectory, DETECTION_FILE), options)
            rec = createSession(File(modelDirectory, RECOGNITION_FILE), options)
            keys = readCharacters(File(modelDirectory, KEYS_FILE))
        } catch (error: Throwable) {
            runCatching { rec?.close() }
            runCatching { det?.close() }
            throw error
        } finally {
            runCatching { options.close() }
        }
        detSession = checkNotNull(det) { "Detection session was not created" }
        recSession = checkNotNull(rec) { "Recognition session was not created" }
        detInputName = detSession.inputNames.first()
        recInputName = recSession.inputNames.first()
        characters = checkNotNull(keys) { "The OCR character list was not read" }
    }

    fun recognize(bitmap: Bitmap): OcrResult = lock.withLock {
        check(!closed) { "The OCR engine is closed" }
        val boxes = detect(bitmap)
        val lines = boxes.mapNotNull { box -> recognizeLine(bitmap, box) }
        OcrResult(
            tokens = OcrTokenizer.tokenize(lines, locale),
            width = bitmap.width,
            height = bitmap.height,
        )
    }

    override fun close() {
        lock.withLock {
            if (closed) return
            closed = true
            runCatching { recSession.close() }
            runCatching { detSession.close() }
        }
    }

    private fun detect(bitmap: Bitmap): List<PaddlePostprocess.Box> {
        val longestSide = max(bitmap.width, bitmap.height)
        val scale = min(1.0, DETECTION_MAX_SIDE / longestSide.toDouble())
        val width = roundToMultipleOf32((bitmap.width * scale).roundToInt())
        val height = roundToMultipleOf32((bitmap.height * scale).roundToInt())
        val resized = if (width == bitmap.width && height == bitmap.height) {
            bitmap
        } else {
            Bitmap.createScaledBitmap(bitmap, width, height, true)
        }

        return try {
            val pixels = IntArray(width * height)
            resized.getPixels(pixels, 0, width, 0, 0, width, height)
            val area = width * height
            val input = FloatArray(3 * area)
            for (index in 0 until area) {
                val pixel = pixels[index]
                val red = (pixel shr 16) and 0xFF
                val green = (pixel shr 8) and 0xFF
                val blue = pixel and 0xFF
                // The detector is trained on BGR input with ImageNet statistics.
                input[index] = (blue / 255f - 0.485f) / 0.229f
                input[area + index] = (green / 255f - 0.456f) / 0.224f
                input[2 * area + index] = (red / 255f - 0.406f) / 0.225f
            }

            val output = run(
                detSession,
                detInputName,
                input,
                longArrayOf(1, 3, height.toLong(), width.toLong()),
            )
            if (output.shape.size < 4) return emptyList()
            val outputHeight = output.shape[2].toInt()
            val outputWidth = output.shape[3].toInt()
            if (outputHeight <= 0 || outputWidth <= 0) return emptyList()
            PaddlePostprocess.detectBoxes(
                probabilities = output.data,
                width = outputWidth,
                height = outputHeight,
                originalWidth = bitmap.width,
                originalHeight = bitmap.height,
            )
        } finally {
            if (resized !== bitmap) resized.recycle()
        }
    }

    private fun recognizeLine(
        bitmap: Bitmap,
        box: PaddlePostprocess.Box,
    ): OcrLine? {
        val left = box.left.coerceIn(0, bitmap.width - 1)
        val top = box.top.coerceIn(0, bitmap.height - 1)
        val right = box.right.coerceIn(left + 1, bitmap.width)
        val bottom = box.bottom.coerceIn(top + 1, bitmap.height)
        val cropWidth = right - left
        val cropHeight = bottom - top
        if (cropWidth < 2 || cropHeight < 2) return null

        val crop = Bitmap.createBitmap(bitmap, left, top, cropWidth, cropHeight)
        var scaled: Bitmap? = null
        return try {
            val targetWidth = max(
                1,
                ceil(RECOGNITION_HEIGHT * cropWidth.toDouble() / cropHeight).toInt(),
            ).coerceAtMost(RECOGNITION_MAX_WIDTH)
            val scaledBitmap = if (targetWidth == cropWidth && cropHeight == RECOGNITION_HEIGHT) {
                crop
            } else {
                Bitmap.createScaledBitmap(crop, targetWidth, RECOGNITION_HEIGHT, true)
            }
            scaled = scaledBitmap

            val area = targetWidth * RECOGNITION_HEIGHT
            val pixels = IntArray(area)
            scaledBitmap.getPixels(
                pixels,
                0,
                targetWidth,
                0,
                0,
                targetWidth,
                RECOGNITION_HEIGHT,
            )
            val input = FloatArray(3 * area)
            for (index in 0 until area) {
                val pixel = pixels[index]
                val red = (pixel shr 16) and 0xFF
                val green = (pixel shr 8) and 0xFF
                val blue = pixel and 0xFF
                // The recognizer takes RGB in [-1, 1].
                input[index] = red / 127.5f - 1f
                input[area + index] = green / 127.5f - 1f
                input[2 * area + index] = blue / 127.5f - 1f
            }

            val output = run(
                recSession,
                recInputName,
                input,
                longArrayOf(1, 3, RECOGNITION_HEIGHT.toLong(), targetWidth.toLong()),
            )
            if (output.shape.size < 3) return null
            val timeSteps = output.shape[1].toInt()
            val classes = output.shape[2].toInt()
            if (timeSteps <= 0 || classes <= 0) return null

            val decoded = PaddlePostprocess.decodeCtc(
                output.data,
                timeSteps,
                classes,
                characters,
            )
            val text = PaddlePostprocess.lineText(decoded)
            if (text.isBlank()) return null
            val confidence = decoded.map { it.confidence }.average().toFloat()
            if (confidence < MIN_CONFIDENCE) return null

            val lineBox = TextBox(left, top, right, bottom)
            val boxes = PaddlePostprocess.charBoxes(lineBox, decoded, timeSteps)
            val elements = decoded.indices
                .filter { decoded[it].text.isNotBlank() }
                .map { OcrElement(decoded[it].text, boxes[it]) }
            OcrLine(text = text, box = lineBox, elements = elements)
        } finally {
            if (scaled != null && scaled !== crop) scaled.recycle()
            crop.recycle()
        }
    }

    private fun run(
        session: OrtSession,
        inputName: String,
        values: FloatArray,
        shape: LongArray,
    ): TensorOutput {
        OnnxTensor.createTensor(environment, FloatBuffer.wrap(values), shape).use { tensor ->
            session.run(mapOf(inputName to tensor)).use { result ->
                val value = result.get(0) as? OnnxTensor
                    ?: error("The OCR model returned no tensor")
                val shape = value.info.shape
                val buffer = value.floatBuffer.duplicate()
                buffer.rewind()
                val data = FloatArray(buffer.remaining())
                buffer.get(data)
                return TensorOutput(data, shape)
            }
        }
    }

    private data class TensorOutput(val data: FloatArray, val shape: LongArray)

    private companion object {
        const val DETECTION_FILE = "det.onnx"
        const val RECOGNITION_FILE = "rec.onnx"
        const val KEYS_FILE = "keys.txt"
        const val DETECTION_MAX_SIDE = 960
        const val RECOGNITION_HEIGHT = 48
        const val RECOGNITION_MAX_WIDTH = 3200
        const val MIN_CONFIDENCE = 0.25f

        fun roundToMultipleOf32(value: Int): Int =
            max(32, ((value + 16) / 32) * 32)

        fun createSession(
            file: File,
            options: OrtSession.SessionOptions,
        ): OrtSession {
            val bytes = file.readBytes()
            return OrtEnvironment.getEnvironment().createSession(bytes, options)
        }

        fun readCharacters(file: File): List<String> =
            file.bufferedReader(Charsets.UTF_8).use { reader ->
                reader.readLines()
            }
    }
}
