package org.eu.mumulhl.ciyue.screenocr

import android.content.Context
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityManager

/** Permissions shared by the settings page and the capture flow. */
object ScreenOcrPermissions {
    fun canDrawOverlays(context: Context): Boolean = Settings.canDrawOverlays(context)

    /** Accessibility screenshots need Android 11 (API 30). */
    fun canUseAccessibilityCapture(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R

    /**
     * Whether [ScreenOcrAccessibilityService] is enabled by the user.
     *
     * The system's enabled-service list is authoritative; the live instance is
     * only a fallback for devices where the manager is unavailable.
     */
    fun isAccessibilityCaptureEnabled(context: Context): Boolean {
        if (!canUseAccessibilityCapture()) return false
        val manager = context.getSystemService(Context.ACCESSIBILITY_SERVICE)
            as? AccessibilityManager ?: return ScreenOcrAccessibilityService.isConnected
        return manager
            .getEnabledAccessibilityServiceList(
                android.accessibilityservice.AccessibilityServiceInfo.FEEDBACK_ALL_MASK,
            )
            .any { info ->
                val service = info.resolveInfo?.serviceInfo ?: return@any false
                service.packageName == context.packageName &&
                    service.name == ScreenOcrAccessibilityService::class.java.name
            }
    }
}
