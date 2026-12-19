package org.eu.mumulhl.ciyue.screenocr

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import org.eu.mumulhl.ciyue.FloatingWindowActivity
import org.eu.mumulhl.ciyue.FloatingWindowEngine
import org.eu.mumulhl.ciyue.FloatingWindowSettings

/**
 * Opens the selected text in Ciyue's existing floating dictionary window.
 *
 * The window is the same Flutter activity the ColorDict/process-text path
 * uses, in a dedicated mode that lets the Dart shell make the card draggable
 * and resizable. That keeps one dictionary renderer for every entry point
 * instead of a second, native one.
 */
object DictionaryPopup {
    const val EXTRA_ANCHOR = "extra_ocr_anchor"

    /**
     * [backdrop] is the screenshot the OCR overlay showed. The window paints
     * it behind the card so a dragged card cannot leave its previous frame
     * behind in the transparent window.
     */
    fun show(context: Context, text: String, anchor: TextBox?, backdrop: Bitmap? = null) {
        if (text.isBlank()) return
        val intent = Intent(context, FloatingWindowActivity::class.java).apply {
            putExtra(FloatingWindowEngine.EXTRA_TEXT_TO_SHOW, text)
            putExtra(FloatingWindowSettings.EXTRA_MODE, FloatingWindowSettings.Mode.OCR.value)
            if (anchor != null) {
                putExtra(
                    EXTRA_ANCHOR,
                    intArrayOf(anchor.left, anchor.top, anchor.right, anchor.bottom),
                )
            }
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        FloatingWindowActivity.setOcrBackdrop(backdrop)
        try {
            context.startActivity(intent)
        } catch (error: Exception) {
            FloatingWindowActivity.setOcrBackdrop(null)
            throw error
        }
    }
}
