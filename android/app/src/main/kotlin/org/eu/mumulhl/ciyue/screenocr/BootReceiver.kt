package org.eu.mumulhl.ciyue.screenocr

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Restores the floating button after a reboot when the user enabled it. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_BOOT_COMPLETED) return
        runCatching { ScreenOcrService.startIfEnabled(context, fromBackground = true) }
    }
}
