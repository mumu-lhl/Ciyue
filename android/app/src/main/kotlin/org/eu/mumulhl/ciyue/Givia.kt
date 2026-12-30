package org.eu.mumulhl.ciyue

import android.app.Activity
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import javax.net.ssl.HttpsURLConnection

private object GiviaWeight {
    const val SIZE = 619628288L
    const val SHA = "ee3222d07dd626801f58e66351ce1b74138ddac17565bd80b424cf03e31dd3a0"
    const val SOURCE = "https://huggingface.co/givia/whisper-large-v3-turbo-persian-gguf/resolve/" +
        "2016bfae1540e1bcd3bc97aab53bbf02a91b1760/whisper-large-v3-turbo-persian-Q5_K_M.gguf"
}

private object PersianWhisper {
    external fun create(): Long
    external fun abortRun(handle: Long)
    external fun destroy(handle: Long)
    external fun decode(handle: Long, path: String, pcm: ByteArray): ByteArray?

}

internal data class Weight(val name: String, val size: Long, val sha: String, val source: String)
private const val NEMO = "https://huggingface.co/mentisialog/sherpa-onnx-nemotron-asr-streaming-farsi-1120ms-int8/resolve/773e3d8f6ce043100a5dff6083271aa7811299bd/"
internal val packs = mapOf(
    "givia" to listOf(Weight("givia-v6-q5.gguf", GiviaWeight.SIZE, GiviaWeight.SHA, GiviaWeight.SOURCE)),
    "baseFa" to listOf(Weight("base-fa.bin", 81768602L,
        "a8bcb0746be5c9741ba8d1c87c89cccb6fa1452e7878275071f5165a7c43f4a7",
        "https://huggingface.co/armantee/whisper-base-persian-ggml/resolve/ea634cb5f241db4234de61cec5353c356868c88e/ggml-base-persian-q8_0.bin")),
    "sedaFa" to listOf(Weight("seda-fa.bin", 574041195L,
        "6debcd339f7504abd0e5328776900bf4bda67280353f5754277684ff7626dec1",
        "https://github.com/d1same/seda-models/releases/download/v1/ggml-fa-turbo-q5_0.bin")),
    "nemoFa" to listOf(
        Weight("decoder.int8.onnx", 7257753L, "548a4763366e3ba4ba5272f3d68465425f5c62b207922ee2d617be920a921b06", NEMO + "decoder.int8.onnx"),
        Weight("encoder.int8.onnx", 657573705L, "13c1d630f1c82a3534c76ff36a38b4823bdc2413254d5cf7489927b000d57aa2", NEMO + "encoder.int8.onnx"),
        Weight("joiner.int8.onnx", 1735861L, "e5e365bd22a7f678899674ecad00a9fae23323973de73b508e54ea79eb56b3cc", NEMO + "joiner.int8.onnx"),
        Weight("tokens.txt", 15037L, "7ace7d33f3784d50f9a46156cce7c411f39faab64b43df17bd5796abc56a3057", NEMO + "tokens.txt"),
    ),
)

/** One session per recording or file. The serial worker owns native memory. */
internal class Givia(private val activity: Activity, private val id: String = "givia") {
    private val workerDelegate = lazy { Executors.newSingleThreadExecutor() }
    private val worker by workerDelegate
    private val weights = packs.getValue(id)
    private val dir = if (id == "nemoFa") File(activity.noBackupFilesDir, id) else activity.noBackupFilesDir
    private val original = id == "givia"
    fun path() = dir.path
    private val supported by lazy {
        android.os.Process.is64Bit() && (id == "nemoFa" || runCatching {
            System.loadLibrary(if (original) "ciyue_givia" else "ciyue_persian")
        }.isSuccess)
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
        weights.all { File(dir, it.name).length() == it.size } -> "installed"
        else -> "missing"
    }

    private fun release() {
        val old = synchronized(lock) { handle.also { handle = 0 } }
        if (old == 0L) return
        if (original) destroy(old) else PersianWhisper.destroy(old)
    }

    fun stop() {
        if (!workerDelegate.isInitialized() || worker.isShutdown) return
        generation++
        synchronized(lock) {
            if (handle != 0L) {
                if (original) abortRun(handle) else PersianWhisper.abortRun(handle)
            }
        }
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
                        check(dir.isDirectory || dir.mkdirs())
                        val source = if (action == "giviaImport") requireNotNull(uri) else null
                        // Never leave an inaccessible partial multi-file pack after a failed transfer.
                        try {
                            for (weight in weights) {
                                if (source == null && File(dir, weight.name).length() == weight.size) continue
                                install(source, ticket, weight)
                            }
                        } finally {
                            if (weights.size > 1 && state() != "installed") {
                                weights.forEach { File(dir, it.name).delete() }
                            }
                        }
                        state()
                    }
                    "giviaDelete" -> {
                        release()
                        weights.forEach { File(dir, it.name).apply { check(!exists() || delete()) } }
                        state()
                    }
                    "giviaDecode" -> {
                        check(id != "nemoFa" && state() == "installed")
                        val current = synchronized(lock) {
                            check(ticket == generation)
                            if (handle == 0L) handle = if (original) create() else PersianWhisper.create()
                            check(handle != 0L)
                            handle
                        }
                        val path = File(dir, weights.single().name).path
                        requireNotNull(pcm)
                        val bytes = if (original) decode(current, path, pcm)
                            else PersianWhisper.decode(current, path, pcm)
                        checkNotNull(bytes).decodeToString().trim()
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

    private fun install(uri: Uri?, ticket: Int, weight: Weight) {
        check(ticket == generation)
        val model = File(dir, weight.name)
        val tmp = File.createTempFile("givia-", ".part", activity.noBackupFilesDir)
        var connection: HttpsURLConnection? = null
        try {
            if (uri == null) connection = URL(weight.source).openConnection() as HttpsURLConnection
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
                        require(count <= weight.size)
                        digest.update(buffer, 0, n)
                        out.write(buffer, 0, n)
                    }
                    require(count == weight.size)
                }
            }
            check(digest.digest().joinToString("") { "%02x".format(it) } == weight.sha)
            check(ticket == generation && tmp.renameTo(model))
        } finally {
            connection?.disconnect()
            tmp.delete()
        }
    }
}
