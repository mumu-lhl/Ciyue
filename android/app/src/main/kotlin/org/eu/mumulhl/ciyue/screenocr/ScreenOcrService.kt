package org.eu.mumulhl.ciyue.screenocr

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.view.WindowManager
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import androidx.core.content.IntentCompat
import java.util.concurrent.atomic.AtomicLong
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.eu.mumulhl.ciyue.FloatingWindowActivity
import org.eu.mumulhl.ciyue.MainActivity
import org.eu.mumulhl.ciyue.R

/**
 * Persistent overlay service for on-screen OCR lookup.
 *
 * The service has two jobs:
 *  - keep the draggable bubble alive over other apps (a `specialUse`
 *    foreground service), and
 *  - own the MediaProjection, the captured frame, and the word-selection
 *    overlay once the user asks for a capture (adding the `mediaProjection`
 *    foreground-service type for that session).
 *
 * Keeping the projection alive between taps avoids asking for consent on
 * every word. Android 14 allows only one virtual display per projection, so
 * [ScreenCapture] resizes it instead of recreating it.
 */
class ScreenOcrService : Service() {
    companion object {
        const val ACTION_START = "org.eu.mumulhl.ciyue.screenocr.START"
        const val ACTION_STOP = "org.eu.mumulhl.ciyue.screenocr.STOP"
        const val ACTION_SCAN = "org.eu.mumulhl.ciyue.screenocr.SCAN"
        const val ACTION_CAPTURE = "org.eu.mumulhl.ciyue.screenocr.CAPTURE"

        const val EXTRA_RESULT_CODE = "result_code"
        const val EXTRA_RESULT_DATA = "result_data"

        private const val CHANNEL_ID = "screen_ocr"
        private const val NOTIFICATION_ID = 0x5C13

        // A capture must not freeze a lookup window into its screenshot.
        private const val CAPTURE_GATE_TIMEOUT_MS = 1_600L
        private const val CAPTURE_POLL_MS = 50L
        private const val CAPTURE_SETTLE_MS = 220L

        // A background activity start can be silently aborted by the system
        // (some EMUI builds return START_ABORTED without throwing). Wait this
        // long for the lookup window to report onStart before treating the
        // start as failed and restoring the bubble.
        private const val LOOKUP_OPEN_TIMEOUT_MS = 2_000L

        // EMUI only allows a background activity start when the calling uid
        // has a visible window. Give the window manager time to register the
        // bubble becoming visible before starting the lookup activity.
        private const val LOOKUP_START_DELAY_MS = 120L

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        private var instance: ScreenOcrService? = null

        /** Brings the button back after the dictionary popup closes. */
        fun restoreBubble() {
            // A capture in progress has already hidden the button; showing it
            // now would put it back into the screenshot being prepared.
            instance?.let { service ->
                if (service.capturing) return
                // A pinned selection overlay is still alive behind the
                // dictionary card. Bring that back instead of the button so
                // the user can pick another word from the same screenshot.
                val overlay = service.overlay
                if (overlay != null) {
                    overlay.setSuspended(false)
                    return
                }
                service.showBubble()
            }
        }

        /** Keeps the button out of the way while the dictionary popup is up. */
        fun hideBubble() {
            instance?.bubble?.setVisible(false)
        }

        /** Called by [org.eu.mumulhl.ciyue.FloatingWindowActivity] while its window is on screen. */
        fun onLookupWindowVisible(visible: Boolean) {
            instance?.let { service ->
                service.lookupGate.run {
                    if (visible) markVisible() else markHidden()
                }
                // The word overlay is drawn above activities. A pinned session
                // has to step aside while a lookup window is in front and come
                // back when it leaves, including when a warm window is resumed.
                service.overlay?.setSuspended(visible)
            }
        }

        fun start(context: Context, fromBackground: Boolean = false): Boolean {
            if (!ScreenOcrPermissions.canDrawOverlays(context)) return false
            val intent = Intent(context, ScreenOcrService::class.java).setAction(ACTION_START)
            return runCatching {
                if (fromBackground) {
                    // Only the boot receiver starts from a real background
                    // context, where a plain startService is no longer allowed.
                    ContextCompat.startForegroundService(context, intent)
                } else {
                    // The service promotes itself to foreground in
                    // onStartCommand. A foreground-service start here would
                    // make the system kill the app if the service is late
                    // (for example while the app is opening a file picker).
                    context.startService(intent)
                }
                true
            }.getOrDefault(false)
        }

        fun stop(context: Context) {
            runCatching {
                context.stopService(Intent(context, ScreenOcrService::class.java))
            }
        }

        fun startIfEnabled(context: Context, fromBackground: Boolean = false) {
            if (ScreenOcrSettings.isEnabled(context)) start(context, fromBackground)
        }

        fun captureIntent(context: Context, resultCode: Int, data: Intent): Intent =
            Intent(context, ScreenOcrService::class.java).apply {
                action = ACTION_CAPTURE
                putExtra(EXTRA_RESULT_CODE, resultCode)
                putExtra(EXTRA_RESULT_DATA, data)
            }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val projectionCallback = object : MediaProjection.Callback() {
        override fun onStop() {
            scope.launch { onProjectionStopped() }
        }
    }

    private var windowManager: WindowManager? = null
    private var bubble: FloatingBubble? = null
    private var overlay: WordOverlayWindow? = null
    private var projection: MediaProjection? = null
    private var screenCapture: ScreenCapture? = null
    private val engineMutex = Mutex()
    private val engineLock = Any()
    private val lookupGate = LookupWindowGate()

    @Volatile
    private var ocrEngine: OcrEngine? = null

    @Volatile
    private var ocrModelSignature: String? = null
    @Volatile
    private var destroyed = false
    private val recognitionGeneration = AtomicLong(0)
    private val lookupOpenAttempt = AtomicLong(0)
    private var recognitionJob: Job? = null
    private var foregroundStarted = false
    private var foregroundHasProjection = false
    private var capturing = false

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        instance = this
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            // The stop action is a user decision, not a temporary pause: clear
            // the persisted switch so the boot receiver does not bring the
            // button back.
            ScreenOcrSettings.setEnabled(this, false)
            stopSelf()
            return START_NOT_STICKY
        }

