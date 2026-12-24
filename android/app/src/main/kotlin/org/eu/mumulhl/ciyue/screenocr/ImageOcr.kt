package org.eu.mumulhl.ciyue.screenocr

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors
import kotlin.math.max

/**
 * Recognizes text in a picture picked or taken by the user with the same
 * offline PP-OCR engine used by the on-screen OCR flow.
 *
 * The screen flow feeds [OcrEngine] a captured frame; this entry point feeds it
 * an arbitrary image file, so detection, recognition, tokenizing and model
 * selection stay shared. The picture is normalized before recognition (EXIF
 * rotation applied and oversized images downsampled) and a JPEG copy of
 * exactly the bitmap that was recognized is written to the cache, so the
 * Flutter page can draw the word boxes over it without decoding or rotating
 * the original again.
 */
object ImageOcr {
    private const val MAX_SIDE = 2560
    private const val PREVIEW_DIR = "image_ocr"
    private const val PREVIEW_QUALITY = 90

    private val worker = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var engine: OcrEngine? = null
    private var engineSignature: String? = null

    sealed interface Outcome {
        data class Success(
            val previewPath: String,
            val width: Int,
            val height: Int,
            val text: String,
            val tokens: List<OcrToken>,
        ) : Outcome {
            fun toChannelMap(): Map<String, Any> = mapOf(
                "previewPath" to previewPath,
                "width" to width,
                "height" to height,
                "text" to text,
                "tokens" to tokens.map { token ->
                    mapOf(
                        "text" to token.text,
                        "left" to token.box.left,
                        "top" to token.box.top,
                        "right" to token.box.right,
                        "bottom" to token.box.bottom,
                        "polygon" to token.polygon.map { point ->
                            listOf(point.x.toDouble(), point.y.toDouble())
                        },
                        "lineIndex" to token.lineIndex,
                        "order" to token.order,
                        "hasWhitespaceBefore" to token.hasWhitespaceBefore,
                    )
                },
            )
        }

        data class Failure(
            val code: String,
            val message: String? = null,
        ) : Outcome
    }

    /**
     * Runs off the main thread and calls [onResult] on the main thread.
     * [rotationDegrees] is applied clockwise on top of the picture's EXIF
     * orientation, after the user corrects a sideways or upside-down photo.
     */
    fun recognize(
        context: Context,
        path: String,
        rotationDegrees: Int = 0,
        onResult: (Outcome) -> Unit,
    ) {
        val appContext = context.applicationContext
        worker.execute {
            val outcome = runCatching {
                recognizeBlocking(appContext, path, rotationDegrees)
            }.getOrElse { error ->
                Outcome.Failure("recognize_failed", error.message)
            }
            mainHandler.post { onResult(outcome) }
        }
    }

    private fun recognizeBlocking(
        context: Context,
        path: String,
        rotationDegrees: Int,
    ): Outcome {
        val models = ScreenOcrSettings.activeModels(context)
        if (models.isEmpty()) return Outcome.Failure("no_model")
        val file = File(path)
        if (!file.isFile) return Outcome.Failure("decode_failed")
        val bitmap = decodeOriented(file, rotationDegrees)
            ?: return Outcome.Failure("decode_failed")
        val preview = writePreview(context, bitmap)
        if (preview == null) {
            bitmap.recycle()
            return Outcome.Failure("preview_failed")
        }
        return try {
            val preferredScript = ScreenOcrSettings.script(context)
                .takeIf { it != ScreenOcrSettings.Script.AUTO }
            val ocr = engineFor(
                models = models,
                preferredScript = preferredScript,
                signature = ScreenOcrSettings.modelSignature(models, preferredScript),
            )
            val result = ocr.recognize(bitmap)
            Outcome.Success(
                previewPath = preview,
                width = bitmap.width,
                height = bitmap.height,
                text = result.text,
                tokens = result.tokens,
            )
        } catch (error: Exception) {
            // Dart only receives the preview path on success, so a failed
            // request has to clean up its own cache file.
            runCatching { File(preview).delete() }
            Outcome.Failure("recognize_failed", error.message)
        } finally {
            bitmap.recycle()
        }
    }

