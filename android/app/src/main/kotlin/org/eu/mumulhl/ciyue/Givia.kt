package org.eu.mumulhl.ciyue

import android.app.Activity
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import javax.net.ssl.HttpsURLConnection

/** One session per recording or file. The serial worker owns native memory. */
internal class Givia(private val activity: Activity) {
    private val workerDelegate = lazy { Executors.newSingleThreadExecutor() }
    private val worker by workerDelegate
    private val model = File(activity.noBackupFilesDir, "givia-v6-q5.gguf")
    private val supported by lazy {
        android.os.Process.is64Bit() && runCatching { System.loadLibrary("ciyue_givia") }.isSuccess
    }
    private val lock = Any()
    private var handle = 0L
    @Volatile private var generation = 0

    private external fun create(): Long
    private external fun abortRun(handle: Long)
    private external fun destroy(handle: Long)
    private external fun decode(handle: Long, path: String, pcm: ByteArray): ByteArray?

    fun state() = when {
        !supported -> "unsupported"
        model.length() == SIZE -> "installed"
        else -> "missing"
    }

    private fun release() {
        val old = synchronized(lock) { handle.also { handle = 0 } }
        if (old != 0L) destroy(old)
    }

    fun stop() {
        if (!workerDelegate.isInitialized() || worker.isShutdown) return
        generation++
        synchronized(lock) { if (handle != 0L) abortRun(handle) }
        worker.execute { release() }
    }

    fun dispose() {
        if (workerDelegate.isInitialized()) worker.shutdown()
    }

    fun run(action: String, pcm: ByteArray?, uri: Uri?, result: MethodChannel.Result) {
        val ticket = generation
        worker.execute {
            val value = runCatching {
                check(ticket == generation && supported)
                when (action) {
                    "giviaImport", "giviaDownload" -> {
                        release()
                        install(if (action == "giviaImport") requireNotNull(uri) else null, ticket)
                        state()
                    }
                    "giviaDelete" -> {
                        release()
                        check(!model.exists() || model.delete())
                        state()
                    }
                    "giviaDecode" -> {
                        check(state() == "installed")
                        val current = synchronized(lock) {
                            check(ticket == generation)
                            if (handle == 0L) handle = create()
                            check(handle != 0L)
                            handle
                        }
                        checkNotNull(decode(current, model.path, requireNotNull(pcm))).decodeToString().trim()
                    }
                    else -> error("Unknown operation")
                }
            }.onFailure { release() }.getOrNull()
            activity.runOnUiThread {
                if (ticket != generation || value == null) result.error("givia", null, null)
                else result.success(value)
            }
        }
    }

    private fun install(uri: Uri?, ticket: Int) {
        val tmp = File.createTempFile("givia-", ".part", activity.noBackupFilesDir)
        val connection = if (uri == null) URL(SOURCE).openConnection() as HttpsURLConnection else null
        try {
            val digest = MessageDigest.getInstance("SHA-256")
            val input = if (connection != null) {
                connection.connectTimeout = 20000
                connection.readTimeout = 45000
                check(connection.responseCode == 200 && connection.url.protocol == "https")
                connection.inputStream
            } else checkNotNull(activity.contentResolver.openInputStream(requireNotNull(uri)))
            input.use {
                tmp.outputStream().use { out ->
                    val buffer = ByteArray(128 * 1024)
                    var count = 0L
                    while (ticket == generation) {
                        val n = it.read(buffer)
                        if (n < 0) break
                        count += n
                        require(count <= SIZE)
                        digest.update(buffer, 0, n)
                        out.write(buffer, 0, n)
                    }
                    require(count == SIZE)
                }
            }
            check(digest.digest().joinToString("") { "%02x".format(it) } == SHA)
            check(ticket == generation && tmp.renameTo(model))
        } finally {
            connection?.disconnect()
            tmp.delete()
        }
    }

    private companion object {
        const val SIZE = 619628288L
        const val SHA = "ee3222d07dd626801f58e66351ce1b74138ddac17565bd80b424cf03e31dd3a0"
        const val SOURCE = "https://huggingface.co/givia/whisper-large-v3-turbo-persian-gguf/resolve/" +
            "2016bfae1540e1bcd3bc97aab53bbf02a91b1760/whisper-large-v3-turbo-persian-Q5_K_M.gguf"
    }
}
