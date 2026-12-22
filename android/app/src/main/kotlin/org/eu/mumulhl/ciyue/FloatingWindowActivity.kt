package org.eu.mumulhl.ciyue

import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.ColorDrawable
import android.media.ImageReader
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.View
import android.view.ViewTreeObserver
import android.view.WindowInsets
import android.view.WindowManager
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterSurfaceView
import io.flutter.embedding.android.FlutterTextureView
import io.flutter.embedding.android.FlutterView
import org.eu.mumulhl.ciyue.screenocr.DictionaryPopup
import org.eu.mumulhl.ciyue.screenocr.ScreenOcrService
import java.lang.ref.WeakReference

class FloatingWindowActivity : FlutterActivity() {
    companion object {
        private var activityReference: WeakReference<FloatingWindowActivity>? = null
        private var secureFlag = false
        private var ocrBackdrop: Bitmap? = null

        fun current(): FloatingWindowActivity? = activityReference?.get()

        fun setSecureFlag(secure: Boolean) {
            secureFlag = secure
            activityReference?.get()?.let { activity ->
                activity.runOnUiThread { activity.applySecureFlag() }
            }
        }

        /**
         * Provides the screenshot the OCR overlay was showing to the window
         * that is about to open.
         *
         * The Activity window is full-screen and the Flutter view is
         * transparent outside the card, so the system does not clear the whole
         * window between frames. Dragging or resizing the card then leaves a
         * frozen copy of its previous position. An opaque window background
         * makes every frame overwrite the window; using the scan screenshot
         * keeps the screen the user was reading visible behind the card.
         */
        fun setOcrBackdrop(backdrop: Bitmap?) {
            ocrBackdrop = backdrop
        }

        fun dismissCurrent() {
            activityReference?.get()?.let { activity ->
                activity.runOnUiThread { activity.dismiss() }
            }
        }
    }

    private var releaseEngineOnDestroy = false
    private var mode = FloatingWindowSettings.Mode.TRANSPARENT

    private var flutterView: FlutterView? = null
    private var legacyRenderSurface: View? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private var attachedImageReader: ImageReader? = null

    /**
     * A new Flutter frame is ready for the [io.flutter.embedding.android.FlutterImageView].
     *
     * The image view draws a bitmap that is transparent around the card. If
     * Android only redraws the card's new bounds, the pixels it moved away
     * from keep the previous frames — the card leaves a stack of copies
     * behind while it is dragged. Marking the whole window dirty makes the
     * compositor clear those pixels before drawing the new frame.
     *
     * The image is not acquired here; the engine acquires it on its own.
     */
    private val imageAvailableListener = ImageReader.OnImageAvailableListener {
        window.decorView.invalidate()
    }

    private val renderSurfaceSync = ViewTreeObserver.OnPreDrawListener {
        syncOcrRenderSurface()
        true
    }

    // Tell FlutterActivity that the engine is cached and owned by the engine
    // holder. This prevents the Activity from treating it as a new engine on
    // every floating-window invocation.
    override fun getCachedEngineId(): String? = FloatingWindowEngine.ENGINE_ID

    // Transparent Flutter activities must use a TextureView. Returning only a
    // transparent composition mode leaves Flutter in the opaque SurfaceView
    // render mode, whose cached surface can stop presenting new frames after
    // this task is hidden and restored.
    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    private fun applySecureFlag() {
        if (secureFlag) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun readConfiguration(intent: Intent?) {
        mode = FloatingWindowSettings.Mode.parse(
            intent?.getStringExtra(FloatingWindowSettings.EXTRA_MODE),
        )
    }

    private fun readAnchor(intent: Intent?): List<Int>? =
        intent?.getIntArrayExtra(DictionaryPopup.EXTRA_ANCHOR)
            ?.takeIf { it.size == 4 }
            ?.toList()

    /**
     * The area this window may occupy, in pixels.
     *
     * `maximumWindowMetrics` describes the area a task may use, so a split
     * screen or a free-form task reports the task rather than the whole
     * display. Its insets describe the system bars, and a window reaching
     * under them leaves a strip the Flutter view cannot paint (issue #905),
     * so they are subtracted here.
     */
    private fun usable(m: WindowManager): Rect {
        val b = m.maximumWindowMetrics
        val r = Rect(b.bounds)
        val i = b.windowInsets.getInsets(WindowInsets.Type.systemBars())
        r.inset(i.left, i.top, i.right, i.bottom)
        return r
    }

    @Suppress("DEPRECATION")
    private fun displayArea(): Rect {
        val manager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) return usable(manager)
        val metrics = DisplayMetrics()
        manager.defaultDisplay.getRealMetrics(metrics)
        return Rect(0, 0, metrics.widthPixels, metrics.heightPixels)
    }

