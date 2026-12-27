package org.eu.mumulhl.ciyue

import android.app.Activity
import android.content.Intent
import android.graphics.Paint
import android.graphics.pdf.PdfDocument
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.OutputStream
import kotlin.concurrent.thread

internal class ConversationExport(private val activity: Activity, messenger: BinaryMessenger) {
    companion object {
        const val REQUEST = 4719
    }

    private val channel = MethodChannel(messenger, "ciyue/conversationExport")
    private data class Request(val format: String, val text: String, val reply: MethodChannel.Result)
    private var pending: Request? = null

    init {
        channel.setMethodCallHandler { call, result ->
            val mime = when (call.method) {
                "txt" -> "text/plain"
                "srt" -> "application/x-subrip"
                "vtt" -> "text/vtt"
                "pdf" -> "application/pdf"
                else -> return@setMethodCallHandler result.notImplemented()
            }
            val text = call.arguments as? String
            if (pending != null || text.isNullOrBlank()) {
                return@setMethodCallHandler result.error("invalid", null, null)
            }
            pending = Request(call.method, text, result)
            try {
                activity.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = mime
                    putExtra(Intent.EXTRA_TITLE, "Ciyue-${System.currentTimeMillis()}.${call.method}")
                }, REQUEST)
            } catch (_: Exception) {
                pending = null
                result.error("picker", null, null)
            }
        }
    }

    fun complete(code: Int, data: Intent?) {
        val request = pending
        if (request == null) {
            // The picker can outlive the activity. Only remove a confirmed empty document.
            val uri = data?.data ?: return
            if (code == Activity.RESULT_OK && android.provider.DocumentsContract.isDocumentUri(activity, uri)) {
                thread {
                    runCatching {
                        val resolver = activity.contentResolver
                        val size = resolver.openFileDescriptor(uri, "r")?.use { it.statSize }
                        if (size == 0L) android.provider.DocumentsContract.deleteDocument(resolver, uri)
                    }
                }
            }
            return
        }
        pending = null
        if (code != Activity.RESULT_OK) return request.reply.success(false)
        val uri = data?.data ?: return request.reply.error("uri", null, null)
        thread {
            val ok = runCatching {
                requireNotNull(activity.contentResolver.openOutputStream(uri, "wt")).use { out ->
                    if (request.format == "pdf") writePdf(request.text, out)
                    else out.write(request.text.toByteArray(Charsets.UTF_8))
                }
            }.isSuccess
            activity.runOnUiThread {
                if (ok) request.reply.success(true)
                else request.reply.error("write", null, null)
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        pending?.reply?.success(false)
        pending = null
    }
}

internal fun writePdf(text: String, out: OutputStream) {
    val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 13f }
    val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, 515)
        .setAlignment(Layout.Alignment.ALIGN_NORMAL).setLineSpacing(4f, 1f).build()
    val document = PdfDocument()
    try {
        var first = 0
        var pageNumber = 1
        while (first < layout.lineCount) {
            val top = layout.getLineTop(first)
            var end = first + 1
            while (end < layout.lineCount && layout.getLineBottom(end) - top <= 762) end++
            val page = document.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber++).create())
            try {
                page.canvas.translate(40f, 40f - top)
                page.canvas.clipRect(0, top, 515, layout.getLineBottom(end - 1))
                layout.draw(page.canvas)
            } finally {
                document.finishPage(page)
            }
            first = end
        }
        document.writeTo(out)
    } finally {
        document.close()
    }
}
