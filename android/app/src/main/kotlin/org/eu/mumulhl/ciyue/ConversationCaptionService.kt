package org.eu.mumulhl.ciyue

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.PowerManager
import android.view.Gravity
import android.view.MotionEvent
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

internal class CaptionOverlay(val playback: Boolean, val floating: Boolean, val start: () -> Unit, val drain: () -> Unit, val end: (Boolean) -> Unit) {
    val ticket = java.util.UUID.randomUUID().toString()
    var cancelled = false
    var promoted = false
    var display: ((String) -> Unit)? = null
}

class ConversationCaptionService : Service() {
    companion object {
        internal var owner: CaptionOverlay? = null
        private const val CHANNEL = "ciyue_lecture"
        private const val STOP = "ciyue.lecture.stop"
    }

    private var window: LinearLayout? = null
    private var connection: CaptionOverlay? = null
    private var receiverRegistered = false
    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_SCREEN_OFF) end()
        }
    }

    override fun onBind(intent: Intent?) = null

    private fun end() {
        connection?.end?.invoke(false)
        stopSelf()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val ticket = intent?.getStringExtra("ticket")
        val link = owner?.takeIf { it.ticket == ticket }
        if (intent?.action == STOP) {
            if (link != null && connection === link) link.drain()
            else if (owner == null) stopSelf(startId)
            return START_NOT_STICKY
        }
        val title = intent?.getStringExtra("title") ?: "Ciyue"
        val stop = intent?.getStringExtra("stop").orEmpty()
        try {
            val manager = checkNotNull(getSystemService(NotificationManager::class.java))
            manager.createNotificationChannel(NotificationChannel(CHANNEL, title, NotificationManager.IMPORTANCE_LOW))
            val action = PendingIntent.getService(this, 0,
                Intent(this, ConversationCaptionService::class.java).setAction(STOP)
                    .setData(android.net.Uri.parse("ciyue://lecture/$ticket"))
                    .putExtra("ticket", ticket),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val notification = Notification.Builder(this, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_btn_speak_now)
                .setContentTitle(title).setOngoing(true)
                .addAction(Notification.Action.Builder(null, stop, action).build()).build()
            startForeground(4791, notification, if (intent?.getBooleanExtra("playback", false) == true)
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                else ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            if (link == null || link.cancelled) {
                stopSelf(startId)
                return START_NOT_STICKY
            }
            link.promoted = true
            if (connection === link) return START_NOT_STICKY
            connection = link
            check(getSystemService(PowerManager::class.java)?.isInteractive == true)
            if (!receiverRegistered) {
                registerReceiver(screen, IntentFilter(Intent.ACTION_SCREEN_OFF))
                receiverRegistered = true
            }
            window?.let {
                checkNotNull(getSystemService(WindowManager::class.java)).removeViewImmediate(it)
                window = null
            }
            if (link.floating) attach(title, stop)
            link.start()
        } catch (_: Exception) {
            link?.end?.invoke(true)
            stopSelf(startId)
        }
        return START_NOT_STICKY
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun attach(title: String, stop: String) {
        val wm = checkNotNull(getSystemService(WindowManager::class.java))
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_SECURE,
            PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.TOP }
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(0xe6202124.toInt())
        }
        val caption = TextView(this).apply {
            text = title
            setTextColor(Color.WHITE)
            textSize = 19f
            gravity = Gravity.CENTER
            maxLines = 6
            val pad = (12 * resources.displayMetrics.density).toInt()
            setPadding(pad, pad, pad, pad)
            var origin = 0f
            setOnTouchListener { _, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> origin = event.rawY - params.y
                    MotionEvent.ACTION_MOVE -> {
                        params.y = (event.rawY - origin).toInt().coerceIn(0,
                            maxOf(0, resources.displayMetrics.heightPixels - panel.height))
                        wm.updateViewLayout(panel, params)
                    }
                }
                true
            }
        }
        panel.addView(caption)
        panel.addView(Button(this).apply { text = stop; setOnClickListener { connection?.drain?.invoke() } })
        wm.addView(panel, params)
        window = panel
        connection?.display = { caption.text = it }
    }

    override fun onDestroy() {
        if (receiverRegistered) runCatching { unregisterReceiver(screen) }
        window?.let { runCatching { getSystemService(WindowManager::class.java)?.removeViewImmediate(it) } }
        if (owner === connection) connection?.end?.invoke(false)
        connection = null
        window = null
        super.onDestroy()
    }
}