    /**
     * Give the window its final size as soon as it is created.
     *
     * The Activity uses a dialog-style theme (like the ColorDict popups
     * readers expect), so Window.setLayout/setGravity fully control the
     * window. Resizing a full-screen translucent Activity after the fact
     * leaves the old full-screen surface behind in Waydroid, which shows up
     * as a black rectangle above the popup.
     *
     * In the half-screen mode the reader tells us where the selected word is
     * through the ColorDict extras; Dart fills the whole window, so there are
     * no transparent pixels left either.
     */
    private fun applyWindowLayout() {
        if (mode != FloatingWindowSettings.Mode.HALF) {
            window.setLayout(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
            )
            window.setGravity(Gravity.TOP or Gravity.START)
            return
        }

        val geometry = ColorDict.geometry(
            intent,
            FloatingWindowSettings.DEFAULT_GRAVITY,
        )

        val area = displayArea()
        val displayWidth = area.width()
        val displayHeight = area.height()

        // The reader proposes a popup; the user's panel fraction is an upper
        // bound so a reader that requests a full-width popup cannot cover more
        // than the preferred size (issue #857). A smaller reader request is
        // kept as-is. A missing width means the reader wanted the full width,
        // which is also capped here.
        val cap = FloatingWindowSettings.readPanelFraction(this)
        val maxWidth = (displayWidth * cap.width).toInt()
        val maxHeight = (displayHeight * cap.height).toInt()

        val readerWidth = geometry.width ?: displayWidth
        val width = readerWidth.coerceAtMost(maxWidth).coerceAtMost(displayWidth)

        // The reader's height is the room between the selected word and that
        // edge of the display, so it doubles as the band the popup may use. A
        // reader that sends no height, or no geometry at all, gets half the
        // screen, which is what it used to get.
        val bandHeight = (geometry.height ?: (displayHeight / 2))
            .coerceIn(1, displayHeight)
        val bandTop =
            if (geometry.gravity == Gravity.TOP) 0 else displayHeight - bandHeight
        val height = bandHeight.coerceAtMost(maxHeight)

        // Aligning inside that band is what keeps the popup off the selected
        // word: the reader already chose the free side, so only the edge facing
        // the word can touch it. The reader's margins are deliberately unused;
        // ColorDict readers send a fixed few-pixel inset (Moon+ Reader sends 4
        // on every side), so they carry no position information.
        val position = FloatingWindowSettings.readPosition(this)
        val left = ((displayWidth - width) * ((position.dx + 1f) / 2f)).toInt()
        val top = bandTop + ((bandHeight - height) * ((position.dy + 1f) / 2f)).toInt()

        window.setLayout(width, height)
        // The reader supplies physical screen coordinates, even in RTL.
        window.setGravity(Gravity.TOP or Gravity.LEFT)

        // Offsets are measured inside the area this window may occupy, which is
        // what [displayArea] reports, so the clamp is enough to keep an
        // oversized reader request or a free-form task from pushing the popup
        // off the screen.
        val layoutParams = window.attributes
        layoutParams.x = area.left + left.coerceIn(0, (displayWidth - width).coerceAtLeast(0))
        layoutParams.y = area.top + top.coerceIn(0, (displayHeight - height).coerceAtLeast(0))
        window.attributes = layoutParams
    }

