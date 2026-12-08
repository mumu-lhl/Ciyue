package org.eu.mumulhl.ciyue.screenocr

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionConfig
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.content.ContextCompat
import androidx.core.net.toUri
import org.eu.mumulhl.ciyue.MainActivity
import org.eu.mumulhl.ciyue.R

/**
 * Transient activity that collects the two permissions a capture needs.
 *
 * MediaProjection consent can only be requested from an Activity, and Android
 * 14 requires the consent intent to be created before the foreground service
 * starts. This activity is invisible; it finishes as soon as the token has
 * been handed to [ScreenOcrService].
 */
class ScreenCaptureRequestActivity : Activity() {
    private var handedOff = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The floating button is an overlay window and would cover the
        // consent dialog; the service puts it back if the flow is cancelled.
        ScreenOcrService.hideBubble()
        if (!canDrawOverlays()) {
            requestOverlayPermission()
            return
        }
        if (ScreenOcrSettings.modelDirectory(
                this,
                ScreenOcrSettings.resolvedScript(this),
            ) == null
        ) {
            promptForModel()
            return
        }
        requestProjection()
    }

    /**
     * The scanner cannot recognize anything before a model is downloaded.
     * Offer to continue in the Resource Store instead of letting the capture
     * fail after the user has already granted screen capture.
     */
    private fun promptForModel() {
        AlertDialog.Builder(this)
            .setTitle(R.string.screen_ocr_model_missing_title)
            .setMessage(R.string.screen_ocr_model_missing_message)
            .setPositiveButton(R.string.screen_ocr_model_open_store) { _, _ ->
                ScreenOcrSettings.requestModelStore(this)
                try {
                    startActivity(
                        Intent(this, MainActivity::class.java).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            addFlags(
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
                            )
                        },
                    )
                } catch (_: Exception) {
                    // Restoring the button is the only useful fallback.
                }
                finishAndRemoveTask()
            }
            .setNegativeButton(android.R.string.cancel) { _, _ ->
                finishAndRemoveTask()
            }
            .setOnCancelListener { finishAndRemoveTask() }
            .show()
    }

    private fun canDrawOverlays(): Boolean = ScreenOcrPermissions.canDrawOverlays(this)

    private fun requestOverlayPermission() {
        try {
            startActivityForResult(
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    "package:$packageName".toUri(),
                ),
                REQ_OVERLAY,
            )
        } catch (error: Exception) {
            ScreenOcrService.restoreBubble()
            finishAndRemoveTask()
        }
    }

    private fun requestProjection() {
        try {
            val manager =
                getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                manager.createScreenCaptureIntent(
                    MediaProjectionConfig.createConfigForDefaultDisplay(),
                )
            } else {
                manager.createScreenCaptureIntent()
            }
            startActivityForResult(intent, REQ_PROJECTION)
        } catch (error: Exception) {
            ScreenOcrService.restoreBubble()
            finishAndRemoveTask()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_OVERLAY -> {
                if (canDrawOverlays()) {
                    requestProjection()
                } else {
                    ScreenOcrService.restoreBubble()
                    finishAndRemoveTask()
                }
            }

            REQ_PROJECTION -> {
                if (resultCode == RESULT_OK && data != null) {
                    handedOff = true
                    try {
                        ContextCompat.startForegroundService(
                            this,
                            ScreenOcrService.captureIntent(this, resultCode, data),
                        )
                    } catch (error: Exception) {
                        handedOff = false
                        ScreenOcrService.restoreBubble()
                    }
                } else {
                    ScreenOcrService.restoreBubble()
                }
                finishAndRemoveTask()
            }

            else -> {
                ScreenOcrService.restoreBubble()
                finishAndRemoveTask()
            }
        }
    }

    override fun onDestroy() {
        if (!handedOff) {
            ScreenOcrService.restoreBubble()
        }
        super.onDestroy()
    }

    companion object {
        private const val REQ_OVERLAY = 41
        private const val REQ_PROJECTION = 42

        fun intent(context: Context): Intent =
            Intent(context, ScreenCaptureRequestActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
    }
}
