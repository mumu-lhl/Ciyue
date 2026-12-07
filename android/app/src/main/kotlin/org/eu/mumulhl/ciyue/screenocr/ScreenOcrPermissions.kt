package org.eu.mumulhl.ciyue.screenocr

import android.content.Context
import android.provider.Settings

/** Overlay permission check shared by the settings page and the capture flow. */
object ScreenOcrPermissions {
    fun canDrawOverlays(context: Context): Boolean = Settings.canDrawOverlays(context)
}