    /**
     * Gives the OCR window an opaque backdrop (see [setOcrBackdrop]).
     *
     * Without it, the transparent full-screen window keeps the pixels the
     * draggable card moves away from, so a frozen copy of the previous card
     * stays on screen. Other modes fill their window with Flutter content and
     * use the normal transparent background.
     */
    private fun applyOcrBackdrop() {
        val backdrop = ocrBackdrop
        if (mode == FloatingWindowSettings.Mode.OCR && backdrop != null) {
            val drawable = BitmapDrawable(resources, backdrop).apply {
                gravity = Gravity.FILL
                isFilterBitmap = true
            }
            window.setBackgroundDrawable(drawable)
            // The decor owns the drawable, and with it the bitmap, from here.
            window.decorView.background = drawable
            ocrBackdrop = null
        } else if (mode == FloatingWindowSettings.Mode.OCR) {
            // The OCR window is opaque (see onCreate); a transparent
            // background would leave the pixels the card moves away from
            // untouched even when the window is fully redrawn.
            window.setBackgroundDrawable(ColorDrawable(Color.BLACK))
            window.decorView.setBackgroundColor(Color.BLACK)
        } else {
            window.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            window.decorView.background = null
        }
    }

    /**
     * Hides the paused texture surface while hybrid composition is active.
     *
     * Adding the dictionary WebView makes Flutter render into a
     * [io.flutter.embedding.android.FlutterImageView] and keep the
     * [FlutterTextureView] in the hierarchy, paused, showing the last frame
     * it received. That frame stays behind the image view, and the OCR card
     * is transparent around itself, so the old frame shows through as a
     * frozen copy of the card at its previous position. Hiding the paused
     * surface leaves the window backdrop visible instead.
     *
     * Flutter only removes the image view once the texture has received a
     * fresh frame, so showing the texture again as soon as the image surface
     * goes away cannot bring the stale frame back.
     */
    private fun installOcrRenderSurfaceFix() {
        if (mode != FloatingWindowSettings.Mode.OCR) return
        val flutter = findViewById<FlutterView>(FLUTTER_VIEW_ID) ?: return
        if (flutterView === flutter) {
            syncOcrRenderSurface()
            return
        }
        detachOcrRenderSurfaceFix()
        flutterView = flutter
        legacyRenderSurface = (0 until flutter.childCount)
            .map(flutter::getChildAt)
            .firstOrNull { it is FlutterTextureView || it is FlutterSurfaceView }
        flutter.viewTreeObserver.addOnPreDrawListener(renderSurfaceSync)
        syncOcrRenderSurface()
    }

    private fun detachOcrRenderSurfaceFix() {
        flutterView?.viewTreeObserver?.removeOnPreDrawListener(renderSurfaceSync)
        attachedImageReader?.runCatching {
            setOnImageAvailableListener(null, null)
        }
        attachedImageReader = null
        flutterView = null
        legacyRenderSurface = null
    }

