package org.eu.mumulhl.ciyue.screenocr

import android.content.Context
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.util.DisplayMetrics
import android.view.WindowManager
import androidx.core.graphics.createBitmap

/**
 * Owns the MediaProjection virtual display and turns its frames into bitmaps.
 *
 * A projection can create only one virtual display on Android 14+, so the
 * display is kept alive for the whole projection session and resized in place.
 * The reader is never replaced between captures: swapping the virtual
 * display's surface while the compositor is drawing can hand back a torn frame
 * (a band of the previous composition), which is visible in the frozen OCR
 * screenshot. Instead the same reader is drained continuously; a capture waits
 * for a frame composed at or after the moment it started hiding its own
 * windows, then copies it.
 *
 * Waiting for a new frame is safe because the caller hides its own windows
 * before capturing, which is itself a screen change. If no qualifying frame
 * arrives before the timeout, the capture fails instead of returning a stale
 * frame that may still contain the hidden overlay.
 */
class ScreenCapture(
    context: Context,
    private val projection: MediaProjection,
) {
    private data class Metrics(val width: Int, val height: Int, val dpi: Int)

    private val appContext = context.applicationContext
    private val thread = HandlerThread("ciyue-screen-ocr").apply { start() }
    private val handler = Handler(thread.looper)
    private val lock = Object()

    // Read from the capture (IO) and reader threads, written on the main
    // thread by resize/release.
    @Volatile
    private var reader: ImageReader? = null
    private var display: VirtualDisplay? = null
    @Volatile
    private var released = false

    // The most recently composed frame, kept open instead of being copied:
    // converting every mirrored frame would allocate a full-screen bitmap per
    // frame while the user scrolls. The frame's delivery time lets a capture
    // require one composed after the caller hid its own windows, instead of
    // reusing one that still shows them.
    private var heldImage: Image? = null
    private var heldAt = 0L

    fun start() {
        createDisplay(metrics())
    }

    /** Rebuilds the reader after a rotation or a display-size change. */
    fun resize() {
        if (released) return
        handler.post {
            if (released) return@post
            val metrics = metrics()
            val current = reader
            if (current != null &&
                current.width == metrics.width &&
                current.height == metrics.height
            ) {
                return@post
            }
            runCatching { createDisplay(metrics) }
        }
    }

    /**
     * Returns a frame composed at or after [notBeforeMillis] (a
     * `SystemClock.uptimeMillis()` value). This is how the caller excludes its
     * own overlay: it passes the moment it started hiding the overlay, then
     * waits out a short settle delay, so the composed frame no longer contains
     * it. Returns null on timeout, which is what a protected (FLAG_SECURE)
     * screen or a stopped projection produces.
     */
    fun capture(notBeforeMillis: Long = 0L, timeoutMillis: Long = 3000): Bitmap? {
        if (released) return null
        val deadline = SystemClock.uptimeMillis() + timeoutMillis
        synchronized(lock) {
            while (!released && (heldImage == null || heldAt < notBeforeMillis)) {
                val remaining = deadline - SystemClock.uptimeMillis()
                if (remaining <= 0) break
                lock.wait(remaining)
            }
            if (released) return null
            val image = heldImage ?: return null
            if (heldAt < notBeforeMillis) return null
            return runCatching { image.toBitmap() }.getOrNull()
        }
    }

    fun release() {
        if (released) return
        released = true
        synchronized(lock) {
            heldImage?.let { runCatching { it.close() } }
            heldImage = null
            lock.notifyAll()
        }
        // The display and reader belong to the handler thread; quitSafely
        // still runs the cleanup that was posted before it.
        handler.post { releaseResources() }
        thread.quitSafely()
    }

    private fun releaseResources() {
        display?.let { runCatching { it.release() } }
        display = null
        reader?.setOnImageAvailableListener(null, null)
        reader?.let { runCatching { it.close() } }
        reader = null
        synchronized(lock) {
            heldImage?.let { runCatching { it.close() } }
            heldImage = null
            heldAt = 0L
        }
    }

    private fun createDisplay(metrics: Metrics) {
        if (released) return
        val oldReader = reader
        val newReader = ImageReader.newInstance(
            metrics.width,
            metrics.height,
            PixelFormat.RGBA_8888,
            // One frame is held for capture; the extra buffers keep the
            // producer from stalling while that frame is being converted.
            4,
        ).apply {
            setOnImageAvailableListener({ source -> onImageAvailable(source) }, handler)
        }
        reader = newReader

        try {
            if (display == null) {
                val created = projection.createVirtualDisplay(
                    "ciyue-screen-ocr",
                    metrics.width,
                    metrics.height,
                    metrics.dpi,
                    DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                    newReader.surface,
                    null,
                    handler,
                )
                if (created == null) {
                    throw IllegalStateException("Could not create the virtual display")
                }
                display = created
            } else {
                // Resize first, then attach the new surface so the first frame
                // on it is already at the new size.
                display?.resize(metrics.width, metrics.height, metrics.dpi)
                display?.setSurface(newReader.surface)
            }
        } catch (error: Exception) {
            newReader.setOnImageAvailableListener(null, null)
            newReader.close()
            reader = oldReader
            throw error
        }

        oldReader?.setOnImageAvailableListener(null, null)
        if (oldReader != null) {
            // A resized display must not hand the old geometry (or a buffer
            // owned by the old reader) to a capture in flight.
            synchronized(lock) {
                heldImage?.let { runCatching { it.close() } }
                heldImage = null
                heldAt = 0L
                runCatching { oldReader.close() }
            }
        }
    }

    private fun onImageAvailable(source: ImageReader) {
        // A resize swaps the reader; a frame from the old one would carry the
        // previous orientation and would be painted under the new overlay.
        if (source !== reader) return
        val image = runCatching { source.acquireLatestImage() }.getOrNull() ?: return
        synchronized(lock) {
            if (released || source !== reader) {
                image.close()
                return
            }
            // Keep the newest frame and release the previous one. The capture
            // path converts it only when a bitmap is actually requested.
            heldImage?.let { runCatching { it.close() } }
            heldImage = image
            heldAt = SystemClock.uptimeMillis()
            lock.notifyAll()
        }
    }

    private fun metrics(): Metrics {
        val windowManager = appContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val dpi = appContext.resources.displayMetrics.densityDpi
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = windowManager.maximumWindowMetrics.bounds
            return Metrics(bounds.width(), bounds.height(), dpi)
        }

        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        windowManager.defaultDisplay.getRealMetrics(metrics)
        return Metrics(metrics.widthPixels, metrics.heightPixels, metrics.densityDpi)
    }
}

private fun Image.toBitmap(): Bitmap {
    val plane = planes[0]
    val buffer = plane.buffer
    val pixelStride = plane.pixelStride
    val rowStride = plane.rowStride
    val rowPadding = rowStride - pixelStride * width
    val paddedWidth = width + rowPadding / pixelStride

    val padded = createBitmap(paddedWidth, height)
    buffer.rewind()
    padded.copyPixelsFromBuffer(buffer)

    if (paddedWidth == width) return padded
    val cropped = Bitmap.createBitmap(padded, 0, 0, width, height)
    padded.recycle()
    return cropped
}