        // A sticky restart after the user turned the feature off must not
        // resurrect the bubble.
        if (intent == null && !ScreenOcrSettings.isEnabled(this)) {
            stopSelf()
            return START_NOT_STICKY
        }

        // Keep the mediaProjection type while a capture session is alive; a
        // plain start must not downgrade the service and tear the projection
        // down on Android 14.
        val wantsProjection = intent?.action == ACTION_CAPTURE || projection != null
        try {
            ensureForeground(wantsProjection)
        } catch (error: Exception) {
            toast(getString(R.string.screen_ocr_start_failed))
            stopSelf()
            return START_NOT_STICKY
        }

        if (!ScreenOcrPermissions.canDrawOverlays(this)) {
            toast(getString(R.string.screen_ocr_permission_needed))
            stopSelf()
            return START_NOT_STICKY
        }

        if (intent?.action != ACTION_CAPTURE) {
            showBubble()
        }

        when (intent?.action) {
            ACTION_CAPTURE -> {
                val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, 0)
                val data = IntentCompat.getParcelableExtra(
                    intent,
                    EXTRA_RESULT_DATA,
                    Intent::class.java,
                )
                if (resultCode != 0 && data != null) {
                    startProjection(resultCode, data)
                } else {
                    requestProjection()
                }
            }