    private fun syncOcrRenderSurface() {
        val flutter = flutterView ?: return
        val image = flutter.currentImageSurface
        legacyRenderSurface?.let { surface ->
            val visibility = if (image != null) View.INVISIBLE else View.VISIBLE
            if (surface.visibility != visibility) surface.visibility = visibility
        }
        val reader = image?.imageReader
        if (reader !== attachedImageReader) {
            attachedImageReader?.runCatching {
                setOnImageAvailableListener(null, null)
            }
            reader?.setOnImageAvailableListener(imageAvailableListener, mainHandler)
            attachedImageReader = reader
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        readConfiguration(intent)
        if (mode == FloatingWindowSettings.Mode.OCR) {
            // The OCR window always paints its own opaque content (the scan
            // screenshot and the card). Asking for an opaque surface lets the
            // renderer clear the whole window every frame; a translucent
            // surface keeps the pixels the moving card leaves behind, which
            // showed up as a frozen copy of the previous position.
            window.setFormat(PixelFormat.OPAQUE)
        }
        FloatingWindowEngine.prepare(
            this,
            intent?.getStringExtra(FloatingWindowEngine.EXTRA_TEXT_TO_SHOW).orEmpty(),
            mode.value,
            readAnchor(intent),
        )
        activityReference = WeakReference(this)
        applySecureFlag()
        super.onCreate(savedInstanceState)

        applyDecorFits()
        applyWindowLayout()
        applyOcrBackdrop()
        installOcrRenderSurfaceFix()
    }

    /**
     * OCR anchors are measured in screenshot pixels, which cover the whole
     * display. Let the Flutter view do the same so the card can be placed
     * against the word without a status-bar offset.
     */
    private fun applyDecorFits() {
        WindowCompat.setDecorFitsSystemWindows(
            window,
            mode != FloatingWindowSettings.Mode.OCR,
        )
    }

    private fun keepFlutterViewVisible() {
        findViewById<View>(FLUTTER_VIEW_ID)?.visibility = View.VISIBLE
    }

    override fun onStart() {
        super.onStart()
        keepFlutterViewVisible()
        installOcrRenderSurfaceFix()
        // The OCR service must not capture while this window is on screen:
        // the frozen screenshot would contain the dictionary card.
        ScreenOcrService.onLookupWindowVisible(true)
        if (mode == FloatingWindowSettings.Mode.OCR) {
            ScreenOcrService.hideBubble()
        }
    }

    override fun onStop() {
        super.onStop()

        // FlutterActivity sets FlutterView to GONE here as a workaround for a
        // lock-screen issue on some OnePlus devices. That destroys the
        // TextureView surface while hybrid-composition WebViews survive, so a
        // cached floating engine can return showing only its WebView. The task
        // itself is already hidden; keep the Flutter view and surface alive.
        keepFlutterViewVisible()

        ScreenOcrService.onLookupWindowVisible(false)

        // The OCR popup hides the floating button while it is open; put it
        // back as soon as the popup leaves the screen.
        if (mode == FloatingWindowSettings.Mode.OCR) {
            ScreenOcrService.restoreBubble()
        }

        // Keep this Activity attached to the cached engine while the
        // window is hidden. The engine now lives for the lifetime of the
        // process (FloatingWindowEngine releases it on memory pressure),
        // so a subsequent lookup brings the same task forward warm
        // instead of re-running the full Dart startup.
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        readConfiguration(intent)
        window.setFormat(
            if (mode == FloatingWindowSettings.Mode.OCR) {
                PixelFormat.OPAQUE
            } else {
                PixelFormat.TRANSLUCENT
            },
        )
        applyDecorFits()
        applyWindowLayout()
        applyOcrBackdrop()
        installOcrRenderSurfaceFix()
        // A warm singleTop activity is already resumed, so onStart will not run
        // again; the OCR capture gate still has to know the window is visible.
        ScreenOcrService.onLookupWindowVisible(true)
        FloatingWindowEngine.prepare(
            this,
            intent.getStringExtra(FloatingWindowEngine.EXTRA_TEXT_TO_SHOW).orEmpty(),
            mode.value,
            readAnchor(intent),
        )
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        // The fallback half-screen height is derived from the display size,
        // so a rotation or a window resize has to recompute it.
        applyWindowLayout()
    }

    private fun dismiss() {
        if (!moveTaskToBack(true)) {
            finish()
        }
    }

    // Called when the engine has to go away while this Activity still renders
    // it. The Activity cannot be rebound to another engine, so it is closed and
    // the engine is released from onDestroy, once the Flutter view is detached.
    fun closeForEngineReset() {
        releaseEngineOnDestroy = true
        runOnUiThread {
            if (!isFinishing) {
                finish()
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        // Give Flutter's Navigator the first chance to pop a dictionary
        // lookup opened from this floating window. When there is no route to
        // pop, Flutter falls back to closing the Activity.
        super.onBackPressed()
    }

    override fun onDestroy() {
        detachOcrRenderSurfaceFix()
        val engine = getFlutterEngine()
        ocrBackdrop = null
        ScreenOcrService.onLookupWindowVisible(false)
        if (mode == FloatingWindowSettings.Mode.OCR) {
            ScreenOcrService.restoreBubble()
        }
        if (activityReference?.get() === this) {
            activityReference = null
        }
        // The cached engine is not destroyed with the Activity: it is
        // shared by later invocations and released on memory pressure.
        super.onDestroy()

        if (releaseEngineOnDestroy) {
            releaseEngineOnDestroy = false
            FloatingWindowEngine.release(engine)
        }
    }
}