    /** Caller runs on the single [worker] thread. */
    private fun engineFor(
        models: List<ScreenOcrSettings.ActiveModel>,
        preferredScript: ScreenOcrSettings.Script?,
        signature: String,
    ): OcrEngine {
        val cached = engine
        if (cached != null && engineSignature == signature) return cached
        val replacement = OcrEngine(models, preferredScript)
        val previous = engine
        engine = replacement
        engineSignature = signature
        previous?.close()
        return replacement
    }

    private fun decodeOriented(file: File, rotationDegrees: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val options = BitmapFactory.Options().apply {
            inSampleSize = sampleSizeFor(bounds.outWidth, bounds.outHeight)
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val decoded = BitmapFactory.decodeFile(file.path, options) ?: return null
        val exif = orientationMatrix(readOrientation(file.path))
        val rotation = ((rotationDegrees % 360) + 360) % 360
        val matrix = when {
            rotation == 0 -> exif
            exif == null -> Matrix().apply { setRotate(rotation.toFloat()) }
            else -> Matrix(exif).apply { postRotate(rotation.toFloat()) }
        } ?: return decoded
        return try {
            val rotated = Bitmap.createBitmap(
                decoded,
                0,
                0,
                decoded.width,
                decoded.height,
                matrix,
                true,
            )
            if (rotated !== decoded) decoded.recycle()
            rotated
        } catch (error: Exception) {
            decoded
        }
    }

    private fun sampleSizeFor(width: Int, height: Int): Int {
        var sample = 1
        while (max(width, height) / sample > MAX_SIDE) sample *= 2
        return sample
    }

    @Suppress("DEPRECATION")
    private fun readOrientation(path: String): Int = runCatching {
        ExifInterface(path).getAttributeInt(
            ExifInterface.TAG_ORIENTATION,
            ExifInterface.ORIENTATION_NORMAL,
        )
    }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)

    private fun orientationMatrix(orientation: Int): Matrix? = when (orientation) {
        ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> Matrix().apply { setScale(-1f, 1f) }
        ExifInterface.ORIENTATION_ROTATE_180 -> Matrix().apply { setRotate(180f) }
        ExifInterface.ORIENTATION_FLIP_VERTICAL -> Matrix().apply { setScale(1f, -1f) }
        ExifInterface.ORIENTATION_TRANSPOSE -> Matrix().apply {
            setRotate(90f)
            postScale(-1f, 1f)
        }
        ExifInterface.ORIENTATION_ROTATE_90 -> Matrix().apply { setRotate(90f) }
        ExifInterface.ORIENTATION_TRANSVERSE -> Matrix().apply {
            setRotate(270f)
            postScale(-1f, 1f)
        }
        ExifInterface.ORIENTATION_ROTATE_270 -> Matrix().apply { setRotate(270f) }
        else -> null
    }

    /**
     * Writes the recognized bitmap for the result page. Only the newest preview
     * is kept: each result replaces the previous one.
     */
    private fun writePreview(context: Context, bitmap: Bitmap): String? {
        val directory = File(context.cacheDir, PREVIEW_DIR)
        if (!directory.exists() && !directory.mkdirs()) return null
        val preview = File(directory, "preview_${System.currentTimeMillis()}.jpg")
        val written = runCatching {
            FileOutputStream(preview).use { stream ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, PREVIEW_QUALITY, stream)
            }
        }.getOrDefault(false)
        if (!written) {
            runCatching { preview.delete() }
            return null
        }
        directory.listFiles()?.forEach { file ->
            if (file.absolutePath != preview.absolutePath) {
                runCatching { file.delete() }
            }
        }
        return preview.absolutePath
    }
}