            ACTION_SCAN -> {
                if (!canCaptureWithoutPrompt() &&
                    (projection == null || screenCapture == null)
                ) {
                    requestProjection()
                } else {
                    captureNow()
                }
            }
        }

        return START_STICKY
    }

    override fun onConfigurationChanged(newConfig: android.content.res.Configuration) {
        super.onConfigurationChanged(newConfig)
        runCatching { screenCapture?.resize() }
        bubble?.clampToScreen()
        // The frozen screenshot is in the old orientation; the next tap takes
        // a fresh one instead of leaving misaligned boxes on screen.
        if (overlay != null) dismissOverlay()
    }

    override fun onDestroy() {
        cleanupProjection(stopProjection = true)
        dismissOverlay(showBubble = false)
        lookupGate.markHidden()
        bubble?.remove()
        bubble = null
        // Cancel queued recognition before closing the engine, so a waiting
        // coroutine cannot create a new engine after this service is gone.
        scope.cancel()
        recognitionJob = null
        val engineToClose = synchronized(engineLock) {
            destroyed = true
            val current = ocrEngine
            ocrEngine = null
            ocrModelSignature = null
            current
        }
        engineToClose?.close()
        if (foregroundStarted) {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            foregroundStarted = false
            foregroundHasProjection = false
        }
        isRunning = false
        if (instance === this) instance = null
        super.onDestroy()
    }

    private fun ensureForeground(includeProjection: Boolean) {
        if (foregroundStarted && includeProjection == foregroundHasProjection) return

        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            var types = ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            if (includeProjection) {
                types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            }
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, types)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        foregroundStarted = true
        foregroundHasProjection = includeProjection
    }

    private fun showBubble() {
        // A word-selection overlay is already the active UI; a floating button
        // would only cover it.
        if (overlay != null) return
        val manager = windowManager ?: return
        val current = bubble
        if (current != null && current.isAttached()) {
            current.setVisible(true)
            return
        }
        bubble = null
        runCatching {
            FloatingBubble(this, manager) { onBubbleTapped() }.also {
                it.show()
                if (it.isAttached()) bubble = it
            }
        }
    }

    private fun onBubbleTapped() {
        if (capturing) return
        if (!canCaptureWithoutPrompt() &&
            (projection == null || screenCapture == null)
        ) {
            requestProjection()
        } else {
            captureNow()
        }
    }

    /**
     * The accessibility service, once enabled, replaces MediaProjection and
     * therefore the consent dialog that Android requires for every new
     * projection session.
     */
    private fun canCaptureWithoutPrompt(): Boolean =
        ScreenOcrPermissions.isAccessibilityCaptureEnabled(this)

    private fun requestProjection() {
        // The button is an overlay window and would sit above the consent
        // dialog, so it leaves the screen until the dialog is answered.
        bubble?.setVisible(false)
        try {
            startActivity(ScreenCaptureRequestActivity.intent(this))
        } catch (error: Exception) {
            restoreBubble()
            toast(getString(R.string.screen_ocr_permission_needed))
        }
    }

    private fun startProjection(resultCode: Int, data: Intent) {
        cleanupProjection(stopProjection = true)
        try {
            ensureForeground(true)
        } catch (error: Exception) {
            restoreBubble()
            toast(getString(R.string.screen_ocr_start_failed))
            return
        }

        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val created = try {
            manager.getMediaProjection(resultCode, data)
        } catch (error: Exception) {
            null
        }
        if (created == null) {
            ensureForeground(false)
            restoreBubble()
            toast(getString(R.string.screen_ocr_projection_denied))
            return
        }

        created.registerCallback(projectionCallback, Handler(Looper.getMainLooper()))
        projection = created
        val capture = ScreenCapture(this, created)
        try {
            capture.start()
        } catch (error: Exception) {
            capture.release()
            created.unregisterCallback(projectionCallback)
            runCatching { created.stop() }
            projection = null
            ensureForeground(false)
            restoreBubble()
            toast(getString(R.string.screen_ocr_capture_failed))
            return
        }
        screenCapture = capture
        captureNow()
    }

    private fun captureNow() {
        if (capturing) return
        val useAccessibility = canCaptureWithoutPrompt()
        val capture = screenCapture
        if (!useAccessibility && capture == null) {
            requestProjection()
            return
        }
        // A projection left over from before the accessibility service was
        // enabled keeps the screen-recording indicator on. Stop it now that
        // screenshots no longer need it.
        if (useAccessibility && projection != null) {
            cleanupProjection(stopProjection = true)
            runCatching { ensureForeground(false) }
        }

        capturing = true
        // Neither the previous selection nor the button may be in the frame.
        dismissOverlay(showBubble = false)
        bubble?.setVisible(false)
        // No frame delivered before this point may be used: it could still
        // show the windows that were just hidden.
        val hideRequestedAt = SystemClock.uptimeMillis()

        scope.launch {
            try {
                awaitCaptureReady()
                val bitmap = if (useAccessibility) {
                    ScreenOcrAccessibilityService.capture()
                } else {
                    withContext(Dispatchers.IO) {
                        capture?.capture(notBeforeMillis = hideRequestedAt)
                    }
                }
                if (bitmap == null) {
                    toast(getString(R.string.screen_ocr_capture_failed))
                    // restoreBubble() is suppressed while capturing is true;
                    // this path still has to bring the button back.
                    showBubble()
                    return@launch
                }
                if (showOverlay(bitmap)) {
                    recognize(bitmap)
                }
            } catch (error: CancellationException) {
                // The service is going away; there is no UI left to inform.
                throw error
            } catch (error: Exception) {
                toast(getString(R.string.screen_ocr_capture_failed))
                // restoreBubble() is suppressed while capturing is true.
                showBubble()
            } finally {
                capturing = false
            }
        }
    }

    /**
     * Waits until nothing this app draws can end up in the frozen screenshot.
     *
     * A visible lookup window is dismissed: the user asked to read the screen
     * behind it. An opening lookup is awaited first so the dismissal cannot
     * race the activity start. The final pause lets the compositor draw a frame
     * without the dismissed windows, because the projection only mirrors when
     * the display changes.
     */
    private suspend fun awaitCaptureReady() {
        if (lookupGate.isBlocking) {
            val deadline = SystemClock.uptimeMillis() + CAPTURE_GATE_TIMEOUT_MS
            var dismissRequested = false
            while (lookupGate.isBlocking && SystemClock.uptimeMillis() < deadline) {
                if (lookupGate.isVisible) {
                    if (!dismissRequested) {
                        dismissRequested = true
                        FloatingWindowActivity.dismissCurrent()
                    }
                } else {
                    dismissRequested = false
                }
                delay(CAPTURE_POLL_MS)
            }
        }
        // One clean frame after every window has left. This also covers the
        // short pause the bubble needs to leave the mirrored display.
        delay(CAPTURE_SETTLE_MS)
    }

    private fun showOverlay(bitmap: Bitmap): Boolean {
        val manager = windowManager
        if (manager == null) {
            bitmap.recycle()
            return false
        }
        val window = WordOverlayWindow(
            this,
            bitmap,
            object : WordOverlayWindow.Callbacks {
                override fun onSelected(tokens: List<OcrToken>) = openLookup(tokens)
                override fun onRescan() {
                    dismissOverlay(showBubble = false)
                    captureNow()
                }

                override fun onClose() = dismissOverlay()
            },
        )
        overlay = window
        return try {
            window.show(manager)
            true
        } catch (error: Exception) {
            overlay = null
            window.dismiss()
            // restoreBubble() is suppressed while capturing is true.
            showBubble()
            toast(getString(R.string.screen_ocr_capture_failed))
            false
        }
    }

    private fun recognize(bitmap: Bitmap) {
        // A rescan replaces the overlay while the previous recognition may
        // still be running; the old result must not land on the new capture.
        val target = overlay ?: return
        val generation = recognitionGeneration.incrementAndGet()
        recognitionJob?.cancel()
        val models = ScreenOcrSettings.activeModels(this)
        if (models.isEmpty()) {
            ScreenOcrSettings.requestModelStore(this)
            target.showError()
            toast(getString(R.string.screen_ocr_model_unavailable))
            return
        }
        val preferredScript = ScreenOcrSettings.script(this).takeIf {
            it != ScreenOcrSettings.Script.AUTO
        }
        val signature = ScreenOcrSettings.modelSignature(models, preferredScript)

        val job = scope.launch {
            try {
                // Model loading reads tens of megabytes and creates ONNX
                // sessions, so it runs with recognition on a worker thread.
                val result = withContext(Dispatchers.Default) {
                    engineMutex.withLock {
                        if (generation != recognitionGeneration.get()) {
                            return@withLock null
                        }
                        val engine = engineFor(
                            models,
                            preferredScript,
                            signature,
                        )
                        if (generation != recognitionGeneration.get()) {
                            return@withLock null
                        }
                        engine.recognize(bitmap)
                    }
                }
                if (result != null &&
                    generation == recognitionGeneration.get() &&
                    overlay === target
                ) {
                    target.setResult(result)
                }
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                if (generation == recognitionGeneration.get() &&
                    overlay === target
                ) {
                    target.showError()
                }
            }
        }
        recognitionJob = job
    }

    /** Caller holds [engineMutex]. */
    private fun engineFor(
        models: List<ScreenOcrSettings.ActiveModel>,
        preferredScript: ScreenOcrSettings.Script?,
        signature: String,
    ): OcrEngine {
        val cached = ocrEngine
        if (cached != null && ocrModelSignature == signature) return cached
        val replacement = OcrEngine(models, preferredScript)
        var previous: OcrEngine? = null
        synchronized(engineLock) {
            if (destroyed) {
                replacement.close()
                throw CancellationException("Screen OCR service is destroyed")
            }
            previous = ocrEngine
            if (previous != null && ocrModelSignature == signature) {
                replacement.close()
                return previous
            }
            ocrEngine = replacement
            ocrModelSignature = signature
        }
        previous?.close()
        return replacement
    }

    private fun openLookup(tokens: List<OcrToken>) {
        val text = OcrTokenizer.joinTokens(tokens)
        if (text.isBlank()) return
        val anchor = tokens.map { it.box }.reduceOrNull { left, right -> left.union(right) }
        // The card is drawn over the scanned screen; the window uses this
        // bitmap as an opaque background so dragging the card cannot leave a
        // frozen copy of it behind.
        val current = overlay
        val backdrop = current?.screenshot
        val keepOverlay = current?.isPinned == true
        // The dictionary window is about to exist; a scan started in this
        // window must wait for it (and dismiss it) instead of freezing it into
        // the screenshot.
        lookupGate.markOpening()
        if (keepOverlay) {
            // The overlay window draws above activities, so hide it while the
            // card is open. Its tokens stay loaded for the next selection.
            current?.setSuspended(true)
        } else {
            // The button would sit above the popup Activity, so it stays
            // hidden until the popup goes away and calls restoreBubble().
            dismissOverlay(showBubble = false)
        }
        val attempt = lookupOpenAttempt.incrementAndGet()
        // The capture hid the bubble; show it again so this uid owns a visible
        // window while the lookup activity starts (some OEM builds, EMUI
        // included, abort background activity starts otherwise). The lookup
        // window hides it again in onStart.
        bubble?.setVisible(true)
        val startDelay = if (bubble?.isAttached() == true) LOOKUP_START_DELAY_MS else 0L
        // Start the activity only after the overlay window has been hidden
        // (or removed). `removeView` unregisters the window synchronously;
        // posting defers the start to the next main-loop turn, so the
        // dictionary can never open on top of the overlay's frozen bitmap.
        Handler(Looper.getMainLooper()).postDelayed({
            try {
                DictionaryPopup.show(this, text, anchor, backdrop)
            } catch (error: Exception) {
                FloatingWindowActivity.setOcrBackdrop(null)
                lookupGate.markOpenFailed()
                if (overlay != null) bubble?.setVisible(false)
                restoreBubble()
                toast(getString(R.string.screen_ocr_error))
                return@postDelayed
            }
            Handler(Looper.getMainLooper()).postDelayed({
                if (attempt == lookupOpenAttempt.get() &&
                    lookupGate.state == LookupWindowGate.State.OPENING
                ) {
                    // No window reported onStart. Keep the backdrop: a slow
                    // launch may still create the activity and would otherwise
                    // fall back to a black background. A later lookup replaces
                    // it through setOcrBackdrop.
                    lookupGate.markOpenFailed()
                    if (overlay != null) bubble?.setVisible(false)
                    restoreBubble()
                    toast(getString(R.string.screen_ocr_error))
                }
            }, LOOKUP_OPEN_TIMEOUT_MS)
        }, startDelay)
    }

    private fun dismissOverlay(showBubble: Boolean = true) {
        overlay?.dismiss()
        overlay = null
        if (showBubble) restoreBubble()
    }

    private suspend fun onProjectionStopped() {
        screenCapture?.release()
        screenCapture = null
        projection?.let { runCatching { it.unregisterCallback(projectionCallback) } }
        projection = null
        runCatching { ensureForeground(false) }
        if (overlay == null) restoreBubble()
    }

    private fun cleanupProjection(stopProjection: Boolean) {
        screenCapture?.release()
        screenCapture = null
        val current = projection
        projection = null
        if (current != null) {
            runCatching { current.unregisterCallback(projectionCallback) }
            if (stopProjection) runCatching { current.stop() }
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                getString(R.string.screen_ocr_notification_channel),
                NotificationManager.IMPORTANCE_LOW,
            ),
        )
    }

    private fun buildNotification() = NotificationCompat.Builder(this, CHANNEL_ID)
        .setContentTitle(getString(R.string.screen_ocr_notification_title))
        .setContentText(getString(R.string.screen_ocr_notification_text))
        .setSmallIcon(R.drawable.ic_search)
        .setContentIntent(openAppIntent())
        .setOngoing(true)
        .setCategory(NotificationCompat.CATEGORY_SERVICE)
        .addAction(
            R.drawable.ic_search,
            getString(R.string.screen_ocr_rescan),
            scanIntent(),
        )
        .addAction(
            R.drawable.ic_search,
            getString(R.string.screen_ocr_stop),
            stopIntent(),
        )
        .build()

    private fun openAppIntent(): PendingIntent =
        PendingIntent.getActivity(
            this,
            1,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    private fun scanIntent(): PendingIntent =
        PendingIntent.getService(
            this,
            2,
            Intent(this, ScreenOcrService::class.java).setAction(ACTION_SCAN),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    private fun stopIntent(): PendingIntent =
        PendingIntent.getService(
            this,
            3,
            Intent(this, ScreenOcrService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    private fun toast(message: String) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
    }
}
