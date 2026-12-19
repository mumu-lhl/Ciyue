package org.eu.mumulhl.ciyue.screenocr

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityService.ScreenshotResult
import android.accessibilityservice.AccessibilityService.TakeScreenshotCallback
import android.content.Intent
import android.graphics.Bitmap
import android.os.Build
import android.os.SystemClock
import android.view.Display
import android.view.accessibility.AccessibilityEvent
import androidx.annotation.RequiresApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume

/**
 * Capture-only accessibility service used instead of MediaProjection.
 *
 * Android deliberately makes a MediaProjection token non-persistable: every
 * new app process (or projection stop) needs a fresh consent dialog. An
 * accessibility service with [android:canTakeScreenshot] keeps the user's
 * one-time approval in the system settings instead, so a scan does not prompt
 * again after the app is restarted.
 *
 * The service subscribes to no accessibility events and does not request
 * window content; it only takes a screenshot when the floating button is
 * tapped.
 */
@RequiresApi(Build.VERSION_CODES.R)
class ScreenOcrAccessibilityService : AccessibilityService() {
    companion object {
        // AccessibilityService.takeScreenshot rejects requests made too close
        // together. Waiting for the limit is friendlier than failing a quick
        // rescan, which the overlay's button can trigger.
        private const val MIN_CAPTURE_INTERVAL_MS = 1_000L

        @Volatile
        private var instance: ScreenOcrAccessibilityService? = null

        @Volatile
        private var lastCaptureAt = 0L

        /** Whether the system connected the service (the user enabled it). */
        val isConnected: Boolean
            get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && instance != null

        /**
         * Captures the whole default display. Returns null when the service is
         * gone, the display cannot be captured (for example a secure window),
         * or the platform predates screenshot support.
         */
        suspend fun capture(): Bitmap? {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
            var service = instance
            if (service == null) {
                // The system may still be connecting the service right after
                // a process restart; give it a moment instead of failing.
                for (attempt in 0 until 10) {
                    delay(50)
                    service = instance
                    if (service != null) break
                }
            }
            if (service == null) return null
            val elapsed = SystemClock.uptimeMillis() - lastCaptureAt
            if (elapsed in 0 until MIN_CAPTURE_INTERVAL_MS) {
                delay(MIN_CAPTURE_INTERVAL_MS - elapsed)
            }
            return service.takeScreenshotBitmap()
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        // Screenshots only: no events, so text in other apps is never read
        // through the accessibility node tree.
        serviceInfo = serviceInfo?.apply { eventTypes = 0 }
        instance = this
    }

    override fun onUnbind(intent: Intent?): Boolean {
        if (instance === this) instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) = Unit

    override fun onInterrupt() = Unit

    private suspend fun takeScreenshotBitmap(): Bitmap? =
        suspendCancellableCoroutine { continuation ->
            lastCaptureAt = SystemClock.uptimeMillis()
            try {
                takeScreenshot(
                    Display.DEFAULT_DISPLAY,
                    mainExecutor,
                    object : TakeScreenshotCallback {
                        override fun onSuccess(screenshot: ScreenshotResult) {
                            val bitmap = try {
                                val hardware = Bitmap.wrapHardwareBuffer(
                                    screenshot.hardwareBuffer,
                                    screenshot.colorSpace,
                                )
                                val copy = hardware?.copy(Bitmap.Config.ARGB_8888, false)
                                hardware?.recycle()
                                copy
                            } catch (_: Exception) {
                                null
                            } finally {
                                screenshot.hardwareBuffer.close()
                            }
                            if (continuation.isActive) continuation.resume(bitmap)
                        }

                        override fun onFailure(errorCode: Int) {
                            if (continuation.isActive) continuation.resume(null)
                        }
                    },
                )
            } catch (_: Exception) {
                if (continuation.isActive) continuation.resume(null)
            }
        }
}
