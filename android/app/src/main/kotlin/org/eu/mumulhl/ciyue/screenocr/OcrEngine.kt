package org.eu.mumulhl.ciyue.screenocr

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.graphics.Bitmap
import java.io.Closeable
import java.io.File
import java.nio.FloatBuffer
import java.nio.LongBuffer
import java.util.Locale
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Offline text recognition backed by PaddleOCR's PP-OCR models (Apache-2.0)
 * running on ONNX Runtime (MIT).
 *
 * Models come from the APK or a local Resource Store directory. Detection is shared by
 * every writing system; the recognition sessions of all enabled models run on
 * the same detected crops and the most confident line wins. This lets models
 * for different scripts work together on the same screenshot instead of
 * depending on the device language.
 *
 * [OrtSession.run] is thread-safe, but a model change closes the sessions, so
 * recognition and [close] are serialized by [lock]. The service runs
 * recognition on a background dispatcher and keeps one engine for the active
 * model set.
 */
class OcrEngine(
    models: List<ScreenOcrSettings.ActiveModel>,
    preferredScript: ScreenOcrSettings.Script? = null,
) : Closeable {
    constructor(
        modelDirectory: File,
        script: ScreenOcrSettings.Script,
    ) : this(
        listOf(
            ScreenOcrSettings.ActiveModel(
                modelDirectory,
                setOf(script.value),
            ),
        ),
        script,
    )

    private val lock = ReentrantLock()
    private val environment = OrtEnvironment.getEnvironment()
    private val preferred: String? = preferredScript
        ?.takeIf { it != ScreenOcrSettings.Script.AUTO }
        ?.value
    private val detSession: OrtSession
    private val detInputName: String
    private val recognizers: List<Recognizer>
    private var closed = false

    private class Recognizer(
        val session: OrtSession,
        val inputName: String,
        val characters: List<String>,
        val scripts: Set<String>,
    ) {
        val groupedMarks = "persian" in scripts && OcrTextScript.isK8Alphabet(characters)
        val ketab = "persian" in scripts &&
            session.inputNames == setOf("image", "widths") &&
            session.outputNames.containsAll(listOf("logprobs", "lengths"))
    }

    private data class RecognizedLine(
        val line: OcrLine,
        val locale: Locale,
    )

    init {
        require(models.isNotEmpty()) { "At least one OCR model is required" }
        val options = OrtSession.SessionOptions().apply {
            setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
            setIntraOpNumThreads(
                Runtime.getRuntime().availableProcessors().coerceIn(1, 4),
            )
        }
        var det: OrtSession? = null
        val loaded = mutableListOf<Recognizer>()
        var firstError: Throwable? = null
        try {
            for (model in models) {
                var rec: OrtSession? = null
                try {
                    if (det == null) {
                        det = createSession(
                            model.open(DETECTION_FILE),
                            options,
                        )
                    }
                    rec = createSession(
                        model.open(RECOGNITION_FILE),
                        options,
                    )
                    val characters = if (model.assets != null) {
                        val json = model.open("alphabet.json").bufferedReader().use { it.readText() }
                        val alphabet = org.json.JSONArray(json)
                        List(alphabet.length()) { alphabet.getString(it) }
                    } else {
                        readCharacters(File(model.directory, KEYS_FILE))
                    }
                    loaded += Recognizer(
                        session = rec,
                        inputName = rec.inputNames.first(),
                        characters = characters,
                        scripts = model.scripts,
                    )
                } catch (error: Throwable) {
                    runCatching { rec?.close() }
                    if (firstError == null) firstError = error
                }
            }
        } finally {
            runCatching { options.close() }
        }
        if (det == null || loaded.isEmpty()) {
            runCatching { det?.close() }
            for (recognizer in loaded) {
                runCatching { recognizer.session.close() }
            }
            throw firstError ?: IllegalStateException("No OCR model was loaded")
        }
        detSession = det
        detInputName = detSession.inputNames.first()
        recognizers = loaded
    }

    fun recognize(bitmap: Bitmap): OcrResult = lock.withLock {
        check(!closed) { "The OCR engine is closed" }
        val boxes = detect(bitmap)
        val lines = mutableListOf<OcrLine>()
        val locales = mutableListOf<Locale>()
        var attempts = 0
        var failures = 0
        var firstFailure: Exception? = null
        for (box in boxes) {
            val attempt = recognizeLine(bitmap, box)
            attempts += attempt.attempts
            failures += attempt.failures
            if (firstFailure == null) firstFailure = attempt.error
            val recognized = attempt.line ?: continue
            lines += recognized.line
            locales += recognized.locale
        }
        if (
            lines.isEmpty() &&
            attempts > 0 &&
            failures == attempts &&
            firstFailure != null
        ) {
            throw firstFailure
        }
        OcrResult(
            tokens = OcrTokenizer.tokenize(lines, locales),
            text = lines.joinToString("\n") { it.text },
            width = bitmap.width,
            height = bitmap.height,
        )
    }

    override fun close() {
        lock.withLock {
            if (closed) return
            closed = true
            for (recognizer in recognizers) {
                runCatching { recognizer.session.close() }
            }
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

    private data class LineAttempt(
        val line: RecognizedLine?,
        val attempts: Int,
        val failures: Int,
        val error: Exception?,
    )

    private fun recognizeLine(
        bitmap: Bitmap,
        box: PaddlePostprocess.Box,
    ): LineAttempt {
        val quad = box.quad
        val lineWidth = quad.width
        val lineHeight = quad.height
        if (lineWidth < 1f || lineHeight < 1f) {
            return LineAttempt(null, 0, 0, null)
        }

        val left = floor(quad.minX.toDouble()).toInt().coerceIn(0, bitmap.width)
        val top = floor(quad.minY.toDouble()).toInt().coerceIn(0, bitmap.height)
        val right = ceil(quad.maxX.toDouble()).toInt().coerceIn(0, bitmap.width)
        val bottom = ceil(quad.maxY.toDouble()).toInt().coerceIn(0, bitmap.height)
        val cropWidth = right - left
        val cropHeight = bottom - top
        if (cropWidth < 2 || cropHeight < 2) {
            return LineAttempt(null, 0, 0, null)
        }

        val cropPixels = IntArray(cropWidth * cropHeight)
        bitmap.getPixels(
            cropPixels,
            0,
            cropWidth,
            left,
            top,
            cropWidth,
            cropHeight,
        )
        val localQuad = quad.translated(-left.toFloat(), -top.toFloat())
        val targetWidth = max(
            1,
            ceil(RECOGNITION_HEIGHT * lineWidth.toDouble() / lineHeight).toInt(),
        ).coerceAtMost(RECOGNITION_MAX_WIDTH)
        val pixels = PaddlePostprocess.warpQuad(
            source = cropPixels,
            sourceWidth = cropWidth,
            sourceHeight = cropHeight,
            quad = localQuad,
            destWidth = targetWidth,
            destHeight = RECOGNITION_HEIGHT,
        )
        val area = targetWidth * RECOGNITION_HEIGHT
        if (pixels.size < area) return LineAttempt(null, 0, 0, null)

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
        val shape = longArrayOf(
            1,
            3,
            RECOGNITION_HEIGHT.toLong(),
            targetWidth.toLong(),
        )
        val lineBox = TextBox(box.left, box.top, box.right, box.bottom)

        var best: RecognizedLine? = null
        var bestConfidence = -1f
        var attempts = 0
        var failures = 0
        var firstFailure: Exception? = null
        for (recognizer in recognizers) {
            attempts++
            val recognized = try {
                decode(
                    recognizer = recognizer,
                    input = input,
                    shape = shape,
                    lineBox = lineBox,
                    quad = quad,
                    imageWidth = bitmap.width,
                    imageHeight = bitmap.height,
                )
            } catch (error: Exception) {
                failures++
                if (firstFailure == null) firstFailure = error
                null
            } ?: continue
            val confidence = recognized.first
            if (confidence > bestConfidence) {
                bestConfidence = confidence
                best = recognized.second
            }
        }
        return LineAttempt(best, attempts, failures, firstFailure)
    }

    private fun decode(
        recognizer: Recognizer,
        input: FloatArray,
        shape: LongArray,
        lineBox: TextBox,
        quad: PaddlePostprocess.Quad,
        imageWidth: Int,
        imageHeight: Int,
    ): Pair<Float, RecognizedLine>? {
        val output = if (recognizer.ketab) {
            runKetab(recognizer.session, input, shape[3].toInt())
        } else {
            run(recognizer.session, recognizer.inputName, input, shape)
        }
        if (output.shape.size < 3) return null
        val timeSteps = output.shape[1].toInt()
        val classes = output.shape[2].toInt()
        if (timeSteps <= 0 || classes <= 0) return null

        val decoded = PaddlePostprocess.decodeCtc(
            output.data,
            timeSteps,
            classes,
            recognizer.characters,
        )
        val order = OcrTextScript.readingOrder(
            decoded.map { it.text }, recognizer.scripts, recognizer.groupedMarks,
        )
        val labels = decoded.map { it.text }.toMutableList()
        // Mirrored delimiters in a visual RTL run face the other way in logical text.
        if ("persian" in recognizer.scripts && labels.any { it in mirrored }) {
            val visual = labels.joinToString("")
            if (visual.codePoints().anyMatch { Character.UnicodeScript.of(it) == Character.UnicodeScript.ARABIC }) {
                val bidi = java.text.Bidi(visual, java.text.Bidi.DIRECTION_RIGHT_TO_LEFT)
                var offset = 0
                for ((index, label) in labels.withIndex()) {
                    if (bidi.getLevelAt(offset) % 2 != 0) labels[index] = mirrored[label] ?: label
                    offset += label.length
                }
            }
        }
        val text = order.joinToString("") { labels[it] }.trim()
        if (text.isBlank() || !OcrTextScript.hasWordCharacter(text)) return null
        val confidence = decoded.map { it.confidence }.average().toFloat()
        if (confidence < MIN_CONFIDENCE) return null

        val cells = PaddlePostprocess.charQuads(quad, decoded, timeSteps)
        val elements = order
            .filter { decoded[it].text.isNotBlank() }
            .map { index ->
                val cell = cells.getOrNull(index)
                val box = cell?.let(PaddlePostprocess::bounds) ?: lineBox
                val polygon = cell?.let {
                    listOf(
                        it.topLeft,
                        it.topRight,
                        it.bottomRight,
                        it.bottomLeft,
                    ).map { point -> clampPoint(point, imageWidth, imageHeight) }
                }.orEmpty()
                OcrElement(
                    labels[index],
                    clampToImage(box, imageWidth, imageHeight),
                    polygon,
                )
            }
        val locale = OcrTextScript.localeFor(
            supportedScripts = recognizer.scripts,
            text = text,
            preferredScript = preferred,
        )
        return confidence to RecognizedLine(
            OcrLine(text = text, box = lineBox, elements = elements),
            locale,
        )
    }

    private fun clampToImage(
        box: TextBox,
        imageWidth: Int,
        imageHeight: Int,
    ): TextBox {
        val left = box.left.coerceIn(0, max(0, imageWidth - 1))
        val top = box.top.coerceIn(0, max(0, imageHeight - 1))
        val right = box.right.coerceIn(left + 1, max(left + 1, imageWidth))
        val bottom = box.bottom.coerceIn(top + 1, max(top + 1, imageHeight))
        return TextBox(left, top, right, bottom)
    }

    private fun clampPoint(
        point: PaddlePostprocess.Point,
        imageWidth: Int,
        imageHeight: Int,
    ): OcrPoint = OcrPoint(
        x = point.x.coerceIn(0f, imageWidth.toFloat()),
        y = point.y.coerceIn(0f, imageHeight.toFloat()),
    )

    // iw4p/ketab-ocr reader contract 1. Keep the original width separate
    // from the padded stride so the trailing blank columns never get boxes.
    private fun runKetab(session: OrtSession, rgb: FloatArray, width: Int): TensorOutput {
        val stride = (width + 16 + 3) / 4 * 4
        val area = width * RECOGNITION_HEIGHT
        val ink = FloatArray(stride * RECOGNITION_HEIGHT)
        for (i in 0 until area) {
            val gray = 0.299f * rgb[i] + 0.587f * rgb[area + i] + 0.114f * rgb[2 * area + i]
            ink[i / width * stride + i % width] = (1f - gray) * 0.5f
        }
        val shape = longArrayOf(1, 1, RECOGNITION_HEIGHT.toLong(), stride.toLong())
        OnnxTensor.createTensor(environment, FloatBuffer.wrap(ink), shape).use { image ->
            val widths = LongBuffer.wrap(longArrayOf(width.toLong()))
            OnnxTensor.createTensor(environment, widths, longArrayOf(1)).use { sizes ->
                session.run(mapOf("image" to image, "widths" to sizes)).use { outputs ->
                    val scores = outputs.get("logprobs").get() as OnnxTensor
                    val lengths = outputs.get("lengths").get() as OnnxTensor
                    val dims = scores.info.shape.copyOf()
                    require(dims.size == 3 && dims[0] == 1L && dims[2] > 0)
                    val steps = lengths.longBuffer.get(0)
                    require(steps in 0L..dims[1])
                    dims[1] = steps
                    val buffer = scores.floatBuffer
                    val count = Math.toIntExact(steps * dims[2])
                    val data = FloatArray(count) { kotlin.math.exp(buffer.get(it)) }
                    return TensorOutput(data, dims)
                }
            }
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
        val mirrored = mapOf(
            "(" to ")", ")" to "(", "[" to "]", "]" to "[", "{" to "}", "}" to "{",
            "«" to "»", "»" to "«", "<" to ">", ">" to "<",
        )
        const val DETECTION_FILE = "det.onnx"
        const val RECOGNITION_FILE = "rec.onnx"
        const val KEYS_FILE = "keys.txt"
        const val DETECTION_MAX_SIDE = 1024
        const val RECOGNITION_HEIGHT = 48
        const val RECOGNITION_MAX_WIDTH = 3200
        const val MIN_CONFIDENCE = 0.25f

        fun roundToMultipleOf32(value: Int): Int =
            max(32, ((value + 16) / 32) * 32)

        fun createSession(
            input: java.io.InputStream,
            options: OrtSession.SessionOptions,
        ): OrtSession {
            val bytes = input.use { it.readBytes() }
            return OrtEnvironment.getEnvironment().createSession(bytes, options)
        }

        fun readCharacters(file: File): List<String> =
            file.bufferedReader(Charsets.UTF_8).use { reader ->
                reader.readLines()
            }
    }
}
