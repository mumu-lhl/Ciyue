package org.eu.mumulhl.ciyue

import android.content.*
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import dev.davidv.translator.ITranslationCallback
import dev.davidv.translator.ITranslationService
import dev.davidv.translator.TranslationError
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val PACKAGE = "dev.davidv.translator"

internal class OfflineTranslator(private val context: Context) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "models") {
            try {
                val intent = context.packageManager.getLaunchIntentForPackage(PACKAGE)
                    ?: return result.error("missing", null, null)
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                result.success(null)
            } catch (_: Exception) {
                result.error("missing", null, null)
            }
            return
        }
        if (call.method != "translate") return result.notImplemented()
        val text = call.argument<String>("text") ?: return result.error("text", null, null)
        if (text.length > 32000) return result.error("length", null, null)
        val from = call.argument<String>("from").orEmpty()
        val to = call.argument<String>("to") ?: return result.error("target", null, null)
        val main = Handler(Looper.getMainLooper())
        val connection = object : ServiceConnection {
            var bound = false
            var done = false
            val timeout = Runnable { finish(null) }

            fun finish(output: String?) {
                if (done) return
                done = true
                main.removeCallbacks(timeout)
                if (bound) runCatching { context.unbindService(this) }
                if (output == null) result.error("unavailable", null, null)
                else result.success(output)
            }

            override fun onServiceDisconnected(name: ComponentName) = finish(null)
            override fun onNullBinding(name: ComponentName) = finish(null)
            override fun onBindingDied(name: ComponentName) = finish(null)
            override fun onServiceConnected(name: ComponentName, binder: IBinder) {
                if (done) return
                val callback = object : ITranslationCallback.Stub() {
                    override fun onTranslationResult(value: String?) {
                        main.post { finish(value) }
                    }
                    override fun onTranslationError(error: TranslationError?) {
                        main.post { finish(null) }
                    }
                }
                Thread {
                    try {
                        ITranslationService.Stub.asInterface(binder).translate(text, from, to, callback)
                    } catch (_: Exception) {
                        main.post { finish(null) }
                    }
                }.start()
            }
        }
        val intent = Intent().setClassName(PACKAGE, "$PACKAGE.AidlTranslationService")
        connection.bound = runCatching {
            context.bindService(intent, connection, Context.BIND_AUTO_CREATE)
        }.getOrDefault(false)
        if (connection.bound) main.postDelayed(connection.timeout, 60000)
        else connection.finish(null)
    }
}
